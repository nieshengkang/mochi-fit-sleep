"""No real provider endpoints, credentials or users are used."""

import ipaddress
import json
import socket
import ssl
import time
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone
from email import policy
from email.parser import BytesParser
from urllib.parse import parse_qs, urlsplit

import jwt
import pytest
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from fastapi.testclient import TestClient
from pydantic import SecretStr

from app import providers
from app.main import create_app
from app.ports import ProviderUnavailable, VerifiedWechatIdentity
from app.security import sha256_hex
from tests.test_auth_consent_app09 import (
    POLICY_VER,
    InMemoryEmailSender,
    _auth,
    _make_settings,
    _rid,
    migrated_mysql,
)


def test_wechat_uses_fixed_endpoint_and_ignores_session_key(monkeypatch):
    class Connection:
        def __init__(self, host, *, timeout, context):
            assert host == "api.weixin.qq.com" and timeout == 5
            assert context.check_hostname and context.verify_mode == ssl.CERT_REQUIRED

        def request(self, method, path, headers):
            url = urlsplit(path)
            assert method == "GET" and url.path == "/sns/jscode2session"
            assert parse_qs(url.query) == {
                "appid": ["mini"], "secret": ["dummy&"], "js_code": ["sample&code"],
                "grant_type": ["authorization_code"],
            }

        def getresponse(self):
            return self

        status = 200

        def read(self, limit):
            return b'{"openid":"wx-A","unionid":"U","session_key":"sensitive"}'

        def close(self):
            pass

    monkeypatch.setattr(providers.http.client, "HTTPSConnection", Connection)
    wx = providers.WechatMiniappVerifier("mini", SecretStr("dummy&"))
    assert wx.verify_code("sample&code") == VerifiedWechatIdentity("wx-A", "U")
    for status in (302, 503):
        Connection.status = status
        with pytest.raises(ProviderUnavailable):
            wx.verify_code("sample&code")


@pytest.mark.parametrize("data", [
    {"errcode": 40029, "openid": "unexpected"}, {"openid": ""},
    {"openid": "invalid id"}, {"openid": "a", "unionid": 8}, {"openid": "X" * 129},
])
def test_wechat_rejects_invalid_results(monkeypatch, data):
    monkeypatch.setattr(providers, "_get_json", lambda *_: data)
    with pytest.raises(ValueError):
        providers.WechatMiniappVerifier("mini", SecretStr("dummy")).verify_code("test")


def test_apple_signed_claims_and_bounded_key_rotation(monkeypatch):
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    clock = [1000]
    fetched = []

    def get_keys(host, path):
        assert (host, path) == ("appleid.apple.com", "/auth/keys")
        fetched.append(clock[0])
        jwk = json.loads(jwt.algorithms.RSAAlgorithm.to_jwk(key.public_key()))
        return {"keys": [dict(jwk, kid=f"k{len(fetched)}", use="sig", alg="RS256")]}

    # Avoid changing the global clock used by pytest and other services.
    class Timer:
        def monotonic(self):
            return clock[0]

    monkeypatch.setattr(providers, "time", Timer())
    monkeypatch.setattr(providers, "_get_json", get_keys)
    verifier = providers.AppleVerifier("org.example.isolated")
    nonce = "synthetic-app-nonce"
    now = int(time.time())
    claims = dict(sub="example.sub.1", iss="https://appleid.apple.com", aud="org.example.isolated",
                  nonce=sha256_hex(nonce), iat=now, exp=now + 600)

    def sign(payload, kid="k1", signing_key=key):
        return jwt.encode(payload, signing_key, algorithm="RS256", headers={"kid": kid})

    assert verifier.verify_identity_token(sign(claims), nonce).sub == claims["sub"]
    for invalid in [
        dict(claims, iss="other"), dict(claims, aud="other"), dict(claims, sub=""),
        dict(claims, nonce=nonce), dict(claims, exp=now-1), dict(claims, iat=now+600),
        {k: v for k, v in claims.items() if k != "exp"},
    ]:
        with pytest.raises((jwt.PyJWTError, ValueError)):
            verifier.verify_identity_token(sign(invalid), nonce)
    with pytest.raises(jwt.InvalidSignatureError):
        verifier.verify_identity_token(sign(claims, signing_key=rsa.generate_private_key(
            public_exponent=65537, key_size=2048)), nonce)
    with pytest.raises(ValueError):
        verifier.verify_identity_token(sign(claims, "k2"), nonce)
    assert fetched == [1000]
    clock[0] += 31
    assert verifier.verify_identity_token(sign(claims, "k2"), nonce).sub == claims["sub"]
    assert fetched == [1000, 1031]
    clock[0] += 301
    monkeypatch.setattr(providers, "_get_json", lambda *_: {"keys": []})
    with pytest.raises(ProviderUnavailable):
        verifier.verify_identity_token(sign(claims, "k2"), nonce)


def _mail_tls_contexts(tmp_path):
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    name = x509.Name([x509.NameAttribute(x509.NameOID.COMMON_NAME, "loopback")])
    now = datetime.now(timezone.utc)
    cert = (
        x509.CertificateBuilder().issuer_name(name).subject_name(name).serial_number(1)
        .public_key(key.public_key()).not_valid_before(now - timedelta(minutes=1))
        .not_valid_after(now + timedelta(hours=1))
        .add_extension(x509.SubjectAlternativeName([
            x509.IPAddress(ipaddress.ip_address("127.0.0.1"))]), critical=False)
        .sign(key, hashes.SHA256())
    )
    certfile = tmp_path / "loopback.pem"
    keyfile = tmp_path / "loopback-key.pem"
    certfile.write_bytes(cert.public_bytes(serialization.Encoding.PEM))
    keyfile.write_bytes(key.private_bytes(
        serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8, serialization.NoEncryption()
    ))
    server = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    server.load_cert_chain(certfile, keyfile)
    return server, ssl.create_default_context(cafile=str(certfile))


def _receive_mail(listener, tls):
    raw, _ = listener.accept()
    raw.settimeout(5)
    with tls.wrap_socket(raw, server_side=True) as conn, conn.makefile("rb") as stream:
        conn.sendall(b"220 localhost\r\n")
        for prefix, reply in [
            (b"ehlo ", b"250-localhost\r\n250 AUTH PLAIN"),
            (b"auth plain ", b"235 authenticated"),
            (b"mail from:<sender@example.org>", b"250 ok"),
            (b"rcpt to:<target@example.org>", b"250 ok"),
            (b"data", b"354 start"),
        ]:
            assert stream.readline().lower().startswith(prefix)
            conn.sendall(reply + b"\r\n")
        lines = []
        for line in stream:
            if line == b".\r\n":
                break
            lines.append(line)
        conn.sendall(b"250 accepted\r\n")
        return BytesParser(policy=policy.default).parsebytes(b"".join(lines))


def test_loopback_smtp_implicit_tls(monkeypatch, tmp_path, isolated_mysql):
    server, client = _mail_tls_contexts(tmp_path)
    monkeypatch.setattr(providers.ssl, "create_default_context", lambda: client)
    with socket.socket() as listener, ThreadPoolExecutor(max_workers=1) as pool:
        listener.bind(("127.0.0.1", 0))
        listener.settimeout(5)
        listener.listen()
        settings = _make_settings(
            isolated_mysql, auth_password_enabled=True, email_delivery_enabled=True,
            smtp_host="127.0.0.1", smtp_port=listener.getsockname()[1],
            smtp_username="isolated", smtp_password="fake-password", smtp_sender="sender@example.org",
        )
        with TestClient(create_app(settings)) as api:
            sender = api.app.state.auth_service._email_sender
            assert isinstance(sender, providers.SmtpSender)
            for send, subject in [(sender.send_email_verification, "验证邮箱"),
                                  (sender.send_password_reset, "重置密码")]:
                received = pool.submit(_receive_mail, listener, server)
                send("target@example.org", "only-for-mail", 1893456000000)
                message = received.result(timeout=6)
                assert subject in message["Subject"] and "only-for-mail" not in message["Subject"]
                assert "only-for-mail" in message.get_content()
                assert "2030-01-01 08:00:00" in message.get_content()


def test_incomplete_channels_stay_closed(isolated_mysql):
    cfg = _make_settings(
        isolated_mysql, auth_password_enabled=True, auth_apple_enabled=True, auth_wechat_enabled=True,
        email_delivery_enabled=True, smtp_password="dummy-smtp", wechat_app_secret="dummy-wx",
        smtp_host="", apple_client_id="", wechat_app_id="",
    )
    with TestClient(create_app(cfg)) as api:
        actual = api.app.state.settings
        assert not (actual.auth_wechat_enabled or actual.auth_apple_enabled or actual.email_delivery_enabled)
        assert {"dummy-smtp", "dummy-wx"} <= set(actual.secret_values())
        for secret in ("dummy-smtp", "dummy-wx"):
            assert secret not in repr(actual) and secret not in str(actual)


def test_email_failure_retries_and_reset_never_enumerates(migrated_mysql, caplog):
    class FlakyMail(InMemoryEmailSender):
        def send_email_verification(self, *args):
            super().send_email_verification(*args)
            if len(self.verifications) == 1:
                raise RuntimeError("PRIVATE_SMTP_MESSAGE")

        def send_password_reset(self, *args):
            super().send_password_reset(*args)
            if len(self.resets) == 2:
                raise RuntimeError("PRIVATE_SMTP_MESSAGE")

    sender = FlakyMail()
    cfg = _make_settings(migrated_mysql, auth_password_enabled=True, email_delivery_enabled=True)
    with TestClient(create_app(cfg, email_sender=sender)) as api:
        a = api.post("/api/v1/auth/password/register", json={
            "username": "retry_user", "password": "PasswordA#123",
            "requestId": _rid(), "acceptedPolicyVersion": POLICY_VER,
        }).json()
        data = {"requestId": _rid(), "email": "retry@example.org"}
        headers = _auth(a["sessionToken"])
        url = "/api/v1/me/email/bind-request"
        failure = api.post(url, json=data, headers=headers)
        assert failure.status_code == 503 and failure.json()["error"]["retryable"]
        assert "PRIVATE_SMTP_MESSAGE" not in failure.text
        for _ in range(2):
            assert api.post(url, json=data, headers=headers).status_code == 202
        assert len(sender.verifications) == 2
        for message, expected in zip(sender.verifications, (400, 200), strict=True):
            assert api.post("/api/v1/me/email/verify", json={"verifyToken": message[1]}).status_code == expected
        for email in [data["email"], data["email"], "unknown@example.org"]:
            response = api.post("/api/v1/auth/password/reset/request", json={"email": email})
            assert response.status_code == 202 and response.json() == {"accepted": True}
        assert len(sender.resets) == 2
        for message, expected in zip(reversed(sender.resets), (400, 200), strict=True):
            result = api.post("/api/v1/auth/password/reset/confirm", json={
                "requestId": _rid(), "resetToken": message[1], "newPassword": "PasswordB#456",
            })
            assert result.status_code == expected
        assert "PRIVATE_SMTP_MESSAGE" not in caplog.text


def test_mail_rebind_and_deletion_after_reset_lookup(migrated_mysql, monkeypatch):
    sender = InMemoryEmailSender()
    cfg = _make_settings(migrated_mysql, auth_password_enabled=True, email_delivery_enabled=True)
    with TestClient(create_app(cfg, email_sender=sender)) as api:
        account = api.post("/api/v1/auth/password/register", json={
            "username": "changing_email", "password": "PasswordA#123",
            "requestId": _rid(), "acceptedPolicyVersion": POLICY_VER,
        }).json()
        headers = _auth(account["sessionToken"])

        def bind(email):
            assert api.post("/api/v1/me/email/bind-request", headers=headers, json={
                "requestId": _rid(), "email": email,
            }).status_code == 202
            assert api.post("/api/v1/me/email/verify", json={
                "verifyToken": sender.verifications[-1][1],
            }).status_code == 200

        reset = "/api/v1/auth/password/reset/request"
        bind("first@example.org")
        assert api.post(reset, json={"email": "first@example.org"}).status_code == 202
        bind("second@example.org")
        assert api.post("/api/v1/auth/password/reset/confirm", json={
            "requestId": _rid(), "resetToken": sender.resets[0][1], "newPassword": "PasswordB#456",
        }).status_code == 400

        service = api.app.state.auth_service
        original = service._lock_mail_owner
        deleted = []

        def delete_before_lock(db, owner):
            with api.app.state.session_factory() as other:
                status, _ = service.create_deletion_request(
                    other, account["sessionToken"], request_id=_rid(),
                    confirm_text="DELETE", policy_version=POLICY_VER,
                )
                deleted.append(status)
            return original(db, owner)

        monkeypatch.setattr(service, "_lock_mail_owner", delete_before_lock)
        assert api.post(reset, json={"email": "second@example.org"}).status_code == 202
        assert deleted == [202] and len(sender.resets) == 1


def test_credentials_alone_never_enable_network_and_transient_errors_are_safe(isolated_mysql, monkeypatch):
    cfg = _make_settings(
        isolated_mysql, auth_wechat_enabled=False, auth_apple_enabled=False,
        wechat_app_id="mini", wechat_app_secret="dummy-wx", apple_client_id="org.example",
    )
    calls = []

    def offline(host, path):
        calls.append(host)
        raise ProviderUnavailable("PRIVATE_PROVIDER_FAILURE")

    monkeypatch.setattr(providers, "_get_json", offline)
    url = "/api/v1/auth/wechat/challenges/sample/confirm"
    with TestClient(create_app(cfg)) as api:
        response = api.post(url, json={"wechatCode": "test-wechat-code"})
        assert response.status_code == 503 and not calls
    cfg = cfg.model_copy(update={"auth_wechat_enabled": True, "auth_apple_enabled": True})
    with TestClient(create_app(cfg)) as api:
        assert isinstance(api.app.state.auth_service._apple, providers.AppleVerifier)
        response = api.post(url, json={"wechatCode": "test-wechat-code"})
        assert response.status_code == 503 and response.json()["error"]["retryable"]
        assert "PRIVATE_PROVIDER_FAILURE" not in response.text
        assert calls == ["api.weixin.qq.com"]

"""APP-16: inspect a built Android test APK. Never approves distribution.

python -B -X utf8 e2e/app/inspect_apk.py frontend/build/app/outputs/flutter-apk/app-debug.apk \
    --variant debug --docker-image mochi-flutter-builder:3.50.3
For local SDK tools, omit --docker-image and put aapt and apksigner on PATH.
Use --variant release for the AOT build, currently also signed by the debug key.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import subprocess
import sys
from pathlib import Path
from zipfile import BadZipFile, ZipFile

if __package__:
    from .verify_contracts_and_release import ALLOWED_ANDROID_PERMISSIONS
else:
    from verify_contracts_and_release import ALLOWED_ANDROID_PERMISSIONS

APP = "com.mochi.fitsleep.mochi_fit_sleep"
RECEIVER_PERMISSION = APP + ".DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION"
TOOLS = "/opt/android-sdk/build-tools/35.0.0"
KERNEL = "assets/flutter_assets/kernel_blob.bin"
# Use project-only identifiers. Generic transport names like fastForward also
# occur in the Flutter engine and Android media controls.
MARKERS = (
    b"mochi/probe/android", b"mochi.probe.android", b"e2e/ble/", b"flutter_blue",
    b"reactive_ble", b"prototype/", b"meiqiu_habits_icon_edition_v1",
    b"demo_console", b"mock_sync", b"mockweek", b"sampleidentity",
    b"fakelogin", b"localmocksync", b"timeslotswitcher", b"debugtimeoverride",
    b"demoidentity", b"week_sample", b"prototypedemo", b"clockoffset",
    b"demomode", b"mocksync", b"fake_identity", b"localstorage", b"fast-forward",
)
# Android only. Match SDK namespaces and Flutter plugin IDs, not generic terms
# such as "analytics", "measurement", or "amplitude" in media/engine code.
# DEX carries ASCII descriptors, compiled Android XML can use UTF-16LE.
APK_ANALYTICS_MARKERS = tuple(
    name.encode(encoding)
    for name in (
        "com.google.firebase.analytics.", "com.google.android.gms.measurement.",
        "com.google.android.gms.analytics.", "io.flutter.plugins.firebase.analytics.",
        "com.umeng.analytics.", "com.umeng.commonsdk.", "com.sensorsdata.analytics.android.",
        "com.mixpanel.android.", "com.amplitude.api.", "com.amplitude.android.",
        "com.posthog.android.", "com.segment.analytics.", "com.tencent.bugly.",
        "com.growingio.android.", "io.sentry.android.",
        "firebase_analytics", "firebaseanalytics", "firebase-analytics.properties",
        "umeng_common_sdk", "umeng_analytics", "sensors_analytics_flutter_plugin",
        "mixpanel_flutter", "amplitude_flutter", "posthog_flutter", "sentry_flutter",
        "segment_analytics", "analytics_segment", "growingio_flutter_plugin",
    )
    for encoding in ("ascii", "utf-16-le")
)


def _check_analytics(data: bytes) -> None:
    # Normalize class descriptors (Lcom/vendor/sdk/Class;) and dotted names.
    normalized = data.replace(b"/", b".")
    if any(marker in normalized for marker in APK_ANALYTICS_MARKERS):
        raise ValueError("unapproved analytics SDK marker")


def run_tool(apk: Path, image: str | None, name: str, *args: str) -> str:
    """Mount only the APK, read-only. Never launch or extract the application."""
    if image:
        command = [
            "docker", "run", "--rm", "--network", "none", "--pull=never",
            "-v", f"{apk.resolve()}:/input.apk:ro", image, f"{TOOLS}/{name}",
        ]
        target = "/input.apk"
    else:
        command = [name]
        target = str(apk.resolve())
    return subprocess.run(
        command + [arg if arg != "{}" else target for arg in args],
        check=True, capture_output=True, encoding="utf-8", timeout=120,
    ).stdout


def _int_attr(value: str) -> int:
    """aapt prints integer resources as (type 0x11)0x2 or (type 0x12)0xffffffff."""
    return int(value.rsplit(")", 1)[-1], 0)


def manifest_info(tree: str) -> dict:
    """Read aapt dump xmltree output including sdk-specific permission declarations."""
    nodes: dict[str, list[dict[str, str]]] = {}
    for line in tree.splitlines():
        tag = re.match(r"^\s*E: (\S+)", line)
        if tag:
            attrs: dict[str, str] = {}
            nodes.setdefault(tag[1], []).append(attrs)
        elif match := re.match(r"^\s*A: ([\w:]+)(?:\([^)]*\))?=(.*)$", line):
            if not nodes:
                raise ValueError("malformed aapt tree")
            attrs[match[1]] = match[2].split(" (Raw:", 1)[0].strip('"')
    if len(nodes.get("manifest", [])) != 1 or len(nodes.get("application", [])) != 1:
        raise ValueError("expected one application manifest")
    package = nodes["manifest"][0]["package"]
    application = nodes["application"][0]
    permissions = {
        item["android:name"]
        for tag, entries in nodes.items() if tag.startswith("uses-permission")
        for item in entries
    }
    # AndroidX Core merges a private receiver guard. Only accept this exact
    # app-scoped name when its own declaration is signature-protected (0x2).
    declared = nodes.get("permission", [])
    if declared or RECEIVER_PERMISSION in permissions:
        if (len(declared) != 1 or declared[0]["android:name"] != RECEIVER_PERMISSION
                or _int_attr(declared[0]["android:protectionLevel"]) != 2
                or RECEIVER_PERMISSION not in permissions):
            raise ValueError("unexpected custom permission or protection level")
        permissions.remove(RECEIVER_PERMISSION)
    if permissions != ALLOWED_ANDROID_PERMISSIONS:
        raise ValueError(f"merged permissions differ: {sorted(permissions ^ ALLOWED_ANDROID_PERMISSIONS)}")
    if package != APP or not any(
        item.get("android:name") in {APP + ".MainActivity", ".MainActivity"}
        and _int_attr(item.get("android:exported", "0")) != 0
        for item in nodes.get("activity", [])
    ):
        raise ValueError("wrong application package or missing MainActivity")
    if not any(
        item.get("android:name") in {APP + ".SleepAudioService", ".SleepAudioService"}
        and _int_attr(item.get("android:exported", "1")) == 0
        and _int_attr(item.get("android:foregroundServiceType", "0")) == 2
        for item in nodes.get("service", [])
    ):
        raise ValueError("missing private media playback service")
    if any("bluetooth" in item.get("android:name", "").lower()
           for item in nodes.get("uses-feature", [])):
        raise ValueError("unexpected Bluetooth feature")
    if len(nodes.get("uses-sdk", [])) != 1:
        raise ValueError("expected one uses-sdk declaration")
    sdk = nodes["uses-sdk"][0]
    return {
        "package": package,
        "min_sdk": _int_attr(sdk["android:minSdkVersion"]),
        "target_sdk": _int_attr(sdk["android:targetSdkVersion"]),
        "debuggable": _int_attr(application.get("android:debuggable", "0")) != 0,
        "android_permissions": sorted(permissions),
        "private_receiver_permission": bool(declared),
    }


def check_payload(apk: Path, variant: str) -> None:
    with ZipFile(apk) as archive:
        files = archive.infolist()
        names = {item.filename for item in files if item.file_size > 0}
        if len(files) != len(set(archive.namelist())):
            raise ValueError("duplicate APK entries")
        required = {
            "AndroidManifest.xml", "classes.dex", "assets/flutter_assets/AssetManifest.bin",
            "assets/flutter_assets/assets/images/ip_master.webp",
        }
        if not required <= names:
            raise ValueError(f"missing APK entries: {sorted(required - names)}")
        engines = {name.rsplit("/", 1)[0] for name in names
                   if re.fullmatch(r"lib/[^/]+/libflutter\.so", name)}
        compiled = {name.rsplit("/", 1)[0] for name in names
                    if re.fullmatch(r"lib/[^/]+/libapp\.so", name)}
        if not engines or (variant == "debug" and (KERNEL not in names or compiled)):
            raise ValueError("missing engine or wrong debug artifacts")
        if variant == "release" and (KERNEL in names or engines != compiled):
            raise ValueError("release APK must use matching AOT libraries without debug kernel")
        overlap = max(map(len, MARKERS + APK_ANALYTICS_MARKERS)) - 1
        for item in files:
            name = item.filename.replace("\\", "/").lower()
            _check_analytics(name.encode())
            if (name.startswith("/") or ".." in name.split("/")
                    or name.endswith((".html", ".htm", ".js", ".dart", ".java", ".swift", ".apk"))
                    or any(marker in name.encode() for marker in MARKERS)):
                raise ValueError(f"unexpected APK entry: {name}")
            with archive.open(item) as stream:
                tail = b""
                while block := stream.read(1024 * 1024):
                    data = tail + block.lower()
                    _check_analytics(data)
                    for marker in MARKERS:
                        if marker in data:
                            raise ValueError(f"forbidden marker {marker.decode()} in {name}")
                    tail = data[-overlap:]


def inspect(apk: Path, variant: str, image: str | None = None, *, certificate: str | None = None) -> dict:
    if variant not in ("debug", "release"):
        raise ValueError("expected debug or release")
    if not apk.is_file():
        raise ValueError("expected an existing APK file")
    signature = run_tool(apk, image, "apksigner", "verify", "--print-certs", "{}")
    signers = re.findall(r"^Signer #\d+ certificate DN: (.+)$", signature, re.MULTILINE)
    if certificate is not None:
        digests = re.findall(r"^Signer #\d+ certificate SHA-256 digest: ([0-9a-fA-F]{64})\s*$", signature, re.MULTILINE)
        if (variant != "release" or len(signers) != 1 or "android debug" in signers[0].lower()
                or len(digests) != 1 or digests[0].lower() != certificate.lower()):
            raise ValueError("Distribution certificate mismatch")
    elif len(signers) != 1 or not re.search(r"(?:^|,\s*)CN=Android Debug(?:,|$)", signers[0]):
        raise ValueError("expected a single Android Debug test signer; distribution identity unverified")
    tree = run_tool(apk, image, "aapt", "dump", "xmltree", "{}", "AndroidManifest.xml")
    info = manifest_info(tree)
    if info["debuggable"] != (variant == "debug"):
        raise ValueError("wrong android:debuggable value for requested variant")
    check_payload(apk, variant)
    with apk.open("rb") as stream:
        sha256 = hashlib.file_digest(stream, "sha256").hexdigest()
    return {
        **info, "variant": variant, "apk_sha256": sha256,
        "signer": "Pinned distribution certificate" if certificate else "Android Debug", "signature_valid": True,
        "test_package_only": certificate is None, "production_ready": False, "ok": True,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path)
    parser.add_argument("--variant", required=True, choices=("debug", "release"))
    parser.add_argument("--docker-image", help="Local Flutter builder image containing SDK 35.0.0")
    parser.add_argument("--certificate-sha256", help="Expected release signer SHA-256, 64 hex digits")
    args = parser.parse_args()
    try:
        result = inspect(args.apk, args.variant, args.docker_image, certificate=args.certificate_sha256)
    except (OSError, ValueError, BadZipFile, KeyError, subprocess.SubprocessError) as exc:
        print(json.dumps({"ok": False, "production_ready": False, "error": str(exc)}), file=sys.stderr)
        return 1
    print(json.dumps(result, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())

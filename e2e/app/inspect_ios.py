"""APP-16: inspect an unpacked Flutter device build without executing it.

python3 -B -X utf8 e2e/app/inspect_ios.py frontend/build/ios/iphoneos/Runner.app --unsigned-ci

Only the no-codesign CI build is in scope. This is a static payload check,
never a signature, provisioning, distribution, or physical device approval.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import plistlib
import re
import struct
import sys
from collections.abc import Iterator
from pathlib import Path
from xml.parsers.expat import ExpatError

if __package__:
    from .inspect_apk import MARKERS
    from .verify_contracts_and_release import FORBIDDEN_ANALYTICS_MARKERS
else:
    from inspect_apk import MARKERS
    from verify_contracts_and_release import FORBIDDEN_ANALYTICS_MARKERS

APP = "com.mochi.fitsleep.mochiFitSleep"
ASSETS = "Frameworks/App.framework/flutter_assets/"
REQUIRED = {
    "Info.plist", "Runner", "Frameworks/Flutter.framework/Flutter",
    "Frameworks/App.framework/App", ASSETS + "AssetManifest.bin",
    ASSETS + "assets/images/ip_master.webp",
}
# Generic media controls and framework strings can occur in the Flutter engine.
# Use SDK-specific identifiers in binaries and the built plist for permission keys.
TOKENS = MARKERS + (
    b"hrsprobe", b"corebluetooth", b"healthkit", b"cbcentralmanager",
    b"mockidentity", b"weekdemo", b"simulatesync", b"window.demo",
    b"firebaseanalytics", b"sentry.framework", b"amplitude.framework",
    b"amplitude_flutter", b"amplitudeanalytics", b"sensorsanalytics",
) + tuple(s.encode() for s in FORBIDDEN_ANALYTICS_MARKERS if s != "amplitude")
OVERLAP = max(map(len, TOKENS)) - 1


class Rejected(ValueError):
    """Only fixed diagnostic messages may be exposed by the CLI."""


def _plist(path: Path) -> dict:
    try:
        with path.open("rb") as stream:
            data = plistlib.load(stream)
    except (ValueError, TypeError, IndexError, OverflowError, struct.error, ExpatError,
            plistlib.InvalidFileException) as exc:
        raise Rejected("invalid property list") from exc
    if not isinstance(data, dict) or not all(isinstance(k, str) for k in data):
        raise Rejected("invalid property list root")
    if any("UsageDescription" in key or key.startswith("NSBonjourServices") for key in data):
        raise Rejected("unapproved privacy permission")
    if data.get("NSPrivacyTracking") or data.get("NSPrivacyTrackingDomains"):
        raise Rejected("tracking is not approved")
    return data


def _runner_info(app: Path) -> str:
    info = _plist(app / "Info.plist")
    if (info.get("CFBundleIdentifier") != APP or info.get("CFBundleExecutable") != "Runner"
            or info.get("CFBundlePackageType") != "APPL"):
        raise Rejected("wrong application identity")
    if (info.get("CFBundleSupportedPlatforms") != ["iPhoneOS"]
            or info.get("DTPlatformName") != "iphoneos"):
        raise Rejected("expected an iPhoneOS device build")
    minimum = info.get("MinimumOSVersion")
    if not isinstance(minimum, str) or not re.fullmatch(r"\d+\.\d+(?:\.\d+)?", minimum):
        raise Rejected("missing or invalid minimum OS version")
    for key in ("UIBackgroundModes", "CFBundleURLTypes", "NSAppTransportSecurity",
                "UIRequiredDeviceCapabilities"):
        if any(k.startswith((key + "~", key + "-")) for k in info):
            raise Rejected("unexpected device-specific capability override")
    capabilities = info.get("UIRequiredDeviceCapabilities", [])
    if (not isinstance(capabilities, (list, dict))
            or any(not isinstance(k, str) or "bluetooth" in k.lower() for k in capabilities)):
        raise Rejected("unexpected device capability requirement")
    if info.get("UIBackgroundModes") != ["audio"]:
        raise Rejected("expected only audio background mode")
    if info.get("CFBundleURLTypes") != [{
        "CFBundleURLName": "com.mochi.fitsleep.auth",
        "CFBundleURLSchemes": ["mochifitsleep"],
        "CFBundleTypeRole": "Editor",
    }]:
        raise Rejected("unexpected authentication callback registration")
    if info.get("NSAppTransportSecurity"):
        raise Rejected("unexpected transport security override")
    with (app / "Runner").open("rb") as stream:
        header = stream.read(32)
    # Xcode's device target emits a thin 64-bit ARM Mach-O executable.
    if len(header) != 32 or struct.unpack_from("<II4xI", header) != (0xFEEDFACF, 0x100000C, 2):
        raise Rejected("expected an arm64 Mach-O runner")
    return minimum


def _entries(folder: Path) -> Iterator[Path]:
    for path in sorted(folder.iterdir()):
        if path.is_symlink():
            raise Rejected("symbolic links are not allowed in the app")
        if path.is_dir():
            if path.suffix.lower() in {".appex", ".app", ".xctest"}:
                raise Rejected("unexpected nested app, extension or test bundle")
            yield from _entries(path)
        elif path.is_file():
            yield path
        else:
            raise Rejected("unexpected non-file entry")


def inspect(app: Path) -> dict:
    if app.is_symlink() or not app.is_dir() or app.suffix != ".app":
        raise Rejected("expected an unpacked .app directory")
    if (app / "_CodeSignature").exists() or (app / "embedded.mobileprovision").exists():
        raise Rejected("signed or provisioned bundles are outside the unsigned CI check")
    digest = hashlib.sha256()
    found = set()
    for path in _entries(app):
        rel = path.relative_to(app).as_posix()
        name = rel.encode().lower()
        if (path.suffix.lower() in {".html", ".htm", ".js", ".dart", ".swift", ".ipa",
                                    ".mobileprovision", ".entitlements", ".p12"}
                or path.name.lower() == "kernel_blob.bin"
                or any(marker in name for marker in TOKENS)):
            raise Rejected("unexpected debug, source, probe or SDK entry")
        if rel != "Info.plist" and path.suffix.lower() in {".plist", ".xcprivacy"}:
            _plist(path)
        entry = hashlib.sha256()
        with path.open("rb") as stream:
            tail = b""
            while block := stream.read(1024 * 1024):
                entry.update(block)
                data = tail + block.lower()
                for marker in TOKENS:
                    if marker in data:
                        # Include only a fixed policy token, never file names or matched content.
                        raise Rejected("unapproved marker: " + marker.decode())
                tail = data[-OVERLAP:]
            if stream.tell():
                found.add(rel)
        digest.update(rel.encode() + b"\0" + entry.digest())
    if not REQUIRED <= found:
        raise Rejected("missing or empty Flutter device build component")
    minimum = _runner_info(app)
    return {
        "ok": True, "scope": "unsigned_ci_payload", "bundle_id": APP,
        "payload_sha256": digest.hexdigest(), "minimum_os": minimum,
        "background_modes": ["audio"], "signature_verified": False,
        "device_tested": False, "production_ready": False,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("app", type=Path)
    parser.add_argument("--unsigned-ci", required=True, action="store_true",
                        help="inspect only the no-codesign CI artifact")
    args = parser.parse_args()
    try:
        result = inspect(args.app)
    except (Rejected, OSError) as exc:
        message = str(exc) if isinstance(exc, Rejected) else "unreadable application bundle"
        print(json.dumps({"ok": False, "production_ready": False, "error": message}),
              file=sys.stderr)
        return 1
    print(json.dumps(result, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())

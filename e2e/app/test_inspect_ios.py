"""Synthetic bundle fixtures exercise the scanner, never device or release readiness."""

import json
import plistlib
import struct
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from e2e.app import inspect_ios as scan


class IOSPayloadTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.app = Path(temp.name) / "Runner.app"
        for rel in scan.REQUIRED:
            path = self.app / rel
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(b"fixture")
        (self.app / "Runner").write_bytes(
            struct.pack("<8I", 0xFEEDFACF, 0x100000C, 0, 2, 0, 0, 0, 0)
        )
        self.info = {
            "CFBundleIdentifier": "com.mochi.fitsleep.mochiFitSleep",
            "CFBundleExecutable": "Runner",
            "CFBundlePackageType": "APPL",
            "CFBundleSupportedPlatforms": ["iPhoneOS"],
            "DTPlatformName": "iphoneos",
            "MinimumOSVersion": "15.0",
            "UIBackgroundModes": ["audio"],
            "CFBundleURLTypes": [{
                "CFBundleTypeRole": "Editor",
                "CFBundleURLName": "com.mochi.fitsleep.auth",
                "CFBundleURLSchemes": ["mochifitsleep"],
            }],
        }
        self.write_info()

    def write_info(self, fmt=plistlib.FMT_BINARY, **updates):
        (self.app / "Info.plist").write_bytes(plistlib.dumps(self.info | updates, fmt=fmt))

    def test_binary_and_xml_payloads_never_grant_approval(self):
        for fmt in (plistlib.FMT_XML, plistlib.FMT_BINARY):
            self.write_info(fmt)
            result = scan.inspect(self.app)
            self.assertTrue(result["ok"])
            self.assertEqual(result["scope"], "unsigned_ci_payload")
            self.assertEqual(result["minimum_os"], "15.0")
            self.assertFalse(result["signature_verified"])
            self.assertFalse(result["device_tested"])
            self.assertFalse(result["production_ready"])
            self.assertEqual(result["payload_sha256"], scan.inspect(self.app)["payload_sha256"])
            (self.app / "assets.car").write_bytes(fmt.name.encode())
            self.assertNotEqual(result["payload_sha256"], scan.inspect(self.app)["payload_sha256"])

    def test_rejects_wrong_app_simulator_and_redirects(self):
        for key, value in [
            ("CFBundleIdentifier", "wrong.app"),
            ("CFBundleExecutable", "Other"),
            ("CFBundlePackageType", "FMWK"),
            ("CFBundleSupportedPlatforms", ["iPhoneSimulator"]),
            ("DTPlatformName", "iphonesimulator"),
            ("MinimumOSVersion", "not-set"),
            ("CFBundleURLTypes", self.info["CFBundleURLTypes"] + [{"CFBundleURLSchemes": ["other"]}]),
            ("NSAppTransportSecurity", {"NSAllowsArbitraryLoads": True}),
        ]:
            with self.subTest(key=key), self.assertRaises(scan.Rejected):
                self.write_info(**{key: value})
                scan.inspect(self.app)

    def test_unapproved_permissions_and_background_modes(self):
        for key, value in [
            ("NSBluetoothAlwaysUsageDescription", "test"),
            ("NSHealthShareUsageDescription", "test"),
            ("NSCameraUsageDescription~ipad", "test"),
            ("NSUserTrackingUsageDescription", "test"),
            ("NSBonjourServices", ["_dartVmService._tcp"]),
            ("UIRequiredDeviceCapabilities", ["arm64", "bluetooth-le"]),
            ("UIRequiredDeviceCapabilities", {"bluetooth-le": True}),
            ("UIBackgroundModes", []),
            ("UIBackgroundModes", ["audio", "bluetooth-central"]),
            ("UIBackgroundModes~ipad", ["location"]),
        ]:
            with self.subTest(key=key), self.assertRaises(scan.Rejected):
                self.write_info(**{key: value})
                scan.inspect(self.app)

    def test_embedded_privacy_manifest(self):
        manifest = self.app / "Frameworks" / "Flutter.framework" / "PrivacyInfo.xcprivacy"
        manifest.write_bytes(plistlib.dumps({"NSPrivacyTracking": False}))
        self.assertTrue(scan.inspect(self.app)["ok"])
        for value in [{"NSPrivacyTracking": True}, {"NSPrivacyTrackingDomains": ["example.invalid"]}]:
            manifest.write_bytes(plistlib.dumps(value))
            with self.assertRaisesRegex(scan.Rejected, "tracking"):
                scan.inspect(self.app)

    def test_incomplete_or_non_device_payload(self):
        for rel in scan.REQUIRED:
            path = self.app / rel
            previous = path.read_bytes()
            path.write_bytes(b"")
            with self.subTest(rel=rel), self.assertRaisesRegex(scan.Rejected, "missing"):
                scan.inspect(self.app)
            path.write_bytes(previous)
        (self.app / "Runner").write_bytes(b"not a binary")
        with self.assertRaisesRegex(scan.Rejected, "Mach-O"):
            scan.inspect(self.app)

    def test_malformed_metadata(self):
        for invalid in [b"not a plist", b"bplist00bad", b"<?xml version='1.0'?><plist>", plistlib.dumps([])]:
            (self.app / "Info.plist").write_bytes(invalid)
            with self.assertRaises(scan.Rejected):
                scan.inspect(self.app)

    def test_refuses_signed_or_provisioned_bundles(self):
        for name in ["_CodeSignature", "embedded.mobileprovision"]:
            path = self.app / name
            path.touch()
            with self.assertRaisesRegex(scan.Rejected, "signed or provisioned"):
                scan.inspect(self.app)
            path.unlink()

    def test_debug_source_and_probe_entries(self):
        for name in [scan.ASSETS + "kernel_blob.bin", "index.HTML", "Example.dart", "HRSProbe"]:
            path = self.app / name
            path.write_bytes(b"fixture")
            with self.subTest(name=name), self.assertRaises(scan.Rejected):
                scan.inspect(self.app)
            path.unlink()

    def test_embedded_test_targets_and_extensions(self):
        for name in ["Tests.xctest", "Watch.app", "Widget.appex"]:
            nested = self.app / name
            nested.mkdir()
            with self.assertRaisesRegex(scan.Rejected, "nested"):
                scan.inspect(self.app)
            nested.rmdir()

    def test_binary_markers_across_chunk_boundary(self):
        for marker in [b"SampleIdentity", b"CoreBluetooth", b"HealthKit", b"FirebaseAnalytics"]:
            (self.app / "Frameworks/App.framework/App").write_bytes(b"." * (1024 * 1024 - 3) + marker)
            with self.subTest(marker=marker), self.assertRaisesRegex(scan.Rejected, "marker"):
                scan.inspect(self.app)

    def test_cli_failure_does_not_echo_sensitive_contents_or_paths(self):
        (self.app / "private-test-identifier.dart").write_text("private-test-value", encoding="utf-8")
        run = subprocess.run(
            [sys.executable, "-B", scan.__file__, str(self.app), "--unsigned-ci"],
            capture_output=True, text=True, timeout=15,
        )
        self.assertEqual(run.returncode, 1)
        self.assertNotIn("private-test-", run.stdout + run.stderr)
        self.assertNotIn(str(self.app), run.stdout + run.stderr)
        result = json.loads(run.stderr)
        self.assertFalse(result["production_ready"] or result["ok"])


if __name__ == "__main__":
    unittest.main()

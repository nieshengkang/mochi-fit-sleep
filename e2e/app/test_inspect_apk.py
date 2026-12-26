"""APP-16 negative fixtures. Run via python -B -m unittest e2e.app.test_inspect_apk -v."""

import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
from zipfile import ZipFile

if __package__:
    from . import inspect_apk as scan
else:
    import inspect_apk as scan


def tree(debug: bool = False) -> str:
    permissions = sorted(scan.ALLOWED_ANDROID_PERMISSIONS | {scan.RECEIVER_PERMISSION})
    uses = "".join(
        f'    E: uses-permission (line=7)\n      A: android:name(0x01010003)="{name}" (Raw: "{name}")\n'
        for name in permissions
    )
    flag = "      A: android:debuggable(0x0101000f)=(type 0x12)0xffffffff\n" if debug else ""
    return (
        f'  E: manifest (line=2)\n    A: package="{scan.APP}" (Raw: "{scan.APP}")\n'
        "    E: uses-sdk (line=2)\n      A: android:minSdkVersion=(type 0x10)0x18\n"
        "      A: android:targetSdkVersion=(type 0x10)0x23\n"
        f'    E: permission (line=3)\n      A: android:name(0x01010003)="{scan.RECEIVER_PERMISSION}"\n'
        "      A: android:protectionLevel(0x01010009)=(type 0x11)0x2\n"
        f"{uses}    E: application (line=21)\n{flag}"
        f'      E: service (line=22)\n        A: android:name="{scan.APP}.SleepAudioService"\n'
        "        A: android:exported=(type 0x12)0x0\n"
        "        A: android:foregroundServiceType=(type 0x11)0x2\n"
        f'      E: activity (line=24)\n        A: android:name(0x01010003)="{scan.APP}.MainActivity"\n'
        "        A: android:exported=(type 0x12)0xffffffff\n"
    )


class ApkTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.apk = Path(temp.name) / "candidate.apk"

    def fixture(self, debug=False, extra=None):
        entries = {
            "AndroidManifest.xml": b"test",
            "classes.dex": b"test",
            "assets/flutter_assets/AssetManifest.bin": b"test",
            "assets/flutter_assets/assets/images/ip_master.webp": b"test",
            "lib/arm64-v8a/libflutter.so": b"test",
            scan.KERNEL if debug else "lib/arm64-v8a/libapp.so": b"test",
        }
        with ZipFile(self.apk, "w") as archive:
            for key, data in (entries | (extra or {})).items():
                archive.writestr(key, data)

    def inspect_fixture(self, variant, manifest):
        signer = "Signer #1 certificate DN: C=US, O=Android, CN=Android Debug\n"
        with patch.object(scan, "run_tool", side_effect=[signer, manifest]):
            return scan.inspect(self.apk, variant)

    def test_release_signer_pinning(self):
        self.fixture()
        digest = "ab" * 32
        for name, expected, valid in [("Team", digest, True), ("Team", "00"*32, False),
                                      ("Android Debug", digest, False)]:
            output = (f"Signer #1 certificate DN: CN={name}\n"
                      f"Signer #1 certificate SHA-256 digest: {digest}\n")
            with patch.object(scan, "run_tool", side_effect=[output, tree()]):
                if valid:
                    result = scan.inspect(self.apk, "release", certificate=expected)
                    self.assertFalse(result["production_ready"])
                else:
                    with self.assertRaises(ValueError):
                        scan.inspect(self.apk, "release", certificate=expected)

    def test_debug_and_release_are_test_only(self):
        for variant in ["release", "debug"]:
            debug = variant == "debug"
            self.fixture(debug)
            result = self.inspect_fixture(variant, tree(debug))
            self.assertTrue(result["ok"] and result["test_package_only"])
            self.assertFalse(result["production_ready"])
            self.assertEqual(debug, result["debuggable"])
            self.assertTrue(result["private_receiver_permission"])

    def test_wrong_identity_or_malformed_manifest(self):
        for candidate in ["", tree().replace(scan.APP, "other"), tree().replace("MainActivity", "Other")]:
            with self.assertRaises(ValueError):
                scan.manifest_info(candidate)

    def test_platform_permission_creep_and_bluetooth_features(self):
        for tag, name in [
            ("uses-permission-sdk-23", "android.permission.BLUETOOTH_SCAN"),
            ("uses-permission", "android.permission.POST_NOTIFICATIONS_OTHER"),
            ("uses-feature", "android.hardware.bluetooth_le"),
        ]:
            with self.assertRaises(ValueError):
                scan.manifest_info(tree() + f'    E: {tag}\n      A: android:name="{name}"\n')

    def test_audio_service_must_be_private_and_media_only(self):
        for xml in [
            tree().replace("exported=(type 0x12)0x0", "exported=(type 0x12)0xffffffff"),
            tree().replace("foregroundServiceType=(type 0x11)0x2", "foregroundServiceType=(type 0x11)0x12"),
        ]:
            with self.assertRaisesRegex(ValueError, "playback service"):
                scan.manifest_info(xml)

    def test_private_guard_requires_signature_protection(self):
        with self.assertRaisesRegex(ValueError, "protection"):
            scan.manifest_info(tree().replace("(type 0x11)0x2", "(type 0x11)0x0"))

    def test_debuggable_or_kernel_in_release(self):
        self.fixture()
        with self.assertRaisesRegex(ValueError, "debuggable"):
            self.inspect_fixture("release", tree(True))
        self.fixture(debug=True)
        with self.assertRaisesRegex(ValueError, "AOT"):
            self.inspect_fixture("release", tree())

    def test_incomplete_or_mismatched_package(self):
        for extra in [
            {"classes.dex": b""},
            {"lib/arm64-v8a/libflutter.so": b""},
            {"lib/x86_64/libapp.so": b"unmatched"},
        ]:
            self.fixture(extra=extra)
            with self.assertRaises(ValueError):
                scan.check_payload(self.apk, "release")

    def test_flutter_transport_identifiers_are_not_demo_evidence(self):
        self.fixture(debug=True, extra={
            scan.KERNEL: b"Icons.fast_forward MediaAction.fastForward",
            "classes2.dex": b"android/media/session/PlaybackState.ACTION_FAST_FORWARD",
        })
        scan.check_payload(self.apk, "debug")

    def test_demo_and_probe_leaks_include_chunk_boundaries(self):
        for extra in [
            {"assets/Prototype/index.html": b"x"},
            {"assets/e2e/BLE/probe.dat": b"x"},
            {"classes2.dex": b"Lmochi/probe/android/AndroidProbe;"},
            {"assets/flutter_assets/blob": b"X" * (1024 * 1024 - 3) + b"mockWeek"},
            {"lib/arm64-v8a/libapp.so": b"meiqiu_habits_icon_edition_v1"},
        ]:
            self.fixture(extra=extra)
            with self.assertRaises(ValueError):
                scan.check_payload(self.apk, "release")

    def test_analytics_sdk_descriptors_and_plugin_ids_in_both_builds(self):
        for variant in ("debug", "release"):
            debug = variant == "debug"
            dart = scan.KERNEL if debug else "lib/arm64-v8a/libapp.so"
            for name, data in [
                ("classes2.dex", b"Lcom/google/firebase/analytics/FirebaseAnalytics;"),
                ("classes.dex", b"Lcom/umeng/analytics/MobclickAgent;"),
                ("classes.dex", b"com.sensorsdata.analytics.android.sdk.SensorsDataAPI"),
                ("classes.dex", b"Lcom/amplitude/api/AmplitudeClient;"),
                (dart, b"package:firebase_analytics/src/analytics.dart"),
                (dart, b"package:umeng_common_sdk/umeng_common_sdk.dart"),
                ("firebase-analytics.properties", b"test"),
            ]:
                with self.subTest(variant=variant, entry=name, data=data):
                    self.fixture(debug=debug, extra={name: data})
                    with self.assertRaisesRegex(ValueError, "analytics SDK"):
                        scan.check_payload(self.apk, variant)

    def test_utf16_and_dex_sdk_markers_straddling_chunks(self):
        for variant in ("debug", "release"):
            for entry, token in [
                ("AndroidManifest.xml", "com.google.android.gms.measurement.AppMeasurementService".encode("utf-16-le")),
                ("classes2.dex", b"Lcom/umeng/analytics/MobclickAgent;"),
            ]:
                with self.subTest(variant=variant, entry=entry):
                    data = b"x" * (1024 * 1024 - 3) + token
                    self.fixture(debug=variant == "debug", extra={entry: data})
                    with self.assertRaisesRegex(ValueError, "analytics SDK"):
                        scan.check_payload(self.apk, variant)

    def test_generic_audio_and_measurement_terms_are_not_sdk_evidence(self):
        for variant in ("debug", "release"):
            self.fixture(debug=variant == "debug", extra={
                "classes.dex": b"Amplitude Measurement Analytics FirebaseCore MediaAnalytics",
                "lib/arm64-v8a/libflutter.so": b"tapAmplitude com.example.analytics.Player",
            })
            scan.check_payload(self.apk, variant)

    def test_unsigned_and_unknown_signers_are_not_distribution_proof(self):
        self.fixture()
        with patch.object(scan, "run_tool", return_value="Signer #1 certificate DN: CN=Other"):
            with self.assertRaisesRegex(ValueError, "identity unverified"):
                scan.inspect(self.apk, "release")
        with patch.object(scan, "run_tool", side_effect=subprocess.CalledProcessError(1, "apksigner")):
            with self.assertRaises(subprocess.CalledProcessError):
                scan.inspect(self.apk, "release")


if __name__ == "__main__":
    unittest.main()

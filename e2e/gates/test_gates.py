"""Positive and independent negative tests for APP-04 architecture/isolation gates."""

from __future__ import annotations

import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

GATES_DIR = Path(__file__).resolve().parent
SCRIPT = GATES_DIR / "check_architecture_and_isolation.py"
REPO_ROOT = GATES_DIR.parents[1]


def _run_gate(root: Path) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [sys.executable, "-B", "-X", "utf8", str(SCRIPT), "--root", str(root)],
        capture_output=True,
        text=True,
        check=False,
    )


def _create_clean_fixture(base: Path) -> Path:
    (base / "frontend" / "lib").mkdir(parents=True)
    (base / "frontend" / "android" / "app" / "src" / "main").mkdir(parents=True)
    (base / "frontend" / "ios" / "Runner").mkdir(parents=True)
    (base / "backend" / "app").mkdir(parents=True)
    (base / "docs" / "04-api").mkdir(parents=True)

    (base / "frontend" / "pubspec.yaml").write_text(
        "name: mochi_fit_sleep\ndependencies:\n  flutter:\n    sdk: flutter\n",
        encoding="utf-8",
    )
    (base / "frontend" / "lib" / "main.dart").write_text(
        "void main() {}\n", encoding="utf-8"
    )
    (base / "frontend" / "android" / "app" / "src" / "main" / "AndroidManifest.xml").write_text(
        "<manifest><application/></manifest>\n", encoding="utf-8"
    )
    (base / "frontend" / "ios" / "Runner" / "Info.plist").write_text(
        "<plist><dict/></plist>\n", encoding="utf-8"
    )
    (base / "backend" / "app" / "main.py").write_text(
        "def readyz():\n    return check_db_connection()\n", encoding="utf-8"
    )
    shutil.copy2(
        REPO_ROOT / "docs" / "04-api" / "openapi.yaml",
        base / "docs" / "04-api" / "openapi.yaml",
    )
    return base


class ArchitectureAndIsolationGateTests(unittest.TestCase):
    def test_real_repository_passes_all_gates(self) -> None:
        res = _run_gate(REPO_ROOT)
        self.assertEqual(res.returncode, 0, res.stderr + res.stdout)
        self.assertIn("GATE OK: 5/5 checks passed", res.stdout)

    def test_negative_cross_layer_reference_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = _create_clean_fixture(Path(tmp))
            (root / "frontend" / "lib" / "bad.dart").write_text(
                "const ref = 'prototype/js/state.js';\n", encoding="utf-8"
            )
            (root / "backend" / "app" / "bad.py").write_text(
                "import frontend\n", encoding="utf-8"
            )
            res = _run_gate(root)
            self.assertNotEqual(res.returncode, 0)
            self.assertIn("[ARCH-CROSS-LAYER]", res.stderr)
            self.assertIn("frontend/lib/bad.dart:1", res.stderr)
            self.assertIn("backend/app/bad.py:1", res.stderr)

    def test_negative_demo_and_fast_forward_markers_fail(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = _create_clean_fixture(Path(tmp))
            (root / "frontend" / "lib" / "debug_leak.dart").write_text(
                "const clockOffset = 3600;\nconst fastForward = true;\n",
                encoding="utf-8",
            )
            (root / "backend" / "app" / "leak.py").write_text(
                "SAMPLE_USER = 'fake_identity'\n", encoding="utf-8"
            )
            res = _run_gate(root)
            self.assertNotEqual(res.returncode, 0)
            self.assertIn("[REL-ISOLATION-DEMO]", res.stderr)
            self.assertIn("clockOffset", res.stderr)
            self.assertIn("fake_identity", res.stderr)

    def test_negative_unapproved_ble_or_health_permission_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = _create_clean_fixture(Path(tmp))
            (
                root / "frontend" / "android" / "app" / "src" / "main" / "AndroidManifest.xml"
            ).write_text(
                '<manifest><uses-permission android:name="android.permission.BLUETOOTH_SCAN"/></manifest>\n',
                encoding="utf-8",
            )
            (root / "frontend" / "pubspec.yaml").write_text(
                "name: mochi_fit_sleep\ndependencies:\n  flutter_blue_plus: ^1.0.0\n",
                encoding="utf-8",
            )
            res = _run_gate(root)
            self.assertNotEqual(res.returncode, 0)
            self.assertIn("[REL-FAIL-CLOSED-CAP]", res.stderr)
            self.assertIn("BLUETOOTH_SCAN", res.stderr)
            self.assertIn("flutter_blue", res.stderr)

    def test_negative_backend_async_blocking_and_hardcoded_dsn_fail(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = _create_clean_fixture(Path(tmp))
            (root / "backend" / "app" / "main.py").write_text(
                "DSN = 'mysql+pymysql://u:secret123@127.0.0.1/db'\n"
                "async def readyz():\n"
                "    return check_db_connection()\n",
                encoding="utf-8",
            )
            res = _run_gate(root)
            self.assertNotEqual(res.returncode, 0)
            self.assertIn("[BE-SYNC-AND-SECRET]", res.stderr)
            self.assertIn("hardcoded MySQL DSN credential", res.stderr)
            self.assertIn("async handler 'readyz'", res.stderr)

    def test_negative_broken_openapi_ref_fails(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = _create_clean_fixture(Path(tmp))
            (root / "docs" / "04-api" / "openapi.yaml").write_text(
                "openapi: 3.1.0\n"
                "info:\n  title: bad\n  version: 1.0.0\n"
                "paths:\n"
                "  /me:\n"
                "    get:\n"
                "      operationId: getMe\n"
                "      responses:\n"
                "        '200':\n"
                "          description: ok\n"
                "          content:\n"
                "            application/json:\n"
                "              schema:\n"
                "                $ref: '#/components/schemas/MissingModel'\n",
                encoding="utf-8",
            )
            res = _run_gate(root)
            self.assertNotEqual(res.returncode, 0)
            self.assertIn("[CONTRACT-OPENAPI]", res.stderr)
            self.assertIn("MissingModel", res.stderr)


if __name__ == "__main__":
    unittest.main(verbosity=2)

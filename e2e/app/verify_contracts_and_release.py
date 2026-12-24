"""APP-16: OpenAPI 3.1 <-> FastAPI route parity, fail-closed config, demo isolation,
no-analytics, and minimal-permission release scan.

Usage (from repo root via backend uv env or system python):
    cd backend && uv run python -B -X utf8 ../e2e/app/verify_contracts_and_release.py
"""

from __future__ import annotations

import json
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Any

REPO_ROOT = Path(__file__).resolve().parents[2]
BACKEND_DIR = REPO_ROOT / "backend"
FRONTEND_DIR = REPO_ROOT / "frontend"
OPENAPI_PATH = REPO_ROOT / "docs" / "04-api" / "openapi.yaml"

HTTP_METHODS = {"get", "post", "put", "patch", "delete"}
PARAM_RE = re.compile(r"\{[^}]+\}")

ALLOWED_ANDROID_PERMISSIONS = {
    "android.permission.INTERNET",
    "android.permission.FOREGROUND_SERVICE",
    "android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK",
    "android.permission.WAKE_LOCK",
    "android.permission.POST_NOTIFICATIONS",
}

FORBIDDEN_DEMO_MARKERS = [
    ("fastForward", re.compile(r"\bfastForward\b|\bfast_forward\b")),
    ("demoIdentity", re.compile(r"\bdemoIdentity\b|\bmockIdentity\b|\bfakeLogin\b")),
    ("mockWeek", re.compile(r"\bmockWeek\b|\bweekDemo\b|\bprototypeDemo\b")),
    ("localMockSync", re.compile(r"\blocalMockSync\b|\bsimulateSync\b")),
    ("timeSlotSwitcher", re.compile(r"\btimeSlotSwitcher\b|\bdebugTimeOverride\b")),
    ("window.demo", re.compile(r"\bwindow\.demo\b")),
]

FORBIDDEN_ANALYTICS_MARKERS = [
    "firebase_analytics",
    "google_analytics",
    "sentry_flutter",
    "sentry-sdk",
    "umeng",
    "sensors_analytics",
    "mixpanel",
    "amplitude",
    "posthog",
    "segment_analytics",
    "analytics_segment",
    "bugly",
    "growingio",
]

FORBIDDEN_WEARABLE_MARKERS = [
    "BLUETOOTH",
    "HEALTH_CONNECT",
    "HealthKit",
    "NSHealthShareUsageDescription",
    "NSHealthUpdateUsageDescription",
    "NSBluetoothAlwaysUsageDescription",
    "NSBluetoothPeripheralUsageDescription",
    "BODY_SENSORS",
    "ACTIVITY_RECOGNITION",
    "flutter_blue",
    "reactive_ble",
    "health:",
    "pedometer",
    "CoreBluetooth",
]

ALLOWED_NON_OPENAPI_SERVER_ROUTES = {
    ("GET", "/healthz"),
    ("GET", "/readyz"),
}


def _normalize_path(path: str) -> str:
    return PARAM_RE.sub("{}", path.rstrip("/") or "/")


def _parse_openapi_operations(openapi_path: Path) -> set[tuple[str, str]]:
    text = openapi_path.read_text(encoding="utf-8")
    ops: set[tuple[str, str]] = set()
    in_paths = False
    current_path: str | None = None
    for raw_line in text.splitlines():
        if raw_line.startswith("paths:"):
            in_paths = True
            continue
        if in_paths and raw_line and not raw_line.startswith(" "):
            break
        if not in_paths:
            continue
        m_path = re.match(r"^  (/[^\s:]+):\s*$", raw_line)
        if m_path:
            current_path = m_path.group(1)
            continue
        if current_path is not None:
            m_method = re.match(r"^    ([a-z]+):\s*$", raw_line)
            if m_method and m_method.group(1) in HTTP_METHODS:
                method = m_method.group(1).upper()
                full_path = current_path if current_path.startswith("/api/") else f"/api/v1{current_path}"
                ops.add((method, _normalize_path(full_path)))
    return ops


def check_openapi_route_parity() -> dict[str, Any]:
    if str(BACKEND_DIR) not in sys.path:
        sys.path.insert(0, str(BACKEND_DIR))
    from app.config import Settings
    from app.main import create_app

    cfg = Settings(
        env="test",
        database_url="mysql+pymysql://placeholder:placeholder@127.0.0.1:3306/mochi_scan_isolated",
    )
    app = create_app(cfg)
    schema = app.openapi()
    fastapi_ops: set[tuple[str, str]] = set()
    for path, path_item in (schema.get("paths") or {}).items():
        if not isinstance(path_item, dict):
            continue
        for method in path_item.keys():
            if method.lower() in HTTP_METHODS:
                fastapi_ops.add((method.upper(), _normalize_path(path)))

    spec_ops = _parse_openapi_operations(OPENAPI_PATH)
    missing_in_server = sorted(spec_ops - fastapi_ops)
    extra_in_server = sorted(fastapi_ops - spec_ops - ALLOWED_NON_OPENAPI_SERVER_ROUTES)
    ok = (
        not missing_in_server
        and not extra_in_server
        and app.docs_url is None
        and app.redoc_url is None
        and app.openapi_url is None
    )
    return {
        "check": "openapi_route_parity",
        "ok": ok,
        "openapi_operation_count": len(spec_ops),
        "fastapi_route_count": len(fastapi_ops),
        "missing_in_server": [f"{m} {p}" for m, p in missing_in_server],
        "extra_in_server": [f"{m} {p}" for m, p in extra_in_server],
        "docs_disabled": app.docs_url is None and app.redoc_url is None and app.openapi_url is None,
    }


def check_fail_closed_defaults() -> dict[str, Any]:
    if str(BACKEND_DIR) not in sys.path:
        sys.path.insert(0, str(BACKEND_DIR))
    from app.config import Settings

    cfg = Settings(
        env="test",
        database_url="mysql+pymysql://placeholder:placeholder@127.0.0.1:3306/mochi_scan_isolated",
    )
    switches = {
        "auth_password_enabled": cfg.auth_password_enabled,
        "auth_wechat_enabled": cfg.auth_wechat_enabled,
        "auth_apple_enabled": cfg.auth_apple_enabled,
        "email_delivery_enabled": cfg.email_delivery_enabled,
    }
    prod_rejected = False
    try:
        Settings(
            env="local",
            database_url="mysql+pymysql://placeholder:placeholder@127.0.0.1:3306/mochi_prod",
        )
    except Exception:
        prod_rejected = True

    forbidden_env_rejected = False
    try:
        Settings(
            env="production",
            database_url="mysql+pymysql://placeholder:placeholder@127.0.0.1:3306/mochi_scan_isolated",
        )
    except Exception:
        forbidden_env_rejected = True

    ok = (
        all(val is False for val in switches.values())
        and prod_rejected
        and forbidden_env_rejected
        and cfg.max_future_clock_skew_ms == 300_000
        and cfg.allowed_sleep_track_ids == ("rain_purr_v1",)
    )
    return {
        "check": "fail_closed_backend_defaults",
        "ok": ok,
        "default_switches": switches,
        "prod_db_rejected": prod_rejected,
        "production_env_rejected": forbidden_env_rejected,
        "max_future_clock_skew_ms": cfg.max_future_clock_skew_ms,
        "allowed_sleep_track_ids": list(cfg.allowed_sleep_track_ids),
    }


def check_demo_isolation() -> dict[str, Any]:
    findings: list[str] = []
    lib_dir = FRONTEND_DIR / "lib"
    scanned_files = 0
    for dart_file in sorted(lib_dir.rglob("*.dart")):
        scanned_files += 1
        content = dart_file.read_text(encoding="utf-8")
        rel = dart_file.relative_to(REPO_ROOT).as_posix()
        for label, pattern in FORBIDDEN_DEMO_MARKERS:
            if pattern.search(content):
                findings.append(f"{rel}: matched {label}")
    return {
        "check": "frontend_demo_isolation",
        "ok": not findings,
        "scanned_dart_files": scanned_files,
        "findings": findings,
    }


def check_no_analytics_tracking() -> dict[str, Any]:
    findings: list[str] = []
    targets: list[Path] = [
        FRONTEND_DIR / "pubspec.yaml",
        BACKEND_DIR / "pyproject.toml",
    ]
    targets.extend(sorted((FRONTEND_DIR / "lib").rglob("*.dart")))
    targets.extend(sorted((BACKEND_DIR / "app").rglob("*.py")))
    for path in targets:
        lowered = path.read_text(encoding="utf-8").lower()
        rel = path.relative_to(REPO_ROOT).as_posix()
        for marker in FORBIDDEN_ANALYTICS_MARKERS:
            if marker.lower() in lowered:
                findings.append(f"{rel}: contains analytics marker '{marker}'")
    return {
        "check": "no_unapproved_analytics_events",
        "ok": not findings,
        "scanned_files": len(targets),
        "findings": findings,
    }


def check_permissions_and_wearable_gate() -> dict[str, Any]:
    findings: list[str] = []
    manifest_path = FRONTEND_DIR / "android" / "app" / "src" / "main" / "AndroidManifest.xml"
    tree = ET.parse(manifest_path)
    root = tree.getroot()
    android_ns = "{http://schemas.android.com/apk/res/android}"
    actual_perms = sorted(
        elem.attrib.get(f"{android_ns}name", "")
        for elem in root.findall("uses-permission")
    )
    unexpected_perms = [p for p in actual_perms if p not in ALLOWED_ANDROID_PERMISSIONS]
    for p in unexpected_perms:
        findings.append(f"AndroidManifest.xml: unexpected permission '{p}'")

    info_plist = FRONTEND_DIR / "ios" / "Runner" / "Info.plist"
    plist_text = info_plist.read_text(encoding="utf-8")
    pubspec_text = (FRONTEND_DIR / "pubspec.yaml").read_text(encoding="utf-8")
    manifest_text = manifest_path.read_text(encoding="utf-8")
    for label, text in (
        ("AndroidManifest.xml", manifest_text),
        ("Info.plist", plist_text),
        ("pubspec.yaml", pubspec_text),
    ):
        for marker in FORBIDDEN_WEARABLE_MARKERS:
            if marker in text:
                findings.append(f"{label}: contains unapproved wearable/health marker '{marker}'")

    return {
        "check": "permissions_and_wearable_gate",
        "ok": not findings,
        "android_permissions": actual_perms,
        "unexpected_android_permissions": unexpected_perms,
        "findings": findings,
    }


def main() -> None:
    results = [
        check_openapi_route_parity(),
        check_fail_closed_defaults(),
        check_demo_isolation(),
        check_no_analytics_tracking(),
        check_permissions_and_wearable_gate(),
    ]
    all_ok = all(item["ok"] for item in results)
    summary = {
        "suite": "APP-16 contracts & release scan",
        "passed": sum(1 for item in results if item["ok"]),
        "total": len(results),
        "all_ok": all_ok,
        "results": results,
    }
    print(json.dumps(summary, ensure_ascii=False, indent=2))
    if not all_ok:
        raise SystemExit(1)


if __name__ == "__main__":
    main()

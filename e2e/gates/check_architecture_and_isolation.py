"""Architecture boundary, release isolation, and OpenAPI contract gate checks."""

from __future__ import annotations

import argparse
import ast
import json
import re
import sys
from pathlib import Path
from typing import Iterable

import yaml

POLICY_PATH = Path(__file__).resolve().with_name("policy.json")
HARDCODED_MYSQL_RE = re.compile(r"mysql\+pymysql://[^:\s'\"{}]+:[^@\s*'\"{}]+@")
PY_CROSS_IMPORT_RE = re.compile(r"^\s*(?:from|import)\s+(frontend|prototype|e2e)\b")


def load_policy(policy_path: Path = POLICY_PATH) -> dict:
    """Load isolation and boundary rules from policy.json."""
    return json.loads(policy_path.read_text(encoding="utf-8"))


def _iter_files(directory: Path, suffixes: tuple[str, ...]) -> Iterable[Path]:
    if not directory.is_dir():
        return []
    return sorted(
        p for p in directory.rglob("*") if p.is_file() and p.suffix.lower() in suffixes
    )


def _scan_tokens(
    root: Path,
    files: Iterable[Path],
    tokens: Iterable[str],
    rule_id: str,
    violations: list[str],
) -> None:
    token_list = list(tokens)
    for file_path in files:
        rel = file_path.relative_to(root).as_posix()
        text = file_path.read_text(encoding="utf-8", errors="replace")
        for lineno, line in enumerate(text.splitlines(), start=1):
            lowered = line.lower()
            for token in token_list:
                if token.lower() in lowered:
                    violations.append(
                        f"[{rule_id}] {rel}:{lineno} - forbidden token {token!r}"
                    )


def check_cross_layer(root: Path, policy: dict, violations: list[str]) -> None:
    """ARCH-CROSS-LAYER: forbid cross-layer or prototype imports/references."""
    rules = policy["forbidden_cross_layer"]
    dart_files = _iter_files(root / "frontend" / "lib", (".dart",))
    _scan_tokens(root, dart_files, rules["frontend_lib"], "ARCH-CROSS-LAYER", violations)

    py_files = _iter_files(root / "backend" / "app", (".py",))
    _scan_tokens(root, py_files, rules["backend_app"], "ARCH-CROSS-LAYER", violations)
    for py_file in py_files:
        rel = py_file.relative_to(root).as_posix()
        for lineno, line in enumerate(
            py_file.read_text(encoding="utf-8", errors="replace").splitlines(), start=1
        ):
            if PY_CROSS_IMPORT_RE.match(line):
                violations.append(
                    f"[ARCH-CROSS-LAYER] {rel}:{lineno} - forbidden cross-layer import"
                )


def check_demo_isolation(root: Path, policy: dict, violations: list[str]) -> None:
    """REL-ISOLATION-DEMO: keep prototype/demo/fast-forward markers out of app & backend."""
    targets: list[Path] = []
    targets.extend(_iter_files(root / "frontend" / "lib", (".dart",)))
    targets.extend(_iter_files(root / "backend" / "app", (".py",)))
    for manifest in (
        root / "frontend" / "pubspec.yaml",
        root / "frontend" / "pubspec.lock",
    ):
        if manifest.is_file():
            targets.append(manifest)
    _scan_tokens(
        root, targets, policy["forbidden_demo_tokens"], "REL-ISOLATION-DEMO", violations
    )


def check_fail_closed_capabilities(
    root: Path, policy: dict, violations: list[str]
) -> None:
    """REL-FAIL-CLOSED-CAP: block unapproved BLE, HealthKit/Connect, and location SDKs."""
    candidates = [
        root / "frontend" / "pubspec.yaml",
        root / "frontend" / "pubspec.lock",
        root / "frontend" / "android" / "app" / "src" / "main" / "AndroidManifest.xml",
        root / "frontend" / "ios" / "Runner" / "Info.plist",
    ]
    existing = [p for p in candidates if p.is_file()]
    _scan_tokens(
        root,
        existing,
        policy["forbidden_unapproved_capabilities"],
        "REL-FAIL-CLOSED-CAP",
        violations,
    )


def check_backend_sync_and_secrets(root: Path, violations: list[str]) -> None:
    """BE-SYNC-AND-SECRET: enforce sync DB handlers and reject hardcoded MySQL credentials."""
    app_dir = root / "backend" / "app"
    for py_file in _iter_files(app_dir, (".py",)):
        rel = py_file.relative_to(root).as_posix()
        text = py_file.read_text(encoding="utf-8", errors="replace")
        for lineno, line in enumerate(text.splitlines(), start=1):
            if HARDCODED_MYSQL_RE.search(line):
                violations.append(
                    f"[BE-SYNC-AND-SECRET] {rel}:{lineno} - hardcoded MySQL DSN credential"
                )

    main_py = app_dir / "main.py"
    if main_py.is_file():
        rel = main_py.relative_to(root).as_posix()
        tree = ast.parse(main_py.read_text(encoding="utf-8"), filename=rel)
        for node in ast.walk(tree):
            if isinstance(node, ast.AsyncFunctionDef):
                called_names = {
                    sub.func.id
                    for sub in ast.walk(node)
                    if isinstance(sub, ast.Call) and isinstance(sub.func, ast.Name)
                }
                if called_names & {"check_db_connection", "session_scope"}:
                    violations.append(
                        f"[BE-SYNC-AND-SECRET] {rel}:{node.lineno} - async handler {node.name!r} calls sync DB helper"
                    )


def check_openapi_contract(root: Path, violations: list[str]) -> None:
    """CONTRACT-OPENAPI: verify OpenAPI 3.1.0 structure, unique operationId, and $refs."""
    spec_path = root / "docs" / "04-api" / "openapi.yaml"
    if not spec_path.is_file():
        return
    rel = spec_path.relative_to(root).as_posix()
    try:
        spec = yaml.safe_load(spec_path.read_text(encoding="utf-8"))
    except Exception as exc:
        violations.append(f"[CONTRACT-OPENAPI] {rel}:1 - invalid YAML: {exc}")
        return
    if not isinstance(spec, dict) or spec.get("openapi") != "3.1.0":
        violations.append(f"[CONTRACT-OPENAPI] {rel}:1 - openapi version must be '3.1.0'")
        return

    seen_ops: set[str] = set()
    for path_key, path_item in (spec.get("paths") or {}).items():
        if not isinstance(path_item, dict):
            continue
        for method, operation in path_item.items():
            if not isinstance(operation, dict) or "operationId" not in operation:
                violations.append(
                    f"[CONTRACT-OPENAPI] {rel}:1 - missing operationId on {method} {path_key}"
                )
                continue
            op_id = operation["operationId"]
            if op_id in seen_ops:
                violations.append(
                    f"[CONTRACT-OPENAPI] {rel}:1 - duplicate operationId {op_id!r}"
                )
            seen_ops.add(op_id)

    refs: list[str] = []

    def _collect_refs(obj: object) -> None:
        if isinstance(obj, dict):
            if "$ref" in obj and isinstance(obj["$ref"], str):
                refs.append(obj["$ref"])
            for val in obj.values():
                _collect_refs(val)
        elif isinstance(obj, list):
            for item in obj:
                _collect_refs(item)

    _collect_refs(spec)
    for ref in refs:
        if not ref.startswith("#/"):
            violations.append(f"[CONTRACT-OPENAPI] {rel}:1 - non-local $ref {ref!r}")
            continue
        cursor: object = spec
        try:
            for segment in ref[2:].split("/"):
                if not isinstance(cursor, dict) or segment not in cursor:
                    raise KeyError(segment)
                cursor = cursor[segment]
        except KeyError:
            violations.append(f"[CONTRACT-OPENAPI] {rel}:1 - unresolved $ref {ref!r}")


def run_all_gates(root: Path, policy_path: Path = POLICY_PATH) -> list[str]:
    """Execute all architecture, isolation, backend, and contract checks."""
    policy = load_policy(policy_path)
    violations: list[str] = []
    check_cross_layer(root, policy, violations)
    check_demo_isolation(root, policy, violations)
    check_fail_closed_capabilities(root, policy, violations)
    check_backend_sync_and_secrets(root, violations)
    check_openapi_contract(root, violations)
    return violations


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--root",
        type=Path,
        default=Path(__file__).resolve().parents[2],
        help="Repository root to inspect",
    )
    args = parser.parse_args(argv)
    root = args.root.resolve()
    violations = run_all_gates(root)
    if violations:
        for item in violations:
            print(item, file=sys.stderr)
        print(f"GATE FAILED: {len(violations)} violation(s)", file=sys.stderr)
        return 1
    print(f"GATE OK: 5/5 checks passed for {root}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

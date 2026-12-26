"""APP-15 offline preflight. Never enables a device or certifies submitted claims."""

import csv
import json
import re
import sys
from itertools import product
from pathlib import Path

MATRIX = Path(__file__).resolve().parents[2] / "2026-12-18/p1-app/device-matrix.csv"
CONTROL = "Polar Verity Sense"
PAIRS = set(product(("Xiaomi Smart Band 10", "HUAWEI Band 10", CONTROL), ("iOS", "Android")))
IDENTITY = "device platform region firmware phone os build".split()
CHECKS = "hrs_notify foreground locked background reconnect active_kcal revocation result".split()
HEADER = IDENTITY + CHECKS + ["evidence"]
STATS = "native_count bridge_count p50_ms p95_ms longest_ms reconnect_ms".split()
SUMMARY = set(IDENTITY + STATS + ["source", "clock", "mode", "kcal_source", "kcal_scope", "kcal_delivery"])
SENSITIVE = re.compile(
    r"(?:[0-9a-f]{2}[-:]){5}[0-9a-f]{2}|[0-9a-f]{12,}|\d{11}|"
    r"token|account|password|bearer|secret|bpm|heart.?rate", re.I
)


class InvalidSummary(ValueError):
    """A static diagnostic code only, never a raw input value."""


def require(condition, code):
    if not condition:
        raise InvalidSummary(code)


def unique_keys(pairs):
    obj = dict(pairs)
    require(len(obj) == len(pairs), "duplicate_key")
    return obj


def evidence(row, directory):
    # A single anonymous summary next to a copy of the matrix. Never follow a URL or link.
    name = row["evidence"]
    require(re.fullmatch(r"evidence-[0-9]{1,4}\.json", name), "invalid_reference")
    path = directory / name
    require(not path.is_symlink() and path.is_file() and path.stat().st_size <= 8192, "invalid_file")
    data = json.loads(path.read_text(encoding="utf-8-sig"), object_pairs_hook=unique_keys)
    require(isinstance(data, dict) and set(data) == SUMMARY, "unexpected_fields")
    require(all(row[k] == data[k] for k in IDENTITY), "identity_mismatch")
    require(data["source"] == "PHYSICAL_GATT_180D_2A37", "unverified_source")
    require(data["clock"] == "RECEIVER_MONOTONIC_MS", "clock_basis")
    require(data["mode"] in ("BROADCAST", "HEART_RATE"), "invalid_mode")
    require(all(type(data[k]) is int and data[k] >= 0 for k in STATS
                if k.endswith("_count") or data[k] is not None), "bad_stat")
    require(data["bridge_count"] <= data["native_count"], "duplicate_ack")
    intervals = [data[k] for k in ("p50_ms", "p95_ms", "longest_ms")]
    if any(item is not None for item in intervals):
        require(data["native_count"] >= 2 and None not in intervals and intervals == sorted(intervals),
                "interval_order")
    require(row["reconnect"] != "PASS" or data["reconnect_ms"] is not None, "missing_recovery")
    require(data["kcal_source"] in ("DEVICE", "VENDOR", "NONE", "HRS_FIELD"), "invalid_source")
    require(data["kcal_scope"] in ("SESSION_ACTIVE_KCAL", "DAILY", "UNKNOWN"), "invalid_scope")
    require(data["kcal_delivery"] in ("IN_SESSION", "AFTER_END", "NONE"), "invalid_delivery")
    return data


def review_row(row, directory):
    control = row["device"] == CONTROL
    require(not row["region"] or re.fullmatch(r"[A-Z]{2}|GLOBAL", row["region"]), "invalid_region")
    for key in IDENTITY[3:]:
        value = row[key]
        require(re.fullmatch(r"[A-Za-z0-9_.+ -]{0,48}", value) and not SENSITIVE.search(value),
                "unsafe_metadata")
    for key in CHECKS:
        allowed = {"NOT_RUN", "PASS", "FAIL"}
        if key == "active_kcal":
            allowed = {"N/A"} if control else {"NOT_RUN", "REALTIME", "DELAYED", "UNAVAILABLE"}
        require(row[key] in allowed, "invalid_status")

    missing = [k for k in IDENTITY + ["evidence"] if not row[k].strip()]
    pending = [k for k in CHECKS if row[k] == "NOT_RUN"]
    result = {k: row[k] for k in ("device", "platform", "region")}
    result.update(hr="UNVERIFIED", kcal="N/A" if control else "UNVERIFIED",
                  missing=missing, pending=pending)
    if row["result"] == "NOT_RUN" and not row["evidence"]:
        require(all(row[k] in ("NOT_RUN", "N/A") for k in CHECKS), "missing_evidence")
        return result

    require(not missing, "incomplete_metadata")
    data = evidence(row, directory)
    failed = any(row[k] == "FAIL" for k in CHECKS)
    if failed or data["native_count"] != data["bridge_count"]:
        result["hr"] = "RETEST"
    elif not pending and data["p95_ms"] is not None:
        result["hr"] = "MANUAL_REVIEW"

    claim = row["active_kcal"]
    if control or claim in ("NOT_RUN", "UNAVAILABLE"):
        require(data["kcal_delivery"] == "NONE", "unexpected_energy")
        if claim == "UNAVAILABLE":
            result["kcal"] = "UNAVAILABLE"
    else:
        require(data["kcal_source"] in ("DEVICE", "VENDOR")
                and data["kcal_scope"] == "SESSION_ACTIVE_KCAL", "unsupported_energy")
        expected = "IN_SESSION" if claim == "REALTIME" else "AFTER_END"
        require(data["kcal_delivery"] == expected, "delivery_mismatch")
        if not pending and not failed:
            result["kcal"] = "DELAYED_REVIEW" if claim == "DELAYED" else "MANUAL_REVIEW"
    return result


def review(path=MATRIX):
    results = []
    remaining = PAIRS.copy()
    with path.open(encoding="utf-8-sig", newline="") as stream:
        reader = csv.DictReader(stream, strict=True)
        require(reader.fieldnames == HEADER, "invalid_header")
        for row in reader:
            require(None not in row and None not in row.values(), "invalid_row")
            pair = row["device"], row["platform"]
            require(pair in remaining, "duplicate_or_unknown_pair")
            remaining.remove(pair)
            results.append(review_row(row, path.parent))
    require(not remaining, "missing_pair")
    return {"status": "BLOCKED", "enabled": False, "combinations": results}


def main(args):
    try:
        require(len(args) <= 1, "usage")
        report = review(Path(args[0]) if args else MATRIX)
    except InvalidSummary as exc:
        print(json.dumps({"status": "INVALID_INPUT", "enabled": False, "reason": str(exc)}))
        return 1
    except (OSError, ValueError, csv.Error, RecursionError):
        # Never print exception text, keys, paths or rejected input.
        print('{"status":"INVALID_INPUT","enabled":false}')
        return 1
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

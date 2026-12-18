"""Offline planning checks and synthetic HRS examples. No device or network I/O."""
import csv
import re
import unittest
from graphlib import TopologicalSorter
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]


def rows(path):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        reader = csv.DictReader(stream)
        return reader.fieldnames, list(reader)


def synthetic_hr(frame):
    """Exercise HRS field boundaries only. Never derive active calories."""
    if not frame or frame[0] & 0xE0:
        raise ValueError("Missing flags or reserved bits")
    flags = frame[0]
    end = 2 + (flags & 1)
    offset = end + (2 if flags & 8 else 0)
    tail = len(frame) - offset
    if (tail < 0 or tail % 2 or bool(flags & 16) != bool(tail)):
        raise ValueError("Invalid fields")
    if flags & 4 and not flags & 2:
        return None
    return int.from_bytes(frame[1:end], "little")


class SyntheticFrames(unittest.TestCase):
    def test_width_and_optional_fields(self):
        for raw, expected in [
            ("00 48", 72), ("01 05 01", 261), ("06 50", 80),
            ("04 44", None), ("08 4b 34 12", 75),
            ("10 4b 00 04 01 04", 75), ("19 4b 00 ff ff 00 04", 75),
        ]:
            with self.subTest(raw=raw):
                self.assertEqual(synthetic_hr(bytes.fromhex(raw)), expected)

    def test_malformed(self):
        for raw in ("", "00", "01 44", "08 48 00", "10 48",
                    "10 48 ff", "00 48 00 00", "80 48"):
            with self.subTest(raw=raw), self.assertRaises(ValueError):
                synthetic_hr(bytes.fromhex(raw))


class Review(unittest.TestCase):
    def test_dependencies_and_cases(self):
        header, tasks = rows(HERE / "ISSUE_CATALOG.csv")
        original, existing = rows(ROOT / "planning/ISSUE_CATALOG.csv")
        self.assertEqual(header, original)
        ids = {t["issue_id"] for t in tasks}
        self.assertEqual(len(tasks), len(ids))
        # A promoted card keeps its identity. Its execution status lives in the main catalog.
        active_ids = [row["issue_id"] for row in existing]
        self.assertEqual(len(active_ids), len(set(active_ids)), "Duplicate live issue ID")
        snapshot = {task["issue_id"]: task for task in tasks}
        first_wave = {key for key, task in snapshot.items() if task["wave"] == "1"}
        self.assertTrue(first_wave.issubset(active_ids), first_wave.difference(active_ids))
        for row in existing:
            if row["issue_id"] in snapshot:
                original_card = snapshot[row["issue_id"]]
                for column in ("title", "owner_role", "wave", "priority", "dependencies", "source"):
                    self.assertEqual(row[column], original_card[column], (row["issue_id"], column))
                self.assertEqual(row["notes"], f"progress/2026-12-18/p1-app/{original_card['notes']}")
        gates = {"G0", "GD", "GW", "GC", "GH", "GI"}
        graph = {}
        cards = (HERE / "issues.md").read_text(encoding="utf-8")
        for task in tasks:
            key = task["issue_id"]
            self.assertEqual(task["status"], "BLOCKED")
            self.assertEqual(task["priority"], "P1")
            self.assertIn(task["owner_role"], {"frontend", "backend", "qa"})
            deps = set(task["dependencies"].split())
            self.assertFalse(deps - ids - gates)
            graph[key] = deps
            anchor = task["notes"].split("#")[1]
            self.assertIn(f'<a id="{anchor}">', cards)
            self.assertIn(f'### {key} {task["title"]}\n', cards)
            self.assertIn(f'{task["owner_role"]} · 第 {task["wave"]} 批 · '
                          f'依赖 {task["dependencies"]} · 依据 {task["source"]}', cards)
        inherited = {g: {g} for g in gates}
        for key in TopologicalSorter(graph).static_order():
            if key in ids:
                inherited[key] = set().union(*(inherited[d] for d in graph[key]))
                self.assertTrue({"G0", "GD", "GW"} <= inherited[key])
        prd = next((ROOT / "docs/01-prd").glob("01-PRD-*v1.0.md"))
        expected = set(re.findall(r"^\|\s*([A-E]\d\d)\s*\|",
                                  prd.read_text(encoding="utf-8"), re.M))
        actual = {s for t in tasks for s in t["source"].split()
                  if s != "D00" and re.fullmatch(r"[A-E]\d\d", s)}
        self.assertTrue(expected)
        self.assertEqual(expected, actual)
        print(f"{len(ids)} tasks, DAG OK, {len(actual)}/{len(expected)} PRD IDs mapped")

    def test_device_plan(self):
        header, matrix = rows(HERE / "device-matrix.csv")
        devices = ["Xiaomi Smart Band 10", "HUAWEI Band 10", "Polar Verity Sense"]
        self.assertEqual(len(matrix), 6)
        self.assertEqual({(r["device"], r["platform"]) for r in matrix},
                         {(d, p) for d in devices for p in ["iOS", "Android"]})
        for item in matrix:
            self.assertEqual(len(item), len(header))
            self.assertEqual(item["result"], "NOT_RUN")

    def test_local_links(self):
        for doc in HERE.glob("*.md"):
            for href in re.findall(r"\]\(([^)]+)\)", doc.read_text(encoding="utf-8")):
                if not href.startswith("https://"):
                    self.assertTrue((HERE / href.split("#")[0]).exists(), href)


if __name__ == "__main__":
    unittest.main(verbosity=2)

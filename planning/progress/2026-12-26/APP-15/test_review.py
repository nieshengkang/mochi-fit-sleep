"""Synthetic input only. All sample summaries live in a temporary directory."""

import csv
import io
import json
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path

import review


class ReviewTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.path = Path(directory.name) / "copy.csv"
        self.evidence = self.path.with_name("evidence-1.json")
        with review.MATRIX.open(encoding="utf-8-sig", newline="") as stream:
            self.rows = list(csv.DictReader(stream))
        self.row = self.rows[0]
        self.row.update(dict.fromkeys(review.CHECKS, "PASS"))
        self.row.update(region="CN", firmware="test.1", phone="Sample", os="sample", build="test",
                        active_kcal="REALTIME", evidence=self.evidence.name)
        self.summary = {k: self.row[k] for k in review.IDENTITY}
        self.summary.update(
            source="PHYSICAL_GATT_180D_2A37", clock="RECEIVER_MONOTONIC_MS", mode="BROADCAST",
            native_count=10, bridge_count=10, p50_ms=30, p95_ms=60, longest_ms=90,
            reconnect_ms=20, kcal_source="DEVICE", kcal_scope="SESSION_ACTIVE_KCAL",
            kcal_delivery="IN_SESSION",
        )

    def write(self, **changes):
        with self.path.open("w", newline="", encoding="utf-8") as stream:
            writer = csv.DictWriter(stream, fieldnames=review.HEADER)
            writer.writeheader()
            writer.writerows(self.rows)
        self.evidence.write_text(json.dumps(self.summary | changes), encoding="utf-8")

    def test_historical_matrix_has_no_device_claims(self):
        report = review.review()
        self.assertEqual(report["status"], "BLOCKED")
        self.assertFalse(report["enabled"])
        rows = report["combinations"]
        self.assertEqual(len(rows), 6)
        self.assertEqual([r["hr"] for r in rows], ["UNVERIFIED"] * 6)
        self.assertEqual(sum(r["kcal"] == "N/A" for r in rows), 2)
        self.assertTrue(all("evidence" in r["missing"] for r in rows))

    def test_missing_and_duplicate_combinations(self):
        for index in (None, 1):
            with self.subTest(index=index):
                if index is None:
                    self.rows.pop()
                else:
                    self.rows.append(self.rows[index])
                self.write()
                with self.assertRaises(review.InvalidSummary):
                    review.review(self.path)

    def test_complete_claim_can_only_request_human_review(self):
        self.write()
        report = review.review(self.path)
        self.assertFalse(report["enabled"])
        row = report["combinations"][0]
        self.assertEqual((row["hr"], row["kcal"], row["region"]), ("MANUAL_REVIEW", "MANUAL_REVIEW", "CN"))

    def test_energy_claim_requires_provenance_scope_and_delivery(self):
        for changes in ({"kcal_source": "NONE"}, {"kcal_source": "HRS_FIELD"},
                        {"kcal_scope": "DAILY"}, {"kcal_delivery": "AFTER_END"},
                        {"source": "SYNTHETIC_ONLY"}):
            with self.subTest(changes=changes), self.assertRaises(review.InvalidSummary):
                self.write(**changes)
                review.review(self.path)
        self.row["active_kcal"] = "DELAYED"
        self.write(kcal_delivery="AFTER_END")
        self.assertEqual(review.review(self.path)["combinations"][0]["kcal"], "DELAYED_REVIEW")

    def test_control_cannot_claim_energy(self):
        self.rows[-1]["active_kcal"] = "REALTIME"
        self.write()
        with self.assertRaises(review.InvalidSummary):
            review.review(self.path)

    def test_scope_time_and_ack_integrity(self):
        for changes in ({"region": "US"}, {"clock": "WALL"}, {"p95_ms": 91},
                        {"reconnect_ms": None}, {"longest_ms": None}, {"native_count": True},
                        {"bridge_count": 11}, {"p50_ms": -1}):
            with self.subTest(changes=changes), self.assertRaises(review.InvalidSummary):
                self.write(**changes)
                review.review(self.path)
        self.write(bridge_count=9)
        self.assertEqual(review.review(self.path)["combinations"][0]["hr"], "RETEST")

    def test_failed_trial_can_omit_unobserved_times(self):
        self.row.update(hrs_notify="FAIL", reconnect="FAIL", result="FAIL", active_kcal="UNAVAILABLE")
        self.write(native_count=0, bridge_count=0, p50_ms=None, p95_ms=None, longest_ms=None,
                   reconnect_ms=None, kcal_source="NONE", kcal_scope="UNKNOWN", kcal_delivery="NONE")
        row = review.review(self.path)["combinations"][0]
        self.assertEqual((row["hr"], row["kcal"]), ("RETEST", "UNAVAILABLE"))

    def test_no_sensitive_data_or_paths_in_output(self):
        for changes in ({"account": "sensitive"}, {"readings": [1, 2, 3]},
                        {"phone": "01:23:45:67:89:AB"}, {"evidence": "../sensitive.json"}):
            with self.subTest(changes=changes):
                self.row.update({k: v for k, v in changes.items() if k in review.HEADER})
                self.write(**{k: v for k, v in changes.items() if k not in review.HEADER})
                out = io.StringIO()
                with redirect_stdout(out):
                    self.assertEqual(review.main([self.path]), 1)
                self.assertEqual(json.loads(out.getvalue())["status"], "INVALID_INPUT")
                for value in (*changes.values(), self.path):
                    self.assertNotIn(str(value), out.getvalue())
                self.row.update(phone="Sample", evidence=self.evidence.name)

    def test_malformed_or_missing_summary_is_rejected(self):
        self.write()
        self.evidence.unlink()
        with self.assertRaises(review.InvalidSummary):
            review.review(self.path)
        self.evidence.write_text('{"clock": 1, "clock": 2}', encoding="utf-8")
        with self.assertRaisesRegex(review.InvalidSummary, "duplicate_key"):
            review.review(self.path)


if __name__ == "__main__":
    unittest.main()

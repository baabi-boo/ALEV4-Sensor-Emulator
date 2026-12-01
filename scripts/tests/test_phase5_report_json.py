"""Numerical evidence JSON is distinct from the portable artifact wire schema.

The long metric spelling reproduces the Octave 9.4 integration failure seen
in the first Phase 5 candidate. The surrounding Phase 5 report is explicitly
synthetic test data assembled by the existing report fixture; these controls
do not execute native suites or establish clean-source acceptance.
"""
import json
from pathlib import Path
import tempfile
import unittest

from test_phase5_numerical_report import HISTORICAL, synthetic_report, verifier


LONG_METRIC = "repaired_hashes_still_require_original_and_projection_validation"


class Phase5NumericalReportJsonTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.validation = self.root / "validation"
        self.validation.mkdir()
        self.path = self.validation / "phase5-validation.json"

    def write(self, value):
        self.path.write_text(json.dumps(value), encoding="utf-8")
        return self.path

    def read(self, value):
        return verifier.read_numerical_report_json(self.write(value))

    def long_metric_report(self):
        report = synthetic_report()
        report["artifact_io"]["metrics"] = {"groups": [
            {"case_count": 1} for _ in range(10)
        ] + [{"case_count": 1, LONG_METRIC: True}]}
        return report

    def test_observed_64_character_metric_survives_complete_report_validation(self):
        self.assertEqual(len(LONG_METRIC), 64)
        report = self.long_metric_report()
        loaded = self.read(report)
        self.assertEqual(loaded, report)
        self.assertTrue(loaded["artifact_io"]["metrics"]["groups"][10][LONG_METRIC])
        result = verifier.check_numerical_report(loaded, HISTORICAL["provenance"]["repository_head"])
        self.assertEqual(result[2:], (149, 111, 135, 62))

    def test_verify_outputs_uses_report_reader_before_requiring_failure_evidence(self):
        self.write(self.long_metric_report())
        with self.assertRaisesRegex(verifier.ArtifactError, "phase1-runner-failures.json"):
            verifier.verify_outputs(self.root, HISTORICAL["provenance"]["repository_head"])

    def test_long_metadata_never_bypasses_required_gate_or_source_identity(self):
        for mutate in (
            lambda r: r.__setitem__("phase5_passed", False),
            lambda r: r["artifact_io"]["tests"][0].__setitem__("passed", False),
            lambda r: r["phase4"]["phase3"]["geometry"]["tests"].pop(),
            lambda r: r["provenance"].__setitem__("repository_head", "0" * 40),
        ):
            report = self.long_metric_report()
            mutate(report)
            loaded = self.read(report)
            with self.subTest(report=report["phase5_passed"]), self.assertRaises(verifier.ArtifactError):
                verifier.check_numerical_report(loaded, HISTORICAL["provenance"]["repository_head"])

    def test_artifact_and_source_json_keep_exact_63_character_key_boundary(self):
        short = "m" * 63
        self.assertEqual(verifier.read_json(self.write({short: True})), {short: True})
        self.assertEqual(verifier._source_json(self.path), {short: True})
        for name in (LONG_METRIC, "m" * 256):
            self.write({name: True})
            with self.subTest(reader="artifact", length=len(name)), \
                    self.assertRaisesRegex(verifier.ArtifactError, "portable field spelling"):
                verifier.read_json(self.path)
            with self.subTest(reader="source", length=len(name)), \
                    self.assertRaisesRegex(verifier.ArtifactError, "portable field spelling"):
                verifier._source_json(self.path)

    def test_exact_report_identifier_length_and_spelling_boundaries(self):
        for length in (1, 63, 64, 256):
            key = "m" * length
            with self.subTest(length=length):
                self.assertEqual(self.read({key: True}), {key: True})
        for key in ("m" * 257, "", "_metric", "0metric", "m-x", "m.x", "m x",
                    "m\x00x", "m\u00e9tric", "for", "while", "__FILE__"):
            with self.subTest(key=key), self.assertRaisesRegex(verifier.ArtifactError, "identifier spelling"):
                self.read({"metrics": {key: True}})

    def test_duplicate_keys_reject_at_every_report_level(self):
        for content in (
            b'{"status":"passed","status":"passed"}',
            b'{"metrics":{"count":1,"count":1}}',
            ('{"metrics":{"groups":[{"' + LONG_METRIC + '":true,"' +
             LONG_METRIC + '":true}]}}').encode("utf-8"),
        ):
            self.path.write_bytes(content)
            with self.subTest(content=content[:80]), self.assertRaises(verifier.ArtifactError):
                verifier.read_numerical_report_json(self.path)

    def test_nonfinite_overflow_and_nonzero_underflow_numbers_reject(self):
        for token in ("NaN", "Infinity", "-Infinity", "1e309", "-1e309", "1e-999", "-1e-999"):
            self.path.write_text('{"metrics":{"value":' + token + '}}', encoding="utf-8")
            with self.subTest(token=token), self.assertRaises(verifier.ArtifactError):
                verifier.read_numerical_report_json(self.path)
        for token in ("0e-999", "-0e-999", "5e-324"):
            self.path.write_text('{"value":' + token + '}', encoding="utf-8")
            self.assertEqual(verifier.read_numerical_report_json(self.path)["value"], float(token))

    def test_file_and_per_object_field_bounds_remain_enforced(self):
        value = {"m" + str(index): index for index in range(256)}
        self.assertEqual(self.read(value), value)
        value["extra"] = 1
        with self.assertRaisesRegex(verifier.ArtifactError, "field bound"):
            self.read(value)
        content = b'{"value":0}'
        self.path.write_bytes(content + b" " * (verifier.MAX_JSON - len(content)))
        self.assertEqual(verifier.read_numerical_report_json(self.path), {"value": 0})
        with self.path.open("ab") as handle:
            handle.write(b" ")
        with self.assertRaises(verifier.ArtifactError):
            verifier.read_numerical_report_json(self.path)

    def test_nested_arrays_and_objects_retain_64_container_bound(self):
        value = {"value": 1}
        for _ in range(63):
            value = {"nested": value}
        self.assertEqual(self.read(value), value)
        with self.assertRaisesRegex(verifier.ArtifactError, "64 containers"):
            self.read({"extra": value})
        value = 1
        for _ in range(63):
            value = [value]
        self.assertEqual(self.read({"nested": value}), {"nested": value})
        with self.assertRaisesRegex(verifier.ArtifactError, "64 containers"):
            self.read({"nested": [value]})

    def test_malformed_encoding_json_and_nonobject_roots_reject(self):
        for content in (b'{"value":\xff}', b'\xef\xbb\xbf{}', b'{"value":',
                        b"[]", b"null", b"true", b"1", b'"text"'):
            self.path.write_bytes(content)
            with self.subTest(content=content), self.assertRaises(verifier.ArtifactError):
                verifier.read_numerical_report_json(self.path)


if __name__ == "__main__":
    unittest.main()

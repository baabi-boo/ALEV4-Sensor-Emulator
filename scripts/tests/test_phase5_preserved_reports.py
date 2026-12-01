"""Python controls for Phase 5's strict preserved numerical inventories.

The positive report uses the unchanged versioned Phase 4 historical report
and explicit fake Phase 5 suites. It is test data, not new numerical execution.
Expected prior identities/counts and all historical names are independent of
the production contract constants. No native runtime or source file is read.
"""
from copy import deepcopy
import unittest

from test_phase5_numerical_report import (
    NONTRUE, PHASE1_SUITES, PRESERVED_PATHS, PRESERVED_SUITES,
    at, synthetic_report, verifier,
)


class Phase5PreservedReportTests(unittest.TestCase):
    def reject(self, phase, name, mutate, message=""):
        report = synthetic_report()
        mutate(at(report, PRESERVED_PATHS[phase])[name])
        with self.assertRaisesRegex(verifier.ArtifactError, message):
            verifier.check_numerical_report(report)

    def test_complete_historical_inventories_and_original_phase1_schema(self):
        report = synthetic_report()
        original = deepcopy(report)
        self.assertEqual(verifier.check_numerical_report(report)[2:], (149, 111, 135, 62))
        contract = verifier.report_contract
        totals = contract.check_preserved_reports(at(report, PRESERVED_PATHS[3]),
            require=verifier.require, integer=verifier.integer)
        self.assertEqual(totals, (135, 62, 92))
        for phase, definitions in ((3, contract.PHASE3_SUITES), (2, contract.PHASE2_SUITES)):
            self.assertEqual(tuple(definitions), tuple(PRESERVED_SUITES[phase]))
            for name, (identity, count, names) in definitions.items():
                historical = at(report, PRESERVED_PATHS[phase])[name]
                with self.subTest(phase=phase, name=name):
                    self.assertEqual((identity, count), PRESERVED_SUITES[phase][name])
                    self.assertEqual(names, tuple(group["name"] for group in historical["tests"]))
        self.assertEqual(tuple(contract.PHASE1_SUITES), tuple(PHASE1_SUITES))
        phase1 = at(report, PRESERVED_PATHS[1])
        for name, definition in contract.PHASE1_SUITES.items():
            with self.subTest(phase=1, name=name):
                self.assertEqual(definition[:4], PHASE1_SUITES[name])
                if definition[3] is not None:
                    self.assertEqual(definition[4], tuple(phase1[name][definition[3]]))
        self.assertEqual(sum(len(definition[4]) for definition in contract.PHASE1_SUITES.values()), 78)
        self.assertNotIn("suite", phase1["raw_io"])
        self.assertNotIn("suite", phase1["iset"])
        self.assertNotIn("tests", phase1["iset"])
        self.assertNotIn("names", phase1["iset"])
        self.assertEqual(report, original)

    def test_every_preserved_suite_identity_and_required_field(self):
        for phase, suites in PRESERVED_SUITES.items():
            for name in suites:
                for field in ("suite", "status", "passed", "test_count", "tests"):
                    with self.subTest(phase=phase, name=name, missing=field):
                        self.reject(phase, name, lambda gate: gate.pop(field))
                for identity in (None, "invented", name, 1, True, [], {}):
                    with self.subTest(phase=phase, name=name, identity=identity):
                        self.reject(phase, name, lambda gate: gate.__setitem__("suite", identity),
                                    "misidentified")
                report = synthetic_report()
                at(report, PRESERVED_PATHS[phase]).pop(name)
                with self.subTest(phase=phase, missing=name), self.assertRaises(verifier.ArtifactError):
                    verifier.check_numerical_report(report)

    def test_every_preserved_group_required_even_when_count_repaired(self):
        for phase, suites in PRESERVED_SUITES.items():
            for name, (_, count) in suites.items():
                for index in range(count):
                    def omit(gate):
                        gate["tests"].pop(index)
                        gate["test_count"] -= 1
                    with self.subTest(phase=phase, name=name, omitted=index):
                        self.reject(phase, name, omit, "complete frozen preserved")
                for single_dictionary in (False, True):
                    def truncate(gate):
                        gate["test_count"] = 1
                        gate["tests"] = gate["tests"][0] if single_dictionary else gate["tests"][:1]
                    with self.subTest(phase=phase, name=name, scalar_group=single_dictionary):
                        self.reject(phase, name, truncate, "complete frozen preserved")

    def test_all_preserved_names_order_and_duplicates_reject(self):
        for phase, suites in PRESERVED_SUITES.items():
            for name, (_, count) in suites.items():
                for index in range(count):
                    with self.subTest(phase=phase, name=name, renamed=index):
                        self.reject(phase, name,
                            lambda gate: gate["tests"][index].__setitem__("name", "invented"),
                            "names/order")
                for index in range(1, count):
                    def swap(gate):
                        gate["tests"][index - 1], gate["tests"][index] = \
                            gate["tests"][index], gate["tests"][index - 1]
                    with self.subTest(phase=phase, name=name, swapped=index):
                        self.reject(phase, name, swap, "names/order")
                with self.subTest(phase=phase, name=name, duplicate=True):
                    self.reject(phase, name, lambda gate: gate["tests"][1].update(gate["tests"][0]))

    def test_extra_preserved_groups_with_repaired_counts_reject(self):
        for phase, suites in PRESERVED_SUITES.items():
            for name in suites:
                def extra(gate):
                    gate["tests"].append({"name": "extra", "status": "passed", "passed": True})
                    gate["test_count"] += 1
                with self.subTest(phase=phase, name=name):
                    self.reject(phase, name, extra, "complete frozen preserved")

    def test_equal_count_suites_cannot_be_swapped_and_relabelled(self):
        pairs = {3: (("geometry", "integration"), ("demo_contract", "iset_spatial")),
                 2: (("config_edges", "spectral_properties"), ("noise", "numerical_edges"),
                     ("spectral_properties", "demo_contract"))}
        for phase, phase_pairs in pairs.items():
            for left, right in phase_pairs:
                report = synthetic_report()
                previous = at(report, PRESERVED_PATHS[phase])
                metrics = {name: previous[name].get("metrics") for name in (left, right)}
                previous[left], previous[right] = previous[right], previous[left]
                previous[left]["suite"] = PRESERVED_SUITES[phase][left][0]
                previous[right]["suite"] = PRESERVED_SUITES[phase][right][0]
                # Repair auxiliary evidence too: the original ISET check must
                # still pass so this control reaches the frozen group names.
                for name in (left, right):
                    if metrics[name] is None:
                        previous[name].pop("metrics", None)
                    else:
                        previous[name]["metrics"] = metrics[name]
                with self.subTest(phase=phase, left=left, right=right), \
                        self.assertRaisesRegex(verifier.ArtifactError, "names/order"):
                    verifier.check_numerical_report(report)

    def test_preserved_group_and_suite_pass_fields_are_strict(self):
        for phase, suites in PRESERVED_SUITES.items():
            for name, (_, count) in suites.items():
                for index in range(count):
                    for field, value in (("status", "skipped"), ("passed", False)):
                        with self.subTest(phase=phase, name=name, index=index, field=field):
                            self.reject(phase, name,
                                lambda gate: gate["tests"][index].__setitem__(field, value))
                for value in NONTRUE:
                    with self.subTest(phase=phase, name=name, flag=value):
                        self.reject(phase, name, lambda gate: gate.__setitem__("passed", value))
                        self.reject(phase, name, lambda gate: gate["tests"][0].__setitem__("passed", value))
                for value in (None, "skipped", "core_only", "not_run", "failed", True):
                    with self.subTest(phase=phase, name=name, status=value):
                        self.reject(phase, name, lambda gate: gate.__setitem__("status", value))

    def test_preserved_count_and_group_wire_types_reject(self):
        for phase, suites in PRESERVED_SUITES.items():
            for name in suites:
                for value in (True, False, -1, 0, 1, 1.5, "12", None, [], {}, float("inf"), float("nan")):
                    with self.subTest(phase=phase, name=name, count=value):
                        self.reject(phase, name, lambda gate: gate.__setitem__("test_count", value))
                for value in (None, {}, "tests", 1, True):
                    with self.subTest(phase=phase, name=name, tests=value):
                        self.reject(phase, name, lambda gate: gate.__setitem__("tests", value))
                for value in (None, [], "passed", 1, True):
                    with self.subTest(phase=phase, name=name, group=value):
                        self.reject(phase, name, lambda gate: gate["tests"].__setitem__(0, value))

    def test_phase1_each_exact_count_and_required_historical_fields(self):
        for name, (identity, count, pass_field, name_field) in PHASE1_SUITES.items():
            for value in (count - 1, count + 1, 1, 0, True, False, None, "14", 1.5):
                with self.subTest(name=name, count=value):
                    self.reject(1, name, lambda gate: gate.__setitem__("test_count", value))
            for field in ("test_count", pass_field) + (("suite",) if identity else ()) \
                    + ((name_field,) if name_field else ()):
                with self.subTest(name=name, missing=field):
                    self.reject(1, name, lambda gate: gate.pop(field))
            if identity:
                for value in ("invented", "phase1_" + identity, None, True, [], {}):
                    with self.subTest(name=name, identity=value):
                        self.reject(1, name, lambda gate: gate.__setitem__("suite", value), "identity")
            values = NONTRUE if pass_field == "passed" else (None, True, "skipped", "not_run", "failed", "Passed")
            for value in values:
                with self.subTest(name=name, field=pass_field, value=value):
                    self.reject(1, name, lambda gate: gate.__setitem__(pass_field, value))
            # A substitute pass field cannot replace the schema's required one.
            def replace_pass_field(gate):
                gate.pop(pass_field)
                gate["status" if pass_field == "passed" else "passed"] = \
                    "passed" if pass_field == "passed" else True
            with self.subTest(name=name, alternate_pass_field=True):
                self.reject(1, name, replace_pass_field, "historical pass field")

    def test_phase1_every_available_name_remains_required_with_repaired_count(self):
        for name, (_, count, _, name_field) in PHASE1_SUITES.items():
            if name_field is None:
                continue
            for index in range(count):
                def omit(gate):
                    gate[name_field].pop(index)
                    gate["test_count"] -= 1
                with self.subTest(name=name, omitted=index):
                    self.reject(1, name, omit, "frozen preserved test count")
            with self.subTest(name=name, truncated=True):
                self.reject(1, name, lambda gate: gate[name_field].pop(), "historical name inventory")
            def extra(gate):
                gate[name_field].append("invented")
                gate["test_count"] += 1
            with self.subTest(name=name, extra=True):
                self.reject(1, name, extra, "frozen preserved test count")

    def test_phase1_available_names_order_and_string_schema_are_frozen(self):
        for name, (_, count, _, name_field) in PHASE1_SUITES.items():
            if name_field is None:
                continue
            for index in range(count):
                with self.subTest(name=name, renamed=index):
                    self.reject(1, name, lambda gate: gate[name_field].__setitem__(index, "invented"),
                                "names/order")
            for index in range(1, count):
                def swap(gate):
                    gate[name_field][index - 1], gate[name_field][index] = \
                        gate[name_field][index], gate[name_field][index - 1]
                with self.subTest(name=name, swapped=index):
                    self.reject(1, name, swap, "names/order")
            with self.subTest(name=name, duplicate=True):
                self.reject(1, name, lambda gate: gate[name_field].__setitem__(1, gate[name_field][0]),
                            "names/order")
            for value in (None, {}, "names", True):
                with self.subTest(name=name, names=value):
                    self.reject(1, name, lambda gate: gate.__setitem__(name_field, value), "historical name inventory")
            def invented_records(gate):
                gate[name_field] = [{"name": item, "status": "passed", "passed": True}
                                    for item in gate[name_field]]
            with self.subTest(name=name, group_records=True):
                self.reject(1, name, invented_records, "names/order")

    def test_phase1_total_cannot_hide_wrong_per_suite_counts(self):
        report = synthetic_report()
        phase1 = at(report, PRESERVED_PATHS[1])
        phase1["core"]["test_count"] -= 1
        phase1["iset"]["test_count"] += 1
        self.assertEqual(sum(phase1[name]["test_count"] for name in PHASE1_SUITES), 92)
        with self.assertRaisesRegex(verifier.ArtifactError, "Phase 1 core: frozen preserved test count"):
            verifier.check_numerical_report(report)

    def test_phase1_iset_remains_an_aggregate_with_original_comparison_checks(self):
        report = synthetic_report()
        gate = at(report, PRESERVED_PATHS[1])["iset"]
        self.assertEqual(gate["test_count"], 14)
        self.assertEqual(gate["status"], "passed")
        self.assertNotIn("tests", gate)
        self.assertNotIn("names", gate)
        self.assertEqual(verifier.check_numerical_report(report)[2:], (149, 111, 135, 62))
        for exposure in ("first_exposure", "second_exposure"):
            for field, value in (("status", "skipped"), ("max_relative_error", 1), ("relative_tolerance", 1)):
                with self.subTest(exposure=exposure, field=field):
                    self.reject(1, "iset", lambda suite: suite[exposure].__setitem__(field, value))

    def test_integral_json_counts_remain_valid_for_all_preserved_suites(self):
        report = synthetic_report()
        for phase, suites in PRESERVED_SUITES.items():
            for name in suites:
                gate = at(report, PRESERVED_PATHS[phase])[name]
                gate["test_count"] = float(gate["test_count"])
        for name in PHASE1_SUITES:
            gate = at(report, PRESERVED_PATHS[1])[name]
            gate["test_count"] = float(gate["test_count"])
        self.assertEqual(verifier.check_numerical_report(report)[2:], (149, 111, 135, 62))


if __name__ == "__main__":
    unittest.main()

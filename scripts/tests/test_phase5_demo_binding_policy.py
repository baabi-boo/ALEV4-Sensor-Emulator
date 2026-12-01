"""Frozen-demo binding controls at the explicitly artificial decoded boundary.

The demo harness substitutes verify_bundle, exactly as test_phase5_demo_contract
does. Its decoded arrays and source bytes are artificial, so accepting a
modified demo in this harness never establishes a native producer bypass.
Real demo files, source descriptors, hashes, inventories, previews and repeat
identity are exercised. A separate unmocked general-bundle control protects
the supported structured-single source-binding route outside the frozen demo.
"""
from copy import deepcopy
import json
from pathlib import Path
import shutil
import unittest

import test_phase5_demo_contract as demo_contract
import test_phase5_source_binding as source_contract


verifier = demo_contract.verifier


class Phase5DemoBindingPolicyTests(unittest.TestCase):
    def setUp(self):
        # Compose the existing harness without inheriting/rerunning its tests.
        self.fixture = demo_contract.Phase5DemoContractTests(methodName="runTest")
        self.addCleanup(self.fixture.doCleanups)
        self.fixture.setUp()
        self.source_names = {"structured_crop_dual"}
        verifier.verify_bundle.side_effect = self.decoded_boundary

    def decoded_boundary(self, directory, expected_commit=None):
        directory = Path(directory)
        bundle = dict(self.fixture.bundles[directory.name])
        sources = [directory / "source/data.bin", directory / "source/structured.json"] \
            if directory.name in self.source_names else []
        bundle.update(files=[directory / "color.json", directory / "data.bin", *sources],
                      source_files=sources)
        return bundle

    def add_artificial_structured_single_binding(self):
        """Supply a consistent alternate decoded bundle, with honest boundaries."""
        name = "structured_crop_single"
        directory = self.fixture.demo / name
        source = directory / "source"
        source.mkdir()
        demo_contract.write_json(source / "structured.json", {
            "artificial_decoded_boundary": True,
            "meaning": "Handwritten demo-policy control, not a native structured bundle."})
        (source / "data.bin").write_bytes(b"ARTIFICIAL DECODED BOUNDARY: structured single source")
        binding = source_contract.binding_for(directory, "structured")
        verifier.validate_source_binding(binding)
        bundle = self.fixture.bundles[name]
        bundle["metadata"] = deepcopy(bundle["metadata"])
        bundle["metadata"]["source_binding"] = binding
        bundle["source_binding_checked"] = True
        self.source_names.add(name)
        demo_contract.write_json(directory / "color.json", {
            "artificial_decoded_boundary": True, "source_binding": binding})
        summary = json.loads(self.fixture.manifest.read_text())
        frame = next(record for record in summary["frames"] if record["name"] == name)
        paths = [self.fixture.demo / item["path"] for item in frame["files"]]
        paths += [source / "structured.json", source / "data.bin"]
        frame["files"] = demo_contract.file_records(paths, self.fixture.demo)
        demo_contract.write_json(self.fixture.manifest, summary)
        # The negative is a binding-policy violation, not a stale inventory.
        self.assertEqual(len(frame["files"]), 6)
        self.assertEqual(len([path for path in self.fixture.demo.rglob("*") if path.is_file()]), 61)

    def test_frozen_demo_retains_thirteen_memory_bindings_and_59_files(self):
        files, metrics = verifier.verify_demo(self.fixture.demo, demo_contract.SOURCE, demo_contract.ENGINE)
        self.assertEqual(len(files), 59)
        for name in demo_contract.NAMES:
            with self.subTest(name=name):
                source_bound = name == "structured_crop_dual"
                self.assertIs(metrics[name]["source_binding_checked"], source_bound)
                self.assertEqual(metrics[name]["source_file_count"], 2 if source_bound else 0)
                self.assertEqual(metrics[name]["artifact_count"], 6 if source_bound else 4)

    def test_extra_structured_single_binding_rejects_after_summary_repair(self):
        self.add_artificial_structured_single_binding()
        with self.assertRaisesRegex(verifier.ArtifactError, "structured_crop_single.*in.memory.*binding"):
            verifier.verify_demo(self.fixture.demo, demo_contract.SOURCE, demo_contract.ENGINE)

    def test_identical_disjoint_repeat_does_not_relax_frozen_binding_policy(self):
        self.add_artificial_structured_single_binding()
        self.fixture.reports()
        repeat = self.fixture.root / "repeat"
        shutil.copytree(self.fixture.demo, repeat)
        primary_files = sorted(path for path in self.fixture.demo.rglob("*") if path.is_file())
        self.assertEqual(len(primary_files), 61)
        for path in primary_files:
            copied = repeat / path.relative_to(self.fixture.demo)
            self.assertEqual(path.read_bytes(), copied.read_bytes())
            self.assertNotEqual((path.stat().st_dev, path.stat().st_ino),
                                (copied.stat().st_dev, copied.stat().st_ino))
        with self.assertRaisesRegex(verifier.ArtifactError, "structured_crop_single.*in.memory.*binding"):
            verifier.verify_outputs(self.fixture.root, demo_contract.SOURCE["repository_head"], repeat)

    def test_general_structured_single_source_binding_remains_supported(self):
        # This independent verifier instance has no patched decoded boundary.
        # The complete handwritten source/color bytes are actually validated.
        directory = self.fixture.root / "general-structured-single"
        source_contract.make_fixture(directory, "structured", mode="single", spatial_structured=True)
        bundle = source_contract.verifier.verify_bundle(directory)
        self.assertTrue(bundle["source_binding_checked"])
        self.assertEqual(bundle["readout_mode"], "single")
        self.assertEqual(bundle["source_kind"], "structured_spatial")
        self.assertEqual(bundle["metadata"]["source_binding"]["source_kind"], "structured")
        self.assertEqual(len(bundle["source_files"]), 2)
        self.assertEqual(len(bundle["files"]), 4)


if __name__ == "__main__":
    unittest.main()

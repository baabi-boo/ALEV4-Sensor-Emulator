"""Independent Phase 5 demo/preview/association/repeat fixture controls.

Only verify_bundle is mocked at an explicitly artificial decoded boundary.
Fake typed arrays and handwritten configurations below are not native color
results, and fake source bytes are not source-validation evidence. Real files,
strict summaries, independent display arithmetic and the full report/CLI gate
are exercised. No MATLAB/Octave, ignored output, NumPy or production native
source is read. Source and wire semantics have their own unmocked controls.
"""
from contextlib import redirect_stderr, redirect_stdout
from copy import deepcopy
import hashlib
import importlib.util
import io
import json
import math
import os
from pathlib import Path
import shutil
import tempfile
import unittest
from unittest import mock

from test_phase5_numerical_report import synthetic_report, failure_report, HISTORICAL

SPEC = importlib.util.spec_from_file_location("phase5_demo_verifier",
    Path(__file__).resolve().parents[1] / "verify_phase5_artifacts.py")
verifier = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(verifier)
NAMES = ("single_dark", "single_flat_rggb", "single_flat_bggr", "single_flat_grbg",
    "single_flat_gbrg", "single_ramp_signed", "single_edge", "color_patches", "dual_handoff",
    "dual_rails", "structured_crop_single", "structured_crop_dual", "unmapped_camera", "unknown_physical")
SOURCE = {key: HISTORICAL["provenance"][key] for key in ("repository_head", "isetcam_head", "isethdrsensor_head")}
ENGINE = (HISTORICAL["runtime"], HISTORICAL["runtime_version"])
MASKS = ("observed_usable", "reconstruction_known", "reconstruction_valid")


def write_json(path, value):
    path.write_text(json.dumps(value, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")


def numeric(values, shape, kind="double"):
    return verifier.Array(kind, tuple(shape), list(values))


def typed(value):
    if isinstance(value, dict):
        return {key: typed(item) for key, item in value.items()}
    if isinstance(value, str):
        return verifier.Char(value, (1, len(value)))
    if isinstance(value, bool):
        return numeric([value], (1, 1), "logical")
    if isinstance(value, (int, float)):
        return numeric([value], (1, 1))
    if not value:
        return numeric([], (0, 0))
    if isinstance(value[0], str):
        return verifier.Cell([typed(item) for item in value], (1, len(value)))
    if isinstance(value[0], list):
        return numeric([item for row in value for item in row], (len(value), len(value[0])))
    return numeric(value, (1, len(value)))


def artificial_case(index):
    """Handwritten demo definitions; never calls verifier.fixture_spec."""
    name = NAMES[index]
    crop = index in (10, 11)
    dual = index in (8, 9, 11)
    mode = "dual" if dual else "single"
    shape = (4, 5) if crop else (6, 8)
    pattern = ("RGGB", "BGGR", "GRBG", "GBRG")[index - 1] if index in (1, 2, 3, 4) else "BGGR" if crop else "RGGB"
    kind = "structured_spatial" if crop else "structured" if index == 5 else "spatial" if index == 6 else "direct"
    shot = index in (0, 8, 10, 11, 12)
    sensor = dict(schema_version="1.0", image_size=list(shape), wavelength_nm=[450, 550, 650],
        bin_width_nm=[10, 10, 10], qe=[[0, 0, 1], [0, 1, 0], [1, 0, 0]], pixel_pitch_m=6e-6,
        fill_factor=1, full_well_e=3000, shot_noise=shot, cfa_pattern=pattern,
        read_noise_e=3 if dual or index == 0 else .75 if crop else 1 if index == 12 else 0,
        gain_dn_per_e=.5 if dual else 2, black_level_dn=64 if dual else 256, adc_bits=16 if dual else 12)
    configuration = dict(schema_version="2.0", sensor=sensor,
        high_gain=dict(gain_dn_per_e=4, black_level_dn=64, adc_bits=12, read_noise_e=.6 if shot else 0),
        low_gain=dict(gain_dn_per_e=.5, black_level_dn=64, adc_bits=12, read_noise_e=1.2 if shot else 0),
        merge=dict(start_e=600, end_e=900)) if dual else sensor
    geometry = [] if kind == "direct" else dict(schema_version="1.0", full_grid_size=[6, 8],
        active_roi=[2, 2, 4, 5] if crop else [1, 1, 6, 8], pixel_pitch_m=6e-6,
        origin_xy_m=[0, 0], full_grid_cfa_pattern="RGGB",
        parameter_sources=["ASSUMED-GENERIC-GEOMETRY", "ASSUMED-CFA-ORIGIN"])
    mapping = [] if index == 12 else dict(matrix_camera_to_awg4=
        [[1.05, -.04, -.01], [-.02, 1.03, -.01], [.01, -.03, 1.02]] if index == 7 else [[1, 0, 0], [0, 1, 0], [0, 0, 1]],
        white_balance_gains=[1.25, .875, 1.125] if index == 7 else [1, 1, 1],
        input_domain="camera_rgb_linear", output_domain="awg4_linear", channel_order="RGB", matrix_convention="column_vector",
        illuminant_assumption="Synthetic ideal three-band illumination; no measured camera illuminant.",
        reference_white_assumption="Assumed D65-relative display interpretation; no camera white calibration.",
        source_ids=["ASSUMED-P5-PATCH-MAPPING" if index == 7 else "ASSUMED-P5-IDENTITY-MAPPING"],
        parameter_classification="assumed")
    profile = dict(schema_version="1.0", reference_e=512, mapping=mapping, demosaic_method="bilinear",
        boundary_policy="reflect_about_sample_centers", parameter_classification="assumed")
    count = math.prod(shape)
    raw = [768] * count
    patches = ((512, 64, 32), (32, 512, 64), (64, 32, 512), (384, 384, 384),
               (0, 0, 0), (1024, 512, 64), (64, 768, 768), (1536, 1536, 512))
    if 1 <= index <= 7:
        raw = []
        for row in range(shape[0]):
            for col in range(shape[1]):
                channel = "RGB".index(pattern[2 * (row % 2) + col % 2])
                charge = (128, 192, 256)[channel] if index <= 4 else \
                    (32, 64, 96, 128, 256, 512, 768, 1152)[col] - 96 if index == 5 else \
                    ((32, 64, 16) if col < 4 else (384, 256, 128))[channel] if index == 6 else \
                    patches[(row // 3) * 4 + col // 2][channel]
                raw.append(2 * charge + 256)
    if index == 13:
        raw = [320, 384, 448, 512, 640, 768, 896, 1024] * 6
        raw[0], raw[-1] = 0, 4095
    observed = {"raw_dn": numeric(raw, shape, "uint16")}
    if dual:
        observed = {key: {"raw_dn": numeric(values, shape, "uint16")} for key, values in
            (("high_gain", [0, 4095, 128, 64, 4095, 0, 4095, 200] * 6 if index == 9 else [900] * count),
             ("low_gain", [0, 4095, 0, 64, 400, 400, 0, 80] * 6 if index == 9 else [200] * count))}
    paths = {}
    for path in ("high_gain", "low_gain") if dual else ("single",):
        paths[path] = dict(adc_clipping_known=numeric([index != 13] * count, shape, "logical"),
            adc_low_clipped=numeric([index == 9 and col == 0 for _ in range(shape[0]) for col in range(shape[1])], shape, "logical"),
            adc_high_clipped=numeric([index == 9 and col in ((1, 4) if path == "high_gain" else (1,))
                for _ in range(shape[0]) for col in range(shape[1])], shape, "logical"))
    normalized = dict(geometry=typed(geometry), source_stage=typed("direct" if kind == "direct" else "readout"),
        observed=observed, masks=dict(paths=paths,
            physical_saturation_known=numeric([index != 13] * count, shape, "logical"),
            physical_saturated=numeric([index == 9 and col == 1 for _ in range(shape[0]) for col in range(shape[1])], shape, "logical")))
    # Deliberately artificial decoded-stage boundary, not a color simulation.
    # Asymmetry exercises C RGB order, clipping and every mask classification.
    stage = dict(rgb=numeric([(-.17, .011, .37, 1.4, .23, .08, .005, .6, .9)[(i + index) % 9]
        for i in range(count * 3)], (*shape, 3)), masks={})
    stage["masks"] = {
        "observed_usable": numeric([i // 3 != 0 for i in range(count * 3)], (*shape, 3), "logical"),
        "reconstruction_known": numeric([i // 3 != 2 for i in range(count * 3)], (*shape, 3), "logical"),
        "reconstruction_valid": numeric([i // 3 not in (0, 1, 2) for i in range(count * 3)], (*shape, 3), "logical")}
    binding = {"kind": "bundle_observation", "source_kind": "structured"} if index == 11 else {"kind": "in_memory_observation"}
    return dict(configuration=configuration, image_size=list(shape), sensor=sensor, readout_mode=mode, source_kind=kind,
        source=dict(SOURCE), runtime=ENGINE, mapped=index != 12, source_binding_checked=index == 11,
        metadata=dict(provenance=deepcopy(HISTORICAL["provenance"]), source_binding=binding),
        result=dict(profile=typed(profile), normalized=normalized, demosaic=stage, awg4=stage if index != 12 else typed([])))


def independent_preview(bundle):
    """Handwritten scalar S5-02/S5-06 route, independent of production code."""
    domain = "awg4_linear" if bundle["mapped"] else "camera_rgb_as_linear_srgb"
    stage = bundle["result"]["awg4" if bundle["mapped"] else "demosaic"]
    a = ((.704858320407232064, .129760295170463003, .115837311473976537),
         (.254524176404027025, .781477732712002049, -.036001909116029039), (0., 0., 1.089057750759878429))
    b = ((12831/3959, -329/214, -1974/3959), (-851781/878810, 1648619/878810, 36519/878810),
         (705/12673, -2585/12673, 705/667))
    output = bytearray()
    invalid_count = unknown_count = low = high = 0
    for start in range(0, len(stage["rgb"]), 3):
        values = list(stage["rgb"][start:start+3])
        if bundle["mapped"]:
            values = [sum(x*y for x, y in zip(row, values)) for row in a]
            values = [sum(x*y for x, y in zip(row, values)) for row in b]
        low += len([value for value in values if value < 0])
        high += len([value for value in values if value > 1])
        masks = stage["masks"]
        invalid = any(not masks["observed_usable"][i] or
                      (masks["reconstruction_known"][i] and not masks["reconstruction_valid"][i])
                      for i in range(start, start+3))
        unknown = not invalid and any(not masks["reconstruction_known"][i] for i in range(start, start+3))
        invalid_count += invalid
        unknown_count += unknown
        for channel, value in enumerate(values):
            value = max(0., min(1., value))
            encoded = value * 12.92 if value <= .0031308 else 1.055 * pow(value, 1/2.4) - .055
            output.append((255, 0, 255)[channel] if invalid else int(encoded * 255 + .5))
    height, width = bundle["image_size"]
    metadata = dict(format="ALEV4-SYNTHETIC-COLOR-PREVIEW", schema_version="1.0", source_domain=domain,
        target_domain="srgb_display_encoded", exposure_stops=0,
        conversion="published_awg4_to_xyz_d65_then_linear_srgb" if bundle["mapped"] else "assumed_camera_rgb_as_linear_srgb",
        source_ids=["S5-02", "S5-06"] if bundle["mapped"] else ["ASSUMED-CAMERA-RGB-AS-SRGB", "S5-06"],
        transfer="srgb_piecewise", clip_policy="linear_clamp_0_1", quantization="round_half_up_8bit",
        mask_policy="usable_and_not_known_invalid", invalid_rgb=[1, 0, 1], invalid_pixel_count=invalid_count,
        unknown_reconstruction_pixel_count=unknown_count, low_clipped_component_count=low,
        high_clipped_component_count=high, parameter_classification="assumed", display_only=True,
        synthetic=True, calibrated_alev4=False)
    return f"P6\n{width} {height}\n255\n".encode() + output, metadata


def file_records(paths, root):
    return [dict(path=path.relative_to(root).as_posix(), byte_count=path.stat().st_size,
                 sha256=hashlib.sha256(path.read_bytes()).hexdigest())
            for path in sorted(paths, key=lambda path: path.relative_to(root).as_posix())]


class Phase5DemoContractTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="phase5-artificial-demo-")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.demo = self.root / "demo"
        self.demo.mkdir()
        self.bundles = {name: artificial_case(index) for index, name in enumerate(NAMES)}
        self.summary = dict(schema_version="1.0", phase=5, fixture_set_id="ASSUMED-P5-DEMO-v1", frame_count=14,
            frames=[], status="complete", demo_complete=True, export_readback_complete=True,
            exported_frame_count=14, verified_frame_count=14, synthetic=True, calibrated_alev4=False,
            authentic_arriraw=False, parameter_classification="assumed", release_accepted=False,
            completion_scope="all_14_color_bundles_previews_and_native_readbacks",
            reproducibility="same_runtime_and_version_only", runtime=dict(name=ENGINE[0], version=ENGINE[1]),
            provenance=deepcopy(HISTORICAL["provenance"]))
        for name, bundle in self.bundles.items():
            directory = self.demo / name
            directory.mkdir()
            paths = [directory / "color.json", directory / "data.bin"]
            if name == "structured_crop_dual":
                (directory / "source").mkdir()
                paths += [directory / "source/structured.json", directory / "source/data.bin"]
            for path in paths:
                path.write_bytes(("ARTIFICIAL DECODED BOUNDARY: " + path.relative_to(self.demo).as_posix()).encode())
            image, metadata = independent_preview(bundle)
            (self.demo / (name + ".ppm")).write_bytes(image)
            write_json(self.demo / (name + "-preview.json"), metadata)
            paths += [self.demo / (name + ".ppm"), self.demo / (name + "-preview.json")]
            self.summary["frames"].append(dict(name=name, bundle_dir=name, image_size=bundle["image_size"],
                readout_mode=bundle["readout_mode"], source_kind=bundle["source_kind"],
                source_stage="direct" if bundle["source_kind"] == "direct" else "readout",
                output_domain="awg4_logc4" if bundle["mapped"] else "camera_rgb_linear",
                description="Explicitly artificial Python contract fixture, not a native run.",
                preview_file=name+".ppm", preview_metadata_file=name+"-preview.json", files=file_records(paths, self.demo),
                export_complete=True, readback_verified=True))
        self.manifest = self.demo / "phase5-demo-summary.json"
        write_json(self.manifest, self.summary)
        self.patch = mock.patch.object(verifier, "verify_bundle", side_effect=self.decoded_boundary)
        self.patch.start()
        self.addCleanup(self.patch.stop)

    def decoded_boundary(self, directory, expected_commit=None):
        directory = Path(directory)
        bundle = dict(self.bundles[directory.name])
        sources = [directory / "source/structured.json", directory / "source/data.bin"] if directory.name == "structured_crop_dual" else []
        bundle.update(files=[directory / "color.json", directory / "data.bin", *sources], source_files=sources)
        return bundle

    def reject_summary(self, mutation):
        summary = deepcopy(self.summary)
        mutation(summary)
        write_json(self.manifest, summary)
        try:
            with self.assertRaises(verifier.ArtifactError):
                verifier.verify_demo(self.demo)
        finally:
            write_json(self.manifest, self.summary)

    def repair_file_record(self, directory, name):
        path = directory / "phase5-demo-summary.json"
        summary = json.loads(path.read_text())
        frame = next(record for record in summary["frames"] if record["name"] == name)
        frame["files"] = file_records([directory / item["path"] for item in frame["files"]], directory)
        write_json(path, summary)

    def reports(self):
        validation = self.root / "validation"
        validation.mkdir(exist_ok=True)
        write_json(validation / "phase5-validation.json", synthetic_report())
        for phase in range(1, 6):
            write_json(validation / f"phase{phase}-runner-failures.json", failure_report(phase))

    def test_complete_artificial_demo_covers_dynamic_source_inventory(self):
        files, metrics = verifier.verify_demo(self.demo, SOURCE, ENGINE)
        self.assertEqual(len(files), 59)
        self.assertEqual(set(metrics), set(NAMES))
        self.assertEqual(metrics["structured_crop_dual"]["artifact_count"], 6)
        self.assertEqual(metrics["structured_crop_dual"]["source_file_count"], 2)
        self.assertTrue(all(item["preview_pixels_checked"] for item in metrics.values()))
        self.assertEqual(metrics["unmapped_camera"]["unknown_reconstruction_pixel_count"], 1)

    def test_frozen_summary_inventory_schema_and_complete_flags(self):
        for mutate in (lambda s: s["frames"].pop(), lambda s: s["frames"].reverse(),
            lambda s: s["frames"].append(deepcopy(s["frames"][0])), lambda s: s.pop("fixture_set_id"),
            lambda s: s.__setitem__("extra", True), lambda s: s["frames"][0].__setitem__("name", NAMES[1])):
            self.reject_summary(mutate)
        for key, values in (("frame_count", (13, 15, True)), ("status", ("in_progress", "passed")),
            ("exported_frame_count", (0, 13)), ("verified_frame_count", (0, 13)),
            ("completion_scope", ("generation_only",)), ("reproducibility", ("cross_runtime",)),
            ("parameter_classification", ("measured",)), ("release_accepted", (True, 0)),
            ("calibrated_alev4", (True, 0)), ("authentic_arriraw", (True, 0))):
            for value in values:
                with self.subTest(key=key, value=value):
                    self.reject_summary(lambda s: s.__setitem__(key, value))
        for key in ("demo_complete", "export_readback_complete", "synthetic"):
            for value in (False, 1):
                self.reject_summary(lambda s: s.__setitem__(key, value))

    def test_every_frame_association_and_actual_readback_are_required(self):
        for index in range(14):
            for key, value in (("export_complete", False), ("readback_verified", 1),
                ("bundle_dir", "../outside"), ("preview_file", NAMES[(index+1)%14]+".ppm"),
                ("image_size", [2, 3]), ("source_stage", "invented"), ("description", "")):
                with self.subTest(index=index, key=key):
                    self.reject_summary(lambda s: s["frames"][index].__setitem__(key, value))
        self.reject_summary(lambda s: s["frames"][0].__setitem__("extra", True))
        self.reject_summary(lambda s: s["frames"][0].pop("source_kind"))

    def test_each_file_length_hash_order_and_source_inventory_are_checked(self):
        for index in (0, 11, 13):
            for mutation in (lambda f: f.pop(), lambda f: f.reverse(),
                lambda f: f[0].__setitem__("path", "../outside"),
                lambda f: f[0].__setitem__("byte_count", True), lambda f: f[0].__setitem__("sha256", "0"*64),
                lambda f: f[0].__setitem__("extra", 1)):
                with self.subTest(index=index):
                    self.reject_summary(lambda s: mutation(s["frames"][index]["files"]))
        source = self.demo / "structured_crop_dual/source/data.bin"
        source.write_bytes(source.read_bytes()+b"changed original bytes")
        with self.assertRaisesRegex(verifier.ArtifactError, "inventory/length/hash"):
            verifier.verify_demo(self.demo)

    def test_preview_rehashed_pixels_and_noncanonical_p6_reject(self):
        path = self.demo / "color_patches.ppm"
        original = path.read_bytes()
        variants = (original.replace(b"P6\n", b"P3\n", 1), original.replace(b"8 6", b"6 8", 1),
            original.replace(b"255\n", b"255 \n", 1), original[:-1], original+b"x",
            original[:-1]+bytes([original[-1]^1]))
        for content in variants:
            path.write_bytes(content)
            self.repair_file_record(self.demo, "color_patches")
            with self.subTest(content=content[:14]), self.assertRaisesRegex(verifier.ArtifactError, "P6|bound"):
                verifier.verify_demo(self.demo)
        path.write_bytes(original)

    def test_preview_metadata_is_recomputed_after_repaired_hash(self):
        path = self.demo / "unknown_physical-preview.json"
        original = json.loads(path.read_text())
        mutations = (("source_domain", "camera_rgb_as_linear_srgb"), ("exposure_stops", 1),
            ("source_ids", ["S5-06"]), ("invalid_rgb", [0, 1, 0]), ("mask_policy", "ignore_invalid"),
            ("invalid_pixel_count", 0), ("unknown_reconstruction_pixel_count", 0),
            ("low_clipped_component_count", 999), ("high_clipped_component_count", 999),
            ("display_only", 1), ("calibrated_alev4", True), ("extra", 1))
        for key, value in mutations:
            changed = deepcopy(original)
            changed[key] = value
            write_json(path, changed)
            self.repair_file_record(self.demo, "unknown_physical")
            with self.subTest(key=key), self.assertRaises(verifier.ArtifactError):
                verifier.verify_demo(self.demo)
        write_json(path, original)

    def test_source_runtime_and_provenance_association(self):
        for key, value in (("repository_head", "2"*40), ("isetcam_head", "2"*40), ("meaning", "proof of source cleanliness")):
            self.reject_summary(lambda s: s["provenance"].__setitem__(key, value))
        self.reject_summary(lambda s: s["runtime"].__setitem__("version", "changed"))
        with self.assertRaisesRegex(verifier.ArtifactError, "numerical evidence"):
            verifier.verify_demo(self.demo, SOURCE, ("GNU Octave", "different"))
        self.bundles[NAMES[-1]]["runtime"] = ("GNU Octave", "different")
        with self.assertRaisesRegex(verifier.ArtifactError, "source/runtime association"):
            verifier.verify_demo(self.demo)

    def test_fixture_configs_profiles_and_knownness_are_independent_of_summary(self):
        bundle = self.bundles["single_flat_grbg"]
        bundle["configuration"]["gain_dn_per_e"] = 3
        with self.assertRaisesRegex(verifier.ArtifactError, "configuration"):
            verifier.verify_demo(self.demo)
        bundle["configuration"]["gain_dn_per_e"] = 2
        bundle["result"]["profile"]["reference_e"].values[0] = 256
        with self.assertRaisesRegex(verifier.ArtifactError, "profile"):
            verifier.verify_demo(self.demo)
        bundle["result"]["profile"]["reference_e"].values[0] = 512
        bundle["result"]["normalized"]["observed"]["raw_dn"].values[0] += 1
        with self.assertRaisesRegex(verifier.ArtifactError, "frozen RAW"):
            verifier.verify_demo(self.demo)

    def test_fixed_structured_dual_requires_validated_original_source(self):
        bundle = self.bundles["structured_crop_dual"]
        bundle["source_binding_checked"] = False
        with self.assertRaisesRegex(verifier.ArtifactError, "structured source binding"):
            verifier.verify_demo(self.demo)
        bundle["source_binding_checked"] = True
        bundle["metadata"]["source_binding"]["source_kind"] = "spatial"
        with self.assertRaisesRegex(verifier.ArtifactError, "structured source binding"):
            verifier.verify_demo(self.demo)

    def test_missing_extra_symbolic_and_hardlinked_files_reject(self):
        extra = self.demo / "extra"
        extra.write_bytes(b"foreign")
        with self.assertRaisesRegex(verifier.ArtifactError, "missing/extra"):
            verifier.verify_demo(self.demo)
        extra.unlink()
        path = self.demo / "single_dark.ppm"
        original = path.read_bytes()
        path.unlink()
        with self.assertRaises(verifier.ArtifactError):
            verifier.verify_demo(self.demo)
        target = self.root / "foreign.ppm"
        target.write_bytes(original)
        path.symlink_to(target)
        with self.assertRaises(verifier.ArtifactError):
            verifier.verify_demo(self.demo)
        path.unlink()
        os.link(target, path)
        with self.assertRaises(verifier.ArtifactError):
            verifier.verify_demo(self.demo)

    def test_outputs_and_cli_keep_artifact_evidence_distinct_from_release(self):
        self.reports()
        repeat = self.root / "repeat"
        shutil.copytree(self.demo, repeat)
        result = verifier.verify_outputs(self.root, SOURCE["repository_head"], repeat)
        self.assertEqual(result["artifact_count"], 59)
        self.assertEqual(result["numerical_test_groups"], 149)
        self.assertTrue(result["phase5_artifact_evidence_complete"])
        self.assertTrue(result["all_five_runner_failure_reports_checked"])
        self.assertFalse(result["complete_phase_acceptance"])
        self.assertFalse(result["release_accepted"])
        self.assertFalse(result["input_source_authenticated"])
        self.assertFalse(verifier.verify_outputs(self.root)["phase5_artifact_evidence_complete"])
        stdout, stderr = io.StringIO(), io.StringIO()
        with redirect_stdout(stdout), redirect_stderr(stderr):
            code = verifier.main([str(self.root), "--compare-dir", str(repeat)])
        self.assertEqual(code, 0, stderr.getvalue())
        self.assertTrue(json.loads(stdout.getvalue())["compared_demo_byte_identical"])

    def test_repeat_requires_distinct_directory_and_all_source_bytes(self):
        self.reports()
        with self.assertRaisesRegex(verifier.ArtifactError, "distinct"):
            verifier.verify_outputs(self.root, compare_dir=self.demo)
        repeat = self.root / "repeat"
        shutil.copytree(self.demo, repeat)
        changed = repeat / "structured_crop_dual/source/data.bin"
        changed.write_bytes(changed.read_bytes()+b"modified but individually rehashed")
        self.repair_file_record(repeat, "structured_crop_dual")
        with self.assertRaisesRegex(verifier.ArtifactError, "not byte-identical"):
            verifier.verify_outputs(self.root, compare_dir=repeat)

    def test_repeat_cross_filename_hardlink_rejects(self):
        self.reports()
        repeat = self.root / "repeat"
        shutil.copytree(self.demo, repeat)
        target = repeat / "structured_crop_dual/source/structured.json"
        target.unlink()
        os.link(self.demo / "single_dark/data.bin", target)
        with self.assertRaises(verifier.ArtifactError):
            verifier.verify_outputs(self.root, compare_dir=repeat)

    def test_no_mocked_bundle_can_hide_demo_entry_replacement_during_read(self):
        original = verifier.preview_bytes
        changed = False
        def substitute(bundle, options):
            nonlocal changed
            result = original(bundle, options)
            if not changed:
                path = self.demo / "single_dark.ppm"
                content = path.read_bytes()
                path.unlink()
                path.write_bytes(content)
                changed = True
            return result
        with mock.patch.object(verifier, "preview_bytes", side_effect=substitute):
            with self.assertRaisesRegex(verifier.ArtifactError, "changed during verification"):
                verifier.verify_demo(self.demo)


if __name__ == "__main__":
    unittest.main()

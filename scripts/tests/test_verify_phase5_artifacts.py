"""Portable, real-byte controls for general in-memory Phase 5 color bundles.

Every fixture is created in a temporary directory by handwritten Python
arithmetic. No generated outputs, native color implementation, Octave, NumPy,
demo success receipt or verifier-produced expected samples are used.
"""
from copy import deepcopy
import hashlib
import importlib.util
import json
import math
import os
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

import phase5_fixture_support as fixture


SCRIPTS = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("general_phase5_verifier", SCRIPTS / "verify_phase5_artifacts.py")
verifier = importlib.util.module_from_spec(spec)
spec.loader.exec_module(verifier)


def value_at(result, path):
    for part in path.split(".") if path else ():
        result = result[part]
    return result


def assign(result, path, value):
    parts = path.split(".")
    value_at(result, ".".join(parts[:-1]))[parts[-1]] = value


class GeneralColorBundleTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.serial = 0

    def bundle(self, result=None, **options):
        self.serial += 1
        path = self.root / f"color_{self.serial}"
        result = fixture.make_result(**options) if result is None else result
        return path, result, fixture.write_bundle(path, result)

    def rejected(self, path, message=None, *, before_payload=False):
        expected = self.assertRaisesRegex(verifier.ArtifactError, message) if message else \
                   self.assertRaises(verifier.ArtifactError)
        with mock.patch.object(verifier, "bounded", wraps=verifier.bounded) as payload_read:
            with expected:
                verifier.verify_bundle(path)
            if before_payload:
                payload_read.assert_not_called()

    def test_unmapped_single_retains_types_signed_samples_and_unknown_state(self):
        path, _, _ = self.bundle()
        checked = verifier.verify_bundle(path, expected_commit="1" * 40)
        result = checked["result"]
        self.assertFalse(checked["mapped"])
        self.assertEqual(checked["image_size"], (2, 3))
        self.assertEqual(checked["readout_mode"], "single")
        self.assertTrue(checked["deterministic_arithmetic_checked"])
        self.assertFalse(checked["source_binding_checked"])
        self.assertFalse(checked["input_source_authenticated"])
        self.assertFalse(checked["random_stream_reproduced"])
        self.assertEqual(checked["source_files"], [])
        self.assertEqual({p.name for p in checked["files"]}, {"color.json", "data.bin"})
        self.assertEqual(list(result["normalized"]["electrons"]), [-4, -2, 0, 6, 16, 123.5])
        self.assertEqual(result["normalized"]["observed"]["raw_dn"].class_name, "uint16")
        self.assertEqual(result["normalized"]["masks"]["observed_usable"].class_name, "logical")
        self.assertEqual(list(result["normalized"]["masks"]["physical_saturation_known"]), [0] * 6)
        self.assertEqual(list(result["normalized"]["masks"]["reconstruction_known"]), [1, 0, 0, 0, 0, 1])
        self.assertEqual(result["awg4"].shape, (0, 0))
        self.assertEqual(result["awg4"].class_name, "double")
        self.assertEqual(result["operation_order"].shape, (1, 3))

    def test_mapped_single_retains_independent_matrix_and_signed_log_values(self):
        path, _, _ = self.bundle(mapped=True)
        checked = verifier.verify_bundle(path)
        result = checked["result"]
        self.assertTrue(checked["mapped"])
        self.assertEqual(list(result["awg4"]["rgb"])[:3], [-.12109375, -.08984375, .50390625])
        self.assertLess(min(result["awg4"]["rgb"]), 0)
        self.assertLess(min(result["logc4"]["rgb"]), 0)
        self.assertGreater(max(result["demosaic"]["rgb"]), 1)
        self.assertEqual(result["logc4"]["rgb"].units, "LogC4")
        self.assertEqual(list(result["logc4"]["source_ids"]), ["S5-01", "S5-03"])
        for name in fixture.MASKS:
            self.assertEqual(result["awg4"]["masks"][name], result["logc4"]["masks"][name])

    def test_all_cfa_phases_and_small_nonsquare_shapes_are_portable(self):
        for pattern in ("RGGB", "BGGR", "GRBG", "GBRG"):
            for shape in ((2, 2), (3, 4), (3, 5)):
                with self.subTest(pattern=pattern, shape=shape):
                    raw = list(range(1, math.prod(shape) + 1))
                    path, _, _ = self.bundle(mapped=True, pattern=pattern, shape=shape, raw={"single": raw})
                    result = verifier.verify_bundle(path)["result"]
                    mosaic, rgb = result["normalized"]["mosaic"], result["demosaic"]["rgb"]
                    self.assertEqual(rgb.shape, (*shape, 3))
                    for row in range(shape[0]):
                        for col in range(shape[1]):
                            channel = "RGB".index(pattern[(row % 2) * 2 + col % 2])
                            self.assertEqual(rgb[3 * (row * shape[1] + col) + channel], mosaic[row * shape[1] + col])

    def test_dual_observation_replays_transition_and_both_invalid_fallback(self):
        path, _, _ = self.bundle(mapped=True, mode="dual")
        checked = verifier.verify_bundle(path)
        normalized = checked["result"]["normalized"]
        self.assertEqual(checked["readout_mode"], "dual")
        self.assertEqual(list(normalized["electrons"])[:2], [-.75, -.125])
        self.assertAlmostEqual(normalized["electrons"][2], 9.9123125, places=13)
        self.assertEqual(normalized["electrons"][4], 39.25)
        self.assertEqual(normalized["electrons"][5], 510.75)
        self.assertEqual(list(normalized["masks"]["observed_usable"]), [0, 1, 1, 1, 1, 0])
        self.assertEqual(list(normalized["masks"]["reconstruction_valid"]), [0] * 6)

    def test_true_c_order_rgb_bytes_have_literal_independent_values(self):
        path, _, metadata = self.bundle()
        rgb = [-.0625, .03125, .25, -.03125, -.03125, .25, 0, .94921875, .25,
               -.0625, .09375, .25, -.03125, .490234375, .25, 0, 1.9296875, .25]
        data = (path / "data.bin").read_bytes()
        node = fixture.tree_node(metadata, "demosaic.rgb")
        self.assertEqual(node["shape"], [2, 3, 3])
        self.assertEqual(data[node["offset"]:node["offset"] + node["byte_count"]], struct.pack("<18d", *rgb))
        raw = fixture.tree_node(metadata, "normalized.observed.raw_dn")
        self.assertEqual(data[raw["offset"]:raw["offset"] + raw["byte_count"]], struct.pack("<6H", 0, 4, 8, 20, 40, 255))
        self.assertEqual(list(verifier.verify_bundle(path)["result"]["demosaic"]["rgb"]), rgb)

    def test_plane_major_and_column_major_rgb_are_rejected_after_rehash(self):
        for order in ("planes", "matlab"):
            with self.subTest(order=order):
                path, result, _ = self.bundle()
                rgb = result["demosaic"]["rgb"].values
                indexes = [3 * (row * 3 + col) + channel for channel in range(3)
                           for row, col in ([(r, c) for r in range(2) for c in range(3)] if order == "planes"
                                            else [(r, c) for c in range(3) for r in range(2)])]
                fixture.replace_samples(path, "demosaic.rgb", [rgb[index] for index in indexes])
                self.rejected(path, "demosaic RGB")

    def test_partial_knownness_and_exact_nonzero_matrix_support(self):
        matrix = ((0, 0, 0), (1, 0, 0), (0, 0, 1e-200))
        known, saturated = [False, False, True, True, False, True], [False, False, False, True, False, False]
        path, _, _ = self.bundle(mapped=True, matrix=matrix, gains=(1, 1, 1),
                                  physical_known=known, physical=saturated)
        result = verifier.verify_bundle(path)["result"]
        normalized, awg4 = result["normalized"]["masks"], result["awg4"]
        self.assertEqual(list(normalized["reconstruction_known"]), [1, 0, 1, 1, 0, 1])
        self.assertEqual(list(normalized["reconstruction_valid"]), [0, 0, 1, 0, 0, 0])
        for index in range(0, 18, 3):
            self.assertEqual(awg4["rgb"][index], 0)
            for key in fixture.MASKS:
                self.assertEqual(awg4["masks"][key][index], 1)
                self.assertEqual(awg4["masks"][key][index + 1], result["demosaic"]["masks"][key][index])
                self.assertEqual(awg4["masks"][key][index + 2], result["demosaic"]["masks"][key][index + 2])
        self.assertEqual(awg4["masks"]["reconstruction_known"][2], 0)
        self.assertGreater(awg4["rgb"][2], 0)

    def test_consistent_in_memory_diagnostics_are_not_source_authentication(self):
        for physical in (None, [False] * 6, [True] * 6):
            with self.subTest(physical=physical):
                path, _, _ = self.bundle(mapped=True, physical=physical)
                checked = verifier.verify_bundle(path)
                self.assertTrue(checked["deterministic_arithmetic_checked"])
                self.assertFalse(checked["source_binding_checked"])
                self.assertFalse(checked["input_source_authenticated"])

    def test_unicode_character_extents_follow_declared_runtime(self):
        for engine, extent in (("GNU Octave", 6), ("MATLAB", 3)):
            with self.subTest(engine=engine):
                path, result, _ = self.bundle(mapped=True)
                result["profile"]["mapping"]["illuminant_assumption"] = "λ😀"
                metadata = fixture.write_bundle(path, result, engine=dict(name=engine, version="artificial"))
                node = fixture.tree_node(metadata, "profile.mapping.illuminant_assumption")
                self.assertEqual(node["shape"], [1, extent])
                self.assertEqual(verifier.verify_bundle(path)["runtime"], (engine, "artificial"))
                node["shape"] = [1, extent + 1]
                fixture.write_metadata(path, metadata)
                self.rejected(path, "Character shape/runtime extent", before_payload=True)

    def test_profile_text_and_source_id_limits_accept_the_exact_boundary(self):
        path, result, _ = self.bundle(mapped=True)
        mapping = result["profile"]["mapping"]
        mapping["illuminant_assumption"] = " " * 1024
        mapping["reference_white_assumption"] = "w" * 1024
        mapping["source_ids"] = fixture.cell_row([f"s{index:02d}" + "x" * 125 for index in range(32)])
        fixture.write_bundle(path, result)
        self.assertTrue(verifier.verify_bundle(path)["mapped"])

    def test_native_classes_remain_part_of_the_semantic_schema(self):
        cases = [("normalized.observed.raw_dn", fixture.numbers([0, 4, 8, 20, 40, 255])),
                 ("normalized.masks.observed_usable", fixture.numbers([0, 1, 1, 1, 1, 0])),
                 ("profile.reference_e", fixture.numbers([1], (1, 1), "logical")),
                 ("synthetic", 1), ("calibrated_alev4", 0),
                 ("demosaic.masks.reconstruction_valid", fixture.numbers([0] * 18, (2, 3, 3)))]
        for path_name, replacement in cases:
            with self.subTest(path=path_name):
                result = fixture.make_result(mapped=True)
                assign(result, path_name, replacement)
                path, _, _ = self.bundle(result)
                self.rejected(path, "class|shape|uint16")

    def test_native_shapes_and_orientations_are_not_flattened(self):
        cases = [("normalized.observed.raw_dn", (3, 2)), ("normalized.electrons", (3, 2)),
                 ("normalized.image_size", (2, 1)), ("demosaic.rgb", (3, 2, 3)),
                 ("profile.mapping.matrix_camera_to_awg4", (1, 9)),
                 ("profile.mapping.white_balance_gains", (3, 1)),
                 ("operation_order", (6, 1)), ("logc4.source_ids", (2, 1))]
        for path_name, shape in cases:
            with self.subTest(path=path_name):
                result = fixture.make_result(mapped=True)
                value_at(result, path_name).shape = shape
                path, _, _ = self.bundle(result)
                self.rejected(path)

    def test_empty_stages_and_geometry_require_canonical_double_zero_by_zero(self):
        for name in ("profile.mapping", "awg4", "logc4", "normalized.geometry"):
            for replacement in (fixture.numbers([], (1, 0)), fixture.numbers([], (0, 0), "logical")):
                with self.subTest(path=name, replacement=replacement):
                    result = fixture.make_result()
                    assign(result, name, replacement)
                    path, _, _ = self.bundle(result)
                    self.rejected(path, "class|shape")

    def test_stage_labels_domains_units_and_channel_order_are_strict(self):
        cases = [("normalized.domain", "camera_rgb_linear"), ("normalized.stage", "demosaic"),
                 ("normalized.units", "electrons"), ("demosaic.domain", "awg4_linear"),
                 ("demosaic.method", "nearest"), ("demosaic.boundary_policy", "edge_repeat"),
                 ("demosaic.channel_order", "BGR"), ("awg4.domain", "camera_rgb_linear"),
                 ("awg4.stage", "logc4_encode"), ("logc4.units", "relative"),
                 ("logc4.domain", "camera_logc4"), ("result_kind", "spatial_exposure"),
                 ("profile.parameter_classification", "measured")]
        for name, replacement in cases:
            with self.subTest(path=name):
                result = fixture.make_result(mapped=True)
                assign(result, name, replacement)
                path, _, _ = self.bundle(result)
                self.rejected(path, "literal")

    def test_numeric_descriptor_units_are_independently_required(self):
        cases = [("profile.reference_e", "electrons"), ("normalized.electrons", "relative"),
                 ("normalized.mosaic", "dimensionless"), ("normalized.observed.raw_dn", "electrons"),
                 ("normalized.masks.observed_usable", "mask"), ("demosaic.rgb", "LogC4"),
                 ("demosaic.support_radius_pixels", "pixels"), ("awg4.rgb", "DN"), ("logc4.rgb", "relative")]
        for name, units in cases:
            with self.subTest(path=name):
                path, _, metadata = self.bundle(mapped=True)
                fixture.tree_node(metadata, name)["units"] = units
                fixture.write_metadata(path, metadata)
                self.rejected(path, "units", before_payload=True)

    def test_semantic_structures_reject_extra_and_missing_fields(self):
        for name in ("", "profile", "profile.mapping", "normalized", "normalized.observed", "normalized.masks",
                     "normalized.masks.paths.single", "demosaic", "demosaic.masks", "awg4", "logc4"):
            for change in ("extra", "missing"):
                with self.subTest(path=name, change=change):
                    result = fixture.make_result(mapped=True)
                    target = value_at(result, name)
                    if change == "extra":
                        target["unexpected"] = False
                    else:
                        target.pop(next(iter(target)))
                    path, _, _ = self.bundle(result)
                    self.rejected(path, "fields")

    def test_reference_is_explicit_finite_positive_and_matches_normalized(self):
        for value in (0, -1, math.inf, math.nan, True, fixture.numbers([], (0, 0))):
            with self.subTest(reference=value):
                result = fixture.make_result()
                result["profile"]["reference_e"] = value
                path, _, _ = self.bundle(result)
                self.rejected(path)
        path, result, _ = self.bundle()
        result["normalized"]["reference_e"] = 32
        fixture.write_bundle(path, result)
        self.rejected(path, "reference disagrees")

    def test_mapping_profile_values_and_assumptions_are_required(self):
        cases = [("matrix_convention", "row_vector"), ("input_domain", "awg4_linear"),
                 ("output_domain", "srgb"), ("channel_order", "BGR"),
                 ("parameter_classification", "calibrated"), ("illuminant_assumption", ""),
                 ("illuminant_assumption", "x" * 1025), ("reference_white_assumption", "white\0"),
                 ("source_ids", fixture.cell_row(["same", "same"])),
                 ("source_ids", fixture.cell_row(["x" * 129])),
                 ("source_ids", fixture.cell_row([str(i) for i in range(33)])),
                 ("source_ids", fixture.cell_row([])),
                 ("white_balance_gains", fixture.vector([1, 0, 1])),
                 ("white_balance_gains", fixture.vector([1, -1, 1])),
                 ("white_balance_gains", fixture.vector([1, math.inf, 1])),
                 ("matrix_camera_to_awg4", fixture.numbers([math.nan] + [0] * 8, (3, 3)))]
        for key, value in cases:
            with self.subTest(field=key, value=value):
                result = fixture.make_result(mapped=True)
                result["profile"]["mapping"][key] = value
                path, _, _ = self.bundle(result)
                self.rejected(path)

    def test_mapping_presence_and_exact_operation_order_must_agree(self):
        for mapped in (False, True):
            for change in ("reorder", "duplicate", "missing", "extra", "stages"):
                with self.subTest(mapped=mapped, change=change):
                    result = fixture.make_result(mapped=mapped)
                    order = result["operation_order"].items
                    if change == "reorder":
                        order[0], order[1] = order[1], order[0]
                    elif change == "duplicate":
                        order[1] = order[0]
                    elif change == "missing":
                        order.pop()
                    elif change == "extra":
                        order.append("implicit_white_balance")
                    elif mapped:
                        result["awg4"] = fixture.numbers([], (0, 0))
                    else:
                        result["logc4"] = deepcopy(fixture.make_result(mapped=True)["logc4"])
                    result["operation_order"] = fixture.cell_row(order)
                    path, _, _ = self.bundle(result)
                    self.rejected(path)

    def test_each_retained_numerical_stage_rejects_repaired_hash_changes(self):
        for name, index in (("normalized.observed.raw_dn", 1), ("normalized.electrons", 1),
                            ("normalized.mosaic", 1), ("demosaic.rgb", 1), ("awg4.rgb", 1), ("logc4.rgb", 1)):
            with self.subTest(path=name):
                path, result, _ = self.bundle(mapped=True)
                values = list(value_at(result, name).values)
                values[index] += 1 if name.endswith("raw_dn") else .125
                metadata = fixture.replace_samples(path, name, values)
                self.assertEqual(metadata["payload"]["sha256"], hashlib.sha256((path / "data.bin").read_bytes()).hexdigest())
                self.rejected(path, "replay|derived|sign")

    def test_hash_rejection_checks_actual_payload_without_repair(self):
        path, result, _ = self.bundle()
        values = list(result["normalized"]["electrons"].values)
        values[1] += .125
        fixture.replace_samples(path, "normalized.electrons", values, rehash=False)
        self.rejected(path, "SHA-256")

    def test_packed_nonfinite_doubles_and_noncanonical_logical_bytes_reject(self):
        for value in (math.nan, math.inf, -math.inf):
            with self.subTest(nonfinite=value):
                path, result, _ = self.bundle()
                values = list(result["demosaic"]["rgb"].values)
                values[0] = value
                fixture.replace_samples(path, "demosaic.rgb", values)
                self.rejected(path, "Nonfinite")
        for value in (2, 255):
            with self.subTest(logical=value):
                path, _, _ = self.bundle()
                fixture.replace_samples(path, "normalized.masks.observed_usable", [value, 1, 1, 1, 1, 0])
                self.rejected(path, "Logical payload bytes")

    def test_signed_zero_and_tiny_nonzero_changes_have_no_absolute_error_floor(self):
        path, result, _ = self.bundle()
        values = list(result["normalized"]["electrons"].values)
        values[2] = -0.0
        fixture.replace_samples(path, "normalized.electrons", values)
        self.rejected(path, "exact zero or sign")
        path, result, _ = self.bundle(sensor_changes=dict(gain_dn_per_e=1e290, black_level_dn=0),
                                      raw={"single": [1, 2, 3, 4, 5, 6]})
        self.assertTrue(verifier.verify_bundle(path)["deterministic_arithmetic_checked"])
        values = list(result["normalized"]["mosaic"].values)
        self.assertGreater(values[0], 0)
        self.assertLess(values[0], 1e-290)
        values[0] = 0
        fixture.replace_samples(path, "normalized.mosaic", values)
        self.rejected(path, "exact zero or sign")

    def test_wrong_matrix_models_fail_even_with_consistent_downstream_log(self):
        for model in ("transpose", "white_balance_after", "double_white_balance", "clip_signed", "swap_rgb"):
            with self.subTest(model=model):
                result = fixture.make_result(mapped=True)
                camera = result["demosaic"]["rgb"].values
                values = []
                for offset in range(0, len(camera), 3):
                    x = camera[offset:offset + 3]
                    if model == "swap_rgb":
                        x = list(reversed(x))
                    for row in range(3):
                        if model == "white_balance_after":
                            y = sum(fixture.MATRIX[row][col] * x[col] for col in range(3)) * fixture.GAINS[row]
                        else:
                            y = sum((fixture.MATRIX[col][row] if model == "transpose" else fixture.MATRIX[row][col])
                                    * (x[col] * fixture.GAINS[col] * (fixture.GAINS[col] if model == "double_white_balance" else 1))
                                    for col in range(3))
                        values.append(min(1, max(0, y)) if model == "clip_signed" else y)
                fixture.set_mapped_values(result, values)
                path, _, _ = self.bundle(result)
                self.rejected(path, "AWG4 RGB")

    def test_demosaic_never_drops_a_bad_contributor_and_renormalizes(self):
        result = fixture.make_result(mapped=True)
        # At the top-middle green site, red uses RAW positions 0 and 2.
        # Position 0 is on its lower rail; dropping it would replace -.03125 by 0.
        self.assertEqual(result["demosaic"]["rgb"].values[3], -.03125)
        result["demosaic"]["rgb"].values[3] = 0
        fixture.add_mapping(result)  # downstream values agree with the wrong interpolation
        path, _, _ = self.bundle(result)
        self.rejected(path, "demosaic RGB")

    def test_log_curve_is_applied_to_mapped_rgb_without_clipping(self):
        for model in ("camera_components", "clip_linear", "clip_encoded"):
            with self.subTest(model=model):
                result = fixture.make_result(mapped=True)
                awg4 = result["awg4"]["rgb"].values
                wrong = [fixture.logc4(value) for value in result["demosaic"]["rgb"].values] if model == "camera_components" else \
                        [fixture.logc4(max(0, min(1, value))) for value in awg4] if model == "clip_linear" else \
                        [max(0, min(1, fixture.logc4(value))) for value in awg4]
                result["logc4"]["rgb"].values = wrong
                path, _, _ = self.bundle(result)
                self.rejected(path, "LogC4 RGB")

    def test_every_derived_stage_mask_is_checked_from_its_support(self):
        paths = [f"{stage}.masks.{key}" for stage in ("normalized", "demosaic", "awg4", "logc4") for key in fixture.MASKS]
        for name in paths:
            with self.subTest(path=name):
                path, result, _ = self.bundle(mapped=True)
                values = list(value_at(result, name).values)
                values[1] = not values[1]
                fixture.replace_samples(path, name, values)
                self.rejected(path, "derived")

    def test_rail_and_diagnostic_masks_have_distinct_consistency_rules(self):
        for name, index in (("rail_low", 1), ("rail_high", 1), ("usable", 1),
                            ("adc_low_clipped", 0), ("adc_high_clipped", 5)):
            with self.subTest(mask=name):
                path, result, _ = self.bundle()
                key = "normalized.masks.paths.single." + name
                values = list(value_at(result, key).values)
                values[index] = not values[index]
                fixture.replace_samples(path, key, values)
                self.rejected(path, "derived|unknown ADC")
        for name in ("adc_low_clipped", "adc_high_clipped"):
            with self.subTest(known_off_rail=name):
                result = fixture.make_result()
                masks = result["normalized"]["masks"]["paths"]["single"]
                masks["adc_clipping_known"].values = [True] * 6
                masks[name].values[1] = True
                path, _, _ = self.bundle(result)
                self.rejected(path, "diagnostics disagree")
        path, _, _ = self.bundle()
        fixture.replace_samples(path, "normalized.masks.physical_saturated", [1, 0, 0, 0, 0, 0])
        self.rejected(path, "Unknown physical saturation")

    def test_partial_adc_diagnostic_knownness_is_retained_without_becoming_usability(self):
        result = fixture.make_result()
        masks = result["normalized"]["masks"]["paths"]["single"]
        masks["adc_clipping_known"].values = [True, False, True, False, False, True]
        masks["adc_low_clipped"].values[0] = True
        masks["adc_high_clipped"].values[5] = True
        path, _, _ = self.bundle(result)
        actual = verifier.verify_bundle(path)["result"]["normalized"]["masks"]
        self.assertEqual(list(actual["paths"]["single"]["adc_clipping_known"]), [1, 0, 1, 0, 0, 1])
        self.assertEqual(list(actual["observed_usable"]), [0, 1, 1, 1, 1, 0])

    def test_source_kind_and_stage_declarations_require_corresponding_geometry(self):
        for name, value in (("source_kind", "synthetic_camera"), ("source_stage", "spatial_baseline"),
                            ("source_kind", "spatial"), ("source_kind", "structured"),
                            ("source_kind", "structured_spatial")):
            with self.subTest(field=name, value=value):
                result = fixture.make_result()
                result["normalized"][name] = value
                if name == "source_kind" and value != "synthetic_camera":
                    result["normalized"]["source_stage"] = "readout"
                path, _, _ = self.bundle(result)
                self.rejected(path, "source|geometry")

    def test_authenticity_and_transform_source_declarations_are_strict(self):
        for name, value in (("synthetic", 1), ("calibrated_alev4", 0), ("authentic_arriraw", True),
                            ("format", "ALEV4-SYNTHETIC-STRUCTURED-NOISE"), ("schema_version", 1),
                            ("wire_version", "typed-tree-v2"), ("array_order", "column-major"),
                            ("byte_order", "big-endian"), ("parameter_classification", "measured")):
            with self.subTest(manifest=name):
                path, _, metadata = self.bundle()
                metadata[name] = value
                fixture.write_metadata(path, metadata)
                self.rejected(path, before_payload=True)
        for name in fixture.TRANSFORM_SOURCE:
            with self.subTest(transform_source=name):
                path, _, metadata = self.bundle()
                metadata["transform_source"][name] = "unreviewed"
                fixture.write_metadata(path, metadata)
                self.rejected(path, "Transform source", before_payload=True)
        for name, value in (("synthetic", False), ("calibrated_alev4", True), ("authentic_arriraw", True)):
            with self.subTest(result=name):
                result = fixture.make_result()
                result[name] = value
                path, _, _ = self.bundle(result)
                self.rejected(path, "logical flag")

    def test_in_memory_binding_cannot_claim_original_source_files(self):
        for binding in ({"kind": "in_memory_observation", "files": {}}, {"kind": "in_memory_observation", "sha256": "0" * 64},
                        {"kind": "bundle_observation"}, {"kind": True}, {"kind": "original_camera"}, {}, []):
            with self.subTest(binding=binding):
                path, _, metadata = self.bundle()
                metadata["source_binding"] = binding
                fixture.write_metadata(path, metadata)
                self.rejected(path, before_payload=True)

    def test_provenance_runtime_and_expected_revision_are_checked(self):
        for group, key, value in (("provenance", "repository_head", "bad"), ("provenance", "isetcam_head", "g" * 40),
                                  ("provenance", "meaning", "Authenticated clean camera capture"),
                                  ("runtime", "name", "Python"), ("runtime", "version", ""), ("runtime", "version", 3)):
            with self.subTest(group=group, key=key):
                path, _, metadata = self.bundle()
                metadata[group][key] = value
                fixture.write_metadata(path, metadata)
                self.rejected(path, before_payload=True)
        path, _, _ = self.bundle()
        with self.assertRaises(verifier.ArtifactError):
            verifier.verify_bundle(path, expected_commit="2" * 40)

    def test_observed_dependency_heads_do_not_claim_pinned_source_acceptance(self):
        path, _, metadata = self.bundle()
        metadata["provenance"]["isetcam_head"] = "2" * 40
        metadata["provenance"]["isethdrsensor_head"] = "3" * 40
        fixture.write_metadata(path, metadata)
        checked = verifier.verify_bundle(path)
        self.assertEqual(checked["source"]["isetcam_head"], "2" * 40)
        self.assertEqual(checked["source"]["isethdrsensor_head"], "3" * 40)
        self.assertFalse(checked["input_source_authenticated"])

    def test_manifest_and_descriptor_fields_are_exact(self):
        for target in ("manifest", "payload", "transform_source", "numeric", "char", "struct", "cell"):
            for mutation in ("extra", "missing"):
                with self.subTest(target=target, mutation=mutation):
                    path, _, metadata = self.bundle()
                    node = metadata if target == "manifest" else metadata[target] if target in ("payload", "transform_source") else \
                           fixture.tree_node(metadata, {"numeric": "normalized.mosaic", "char": "format",
                                                        "struct": "profile", "cell": "operation_order"}[target])
                    if mutation == "extra":
                        node["unexpected"] = False
                    else:
                        node.pop(next(iter(node)))
                    fixture.write_metadata(path, metadata)
                    self.rejected(path, before_payload=True)

    def test_numeric_wire_shapes_offsets_and_counts_fail_before_payload_reads(self):
        mutations = [("shape", [6]), ("shape", [1, 1, 2, 3]), ("shape", [2, 3, 1]),
                     ("shape", [True, 6]), ("shape", [2.5, 3]), ("shape", [-1, 6]),
                     ("shape", [2, 50_000_001]), ("shape", [0, 100_000_001]),
                     ("offset", True), ("offset", .5), ("offset", -1), ("offset", 800_000_001),
                     ("byte_count", True), ("byte_count", 47), ("class", "single"), ("class", True),
                     ("units", True), ("kind", "numeric_array")]
        for key, value in mutations:
            with self.subTest(field=key, value=value):
                path, _, metadata = self.bundle()
                fixture.tree_node(metadata, "normalized.mosaic")[key] = value
                fixture.write_metadata(path, metadata)
                self.rejected(path, before_payload=True)
        for adjustment in (-1, 1):
            for key in ("offset", "byte_count"):
                with self.subTest(field=key, adjustment=adjustment):
                    path, _, metadata = self.bundle()
                    fixture.tree_node(metadata, "normalized.mosaic")[key] += adjustment
                    fixture.write_metadata(path, metadata)
                    self.rejected(path, "contiguous", before_payload=True)

    def test_payload_descriptor_bounds_and_total_consumption_fail_before_reads(self):
        mutations = [("name", "../data.bin"), ("name", "other.bin"), ("sha256", "A" * 64),
                     ("sha256", "0" * 63), ("byte_count", True), ("byte_count", -1),
                     ("byte_count", 800_000_001), ("sample_count", True), ("sample_count", 1.5),
                     ("sample_count", -1), ("sample_count", 100_000_001)]
        for key, value in mutations:
            with self.subTest(field=key, value=value):
                path, _, metadata = self.bundle()
                metadata["payload"][key] = value
                fixture.write_metadata(path, metadata)
                self.rejected(path, before_payload=True)
        for key in ("byte_count", "sample_count"):
            for adjustment in (-1, 1):
                with self.subTest(field=key, adjustment=adjustment):
                    path, _, metadata = self.bundle()
                    metadata["payload"][key] += adjustment
                    fixture.write_metadata(path, metadata)
                    self.rejected(path, before_payload=True)

    def test_truncated_and_trailing_payload_bytes_cannot_be_hidden_by_a_digest(self):
        for change in ("truncate", "append"):
            with self.subTest(change=change):
                path, _, metadata = self.bundle()
                payload = path / "data.bin"
                data = payload.read_bytes()
                data = data[:-1] if change == "truncate" else data + b"\0"
                payload.write_bytes(data)
                metadata["payload"]["sha256"] = hashlib.sha256(data).hexdigest()
                fixture.write_metadata(path, metadata)
                self.rejected(path)

    def test_container_depth_node_count_and_field_limits_precede_payload_reads(self):
        empty = dict(kind="char", shape=[1, 0], value="")
        deep = deepcopy(empty)
        for _ in range(33):
            deep = dict(kind="struct", fields=dict(child=deep))
        many = dict(kind="struct", fields={f"branch{i:03d}": dict(kind="struct",
                    fields={f"leaf{j:03d}": deepcopy(empty) for j in range(250)}) for i in range(40)})
        broad = dict(kind="struct", fields={f"leaf{i:03d}": deepcopy(empty) for i in range(257)})
        cell = dict(kind="cell", shape=[1, 257], items={f"i{i:06d}": deepcopy(empty) for i in range(1, 258)})
        for name, tree in (("depth", deep), ("nodes", many), ("fields", broad), ("cell", cell)):
            with self.subTest(bound=name):
                path, _, metadata = self.bundle()
                metadata["result"] = tree
                fixture.write_metadata(path, metadata)
                self.assertLess((path / "color.json").stat().st_size, verifier.MAX_JSON)
                self.rejected(path, "bound|nesting|nodes|fields", before_payload=True)

    def test_metadata_byte_bound_precedes_json_decode_and_payload_reads(self):
        path, _, _ = self.bundle()
        manifest = path / "color.json"
        original = manifest.read_bytes()
        manifest.write_bytes(original + b" " * (verifier.MAX_JSON + 1 - len(original)))
        self.rejected(path, "bound", before_payload=True)

    def test_replay_reservation_and_standalone_limit_reject_before_rgb_allocation(self):
        path, _, metadata = self.bundle(mapped=True)
        boundary = metadata["payload"]["sample_count"] + 128 * 6
        with mock.patch.object(verifier, "MAX_SAMPLES", boundary):
            self.assertTrue(verifier.verify_bundle(path)["mapped"])
        with mock.patch.object(verifier, "MAX_SAMPLES", boundary - 1):
            with mock.patch.object(verifier.reference, "bilinear_bayer") as allocate:
                self.rejected(path, "replay reservation")
                allocate.assert_not_called()
        with mock.patch.object(verifier.reference, "MAX_VALUES", 17):
            with mock.patch.object(verifier.reference, "bilinear_bayer") as allocate:
                self.rejected(path, "standalone RGB")
                allocate.assert_not_called()

    def test_cell_keys_order_and_character_wire_shapes_are_strict(self):
        for mutation in ("reverse", "gap", "extra", "rank", "column", "nontext"):
            with self.subTest(mutation=mutation):
                path, _, metadata = self.bundle()
                cell = fixture.tree_node(metadata, "operation_order")
                char = fixture.tree_node(metadata, "format")
                if mutation == "reverse":
                    cell["items"] = dict(reversed(list(cell["items"].items())))
                elif mutation == "gap":
                    cell["items"]["i000004"] = cell["items"].pop("i000003")
                elif mutation == "extra":
                    cell["items"]["i000004"] = deepcopy(cell["items"]["i000003"])
                elif mutation == "rank":
                    char["shape"] = [1, 1, len(char["value"])]
                elif mutation == "column":
                    char["shape"] = [len(char["value"]), 1]
                else:
                    char["value"] = False
                fixture.write_metadata(path, metadata)
                self.rejected(path, before_payload=True)

    def test_malformed_json_duplicate_keys_and_unsafe_numeric_tokens_reject(self):
        for content in (b"", b"{", b"[]", b"null", b"{\"format\":NaN}", b"{\"format\":Infinity}",
                        b"{\"value\":1e9999}", b"{\"value\":1e-9999}", b"{\"format\":\"\xff\"}",
                        b"{\"bad-key\":1}", b'{"value":"\\ud800"}'):
            with self.subTest(content=content):
                path, _, _ = self.bundle()
                (path / "color.json").write_bytes(content)
                self.rejected(path, before_payload=True)
        for location in ("top", "nested"):
            with self.subTest(duplicate=location):
                path, _, _ = self.bundle()
                text = (path / "color.json").read_text(encoding="utf-8")
                text = text[:-1] + ',"format":"ALEV4-SYNTHETIC-COLOR"}' if location == "top" else \
                       text.replace('"kind":"numeric"', '"kind":"numeric","kind":"numeric"', 1)
                (path / "color.json").write_text(text, encoding="utf-8")
                self.rejected(path, "Duplicate JSON", before_payload=True)

    def test_bundle_inventory_and_file_links_are_not_hidden_by_valid_metadata(self):
        for mutation in ("extra", "missing", "directory", "source", "symlink", "hardlink"):
            with self.subTest(mutation=mutation):
                path, _, _ = self.bundle()
                data = path / "data.bin"
                if mutation == "extra":
                    (path / "unexpected").write_bytes(b"x")
                elif mutation == "missing":
                    data.unlink()
                elif mutation == "directory":
                    data.unlink()
                    data.mkdir()
                elif mutation == "source":
                    (path / "source").mkdir()
                else:
                    other = self.root / f"other_{self.serial}.bin"
                    data.rename(other)
                    try:
                        data.symlink_to(other) if mutation == "symlink" else os.link(other, data)
                    except (OSError, NotImplementedError) as error:
                        self.skipTest("Filesystem does not provide this link operation: " + str(error))
                self.rejected(path)

    def test_file_identity_and_inventory_are_rechecked_after_replay(self):
        for mutation in ("rewrite", "replace", "extra"):
            with self.subTest(mutation=mutation):
                path, _, _ = self.bundle()
                original = verifier.validate_result

                def mutate_after_validation(result):
                    checked = original(result)
                    data = path / "data.bin"
                    if mutation == "rewrite":
                        data.write_bytes(data.read_bytes())
                    elif mutation == "replace":
                        replacement = self.root / f"replacement_{self.serial}.bin"
                        replacement.write_bytes(data.read_bytes())
                        replacement.replace(data)
                    else:
                        (path / "unexpected").write_bytes(b"x")
                    return checked

                with mock.patch.object(verifier, "validate_result", side_effect=mutate_after_validation):
                    self.rejected(path, "changed during semantic validation")

    def test_bundle_cli_runs_without_native_tools_and_does_not_claim_acceptance(self):
        path, _, _ = self.bundle(mapped=True)
        process = subprocess.run([sys.executable, str(SCRIPTS / "verify_phase5_artifacts.py"), "--bundle", str(path)],
                                 cwd=self.root, env={**os.environ, "PATH": ""}, capture_output=True, text=True, timeout=30)
        self.assertEqual(process.returncode, 0, process.stderr)
        report = json.loads(process.stdout)
        self.assertEqual(report["scope"], "one_color_bundle")
        self.assertEqual(report["status"], "passed")
        self.assertTrue(report["mapped"])
        self.assertFalse(report["complete_phase_acceptance"])
        self.assertFalse(report["input_source_authenticated"])
        self.assertFalse(report["calibrated_alev4"])


if __name__ == "__main__":
    unittest.main()

"""Independent small source-binding fixtures; never native execution evidence.

The earlier artificial source writers retain their own handwritten physics.
The color fixture below independently applies the documented scalar projection
and fixed bilinear supports. It never calls a production color implementation
or the verifier to manufacture expected bytes. Native producer integration is
recorded separately in the agent report.
"""
from copy import deepcopy
import hashlib
import importlib.util
import json
import math
import os
from pathlib import Path
import shutil
import struct
import tempfile
import unittest
from unittest import mock

import phase3_fixture_support as spatial
import phase4_fixture_support as structured


SCRIPTS = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("phase5_source_verifier", SCRIPTS / "verify_phase5_artifacts.py")
verifier = importlib.util.module_from_spec(spec)
spec.loader.exec_module(verifier)
Numeric, Cells = structured.Numeric, structured.Cells
numbers, vector, cell_row = structured.numbers, structured.vector, structured.cell_row
FORMAT = "ALEV4-SYNTHETIC-COLOR"
FORMATS = {"single": "ALEV4-SYNTHETIC-RAW", "dual": "ALEV4-SYNTHETIC-DUAL-GAIN",
           "spatial": "ALEV4-SYNTHETIC-SPATIAL", "structured": structured.FORMAT}
TRANSFORM_SOURCE = dict(specification_date="2025-01-23",
    pdf_sha256="b8f9f86d12fd756ab1e852be4ad5b027648979b914225bfa63455144cc95baec",
    transcription_sha256="dba5bfc757fd871d5e68133b6fce75002f83c6d5d7c70d1864bda4ccd654f0c4")
MASKS = ("observed_usable", "reconstruction_known", "reconstruction_valid")


def plain(value):
    if isinstance(value, Numeric):
        values = [bool(item) if value.class_name == "logical" else item for item in value.values]
        if not values:
            return []
        if value.shape == (1, 1):
            return values[0]
        if len(value.shape) == 2:
            height, width = value.shape
            return values if height == 1 or width == 1 else [values[r * width:(r + 1) * width] for r in range(height)]
        raise ValueError("The fixture only flattens configuration/geometry")
    if isinstance(value, Cells):
        return [plain(item) for item in value.items]
    if isinstance(value, dict):
        return {name: plain(item) for name, item in value.items()}
    return value


def typed_configuration(value, mode):
    cfg = deepcopy(value)
    sensor = cfg if mode == "single" else cfg["sensor"]
    sensor["image_size"] = vector(sensor["image_size"])
    for key in ("wavelength_nm", "bin_width_nm"):
        data = sensor[key] if isinstance(sensor[key], list) else [sensor[key]]
        sensor[key] = numbers(data, (len(data), 1))
    qe = sensor["qe"]
    if not isinstance(qe[0], list):
        qe = [qe]
    sensor["qe"] = numbers([item for row in qe for item in row], (len(qe), 3))
    return cfg


def typed_geometry(value):
    value = deepcopy(value)
    for key in ("full_grid_size", "active_roi", "origin_xy_m"):
        value[key] = vector(value[key])
    value["parameter_sources"] = cell_row(list(value["parameter_sources"].values()))
    return value


def merge_electrons(high, low, cfg):
    hp, lp = cfg["high_gain"], cfg["low_gain"]
    h = (high - hp["black_level_dn"]) / hp["gain_dn_per_e"]
    l = (low - lp["black_level_dn"]) / lp["gain_dn_per_e"]
    t = min(1, max(0, (l - cfg["merge"]["start_e"]) / (cfg["merge"]["end_e"] - cfg["merge"]["start_e"])))
    weight = 1 - 3 * t * t + 2 * t * t * t
    if high in (0, 2**hp["adc_bits"] - 1):
        weight = 0
    elif low in (0, 2**lp["adc_bits"] - 1):
        weight = 1
    return weight * h + (1 - weight) * l


def color_fixture(cfg, raw, *, mode="single", kind="direct", geometry=None, physical=None, clipping=None):
    """Small independent scalar fixture retaining native types and C order."""
    p = plain(cfg)
    sensor = p if mode == "single" else p["sensor"]
    height, width = sensor["image_size"]
    dimensions = (height, width)
    count = height * width
    profile = dict(schema_version="1.0", reference_e=64, mapping=numbers([], (0, 0)),
        demosaic_method="bilinear", boundary_policy="reflect_about_sample_centers", parameter_classification="assumed")
    path_masks, observed = {}, {}
    for name, codes in raw.items():
        path = sensor if mode == "single" else p[name]
        maximum = 2**path["adc_bits"] - 1
        masks = dict(rail_low=[code == 0 for code in codes], rail_high=[code == maximum for code in codes],
                     usable=[0 < code < maximum for code in codes], adc_clipping_known=[clipping is not None] * count,
                     adc_low_clipped=clipping[name][0] if clipping else [False] * count,
                     adc_high_clipped=clipping[name][1] if clipping else [False] * count)
        path_masks[name] = {key: numbers(values, dimensions, "logical") for key, values in masks.items()}
        path_observed = dict(raw_dn=numbers(codes, dimensions, "uint16"))
        if mode == "single":
            observed = path_observed
        else:
            observed[name] = path_observed
    usable = [any(path_masks[name]["usable"].values[i] for name in raw) for i in range(count)]
    known = [physical is not None] * count
    saturated = physical if physical is not None else [False] * count
    state = dict(observed_usable=usable, physical_saturation_known=known, physical_saturated=saturated,
                 reconstruction_known=[not u or k for u, k in zip(usable, known)],
                 reconstruction_valid=[u and k and not s for u, k, s in zip(usable, known, saturated)])
    mask_values = {key: numbers(values, dimensions, "logical") for key, values in state.items()}
    mask_values["paths"] = path_masks
    if mode == "single":
        electrons = [(code - sensor["black_level_dn"]) / sensor["gain_dn_per_e"] for code in raw["single"]]
    else:
        electrons = [merge_electrons(h, l, p) for h, l in zip(raw["high_gain"], raw["low_gain"])]
    mosaic = [value / 64 for value in electrons]
    normalized = dict(schema_version="1.0", stage="raw_normalized", domain="camera_linear_bayer", units="relative",
        electrons=numbers(electrons, dimensions), mosaic=numbers(mosaic, dimensions), reference_e=64,
        image_size=vector([height, width]), cfa_pattern=sensor["cfa_pattern"], configuration=deepcopy(cfg),
        readout_mode=mode, geometry=numbers([], (0, 0)) if geometry is None else deepcopy(geometry),
        source_kind=kind, source_stage="direct" if kind == "direct" else "readout", observed=observed,
        masks=mask_values, synthetic=True, calibrated_alev4=False)

    def channel(row, col):
        return sensor["cfa_pattern"][2 * (row % 2) + col % 2]

    def reflect(index, extent):
        return -index if index < 0 else 2 * extent - 2 - index if index >= extent else index

    rgb, rgb_masks = [], {key: [] for key in MASKS}
    for row in range(height):
        for col in range(width):
            own = channel(row, col)
            for target in "RGB":
                if own == target:
                    offsets = [(0, 0)]
                elif own in "RB":
                    offsets = [(-1, 0), (1, 0), (0, -1), (0, 1)] if target == "G" else \
                              [(-1, -1), (-1, 1), (1, -1), (1, 1)]
                elif channel(row, col + 1) == target:
                    offsets = [(0, -1), (0, 1)]
                else:
                    offsets = [(-1, 0), (1, 0)]
                indexes = [reflect(row + dy, height) * width + reflect(col + dx, width) for dy, dx in offsets]
                rgb.append(sum(mosaic[i] for i in indexes) / len(indexes))
                rgb_masks["observed_usable"].append(all(state["observed_usable"][i] for i in indexes))
                rgb_masks["reconstruction_valid"].append(all(state["reconstruction_valid"][i] for i in indexes))
                rgb_masks["reconstruction_known"].append(
                    any(state["reconstruction_known"][i] and not state["reconstruction_valid"][i] for i in indexes)
                    or all(state["reconstruction_known"][i] for i in indexes))
    demosaic = dict(schema_version="1.0", stage="demosaic", domain="camera_rgb_linear", units="relative",
        channel_order="RGB", method="bilinear", boundary_policy="reflect_about_sample_centers", support_radius_pixels=1,
        rgb=numbers(rgb, (*dimensions, 3)), masks={key: numbers(values, (*dimensions, 3), "logical")
                                                for key, values in rgb_masks.items()})
    return dict(format=FORMAT, schema_version="1.0", result_kind="sensor_development", profile=profile,
        normalized=normalized, demosaic=demosaic, awg4=numbers([], (0, 0)), logc4=numbers([], (0, 0)),
        operation_order=cell_row(["observed_raw_reconstruction", "explicit_reference_normalization", "bilinear_demosaic"]),
        parameter_classification="assumed", synthetic=True, calibrated_alev4=False, authentic_arriraw=False)


def write_color(directory, result, binding):
    # The existing test encoder has a runtime-dependent char extent. Its
    # temporary runtime leaf has no numeric payload and is removed from tree.
    tree, data, count = structured.encode_result(dict(result, runtime=structured.ENGINE))
    del tree["fields"]["runtime"]

    def units(node, path):
        if node["kind"] in ("struct", "cell"):
            for key, child in node["fields" if node["kind"] == "struct" else "items"].items():
                units(child, path + "." + key)
        elif node["kind"] == "numeric":
            if path.endswith(".reference_e"):
                node["units"] = "electrons relative^-1"
            elif path in ("result.normalized.mosaic", "result.demosaic.rgb", "result.awg4.rgb"):
                node["units"] = "relative"
            elif path.endswith(".support_radius_pixels"):
                node["units"] = "index/count"
    units(tree, "result")
    meta = dict(format=FORMAT, schema_version="1.0", wire_version="typed-tree-v1", byte_order="little-endian",
        array_order="row-major", synthetic=True, calibrated_alev4=False, authentic_arriraw=False,
        parameter_classification="assumed", provenance=deepcopy(structured.SOURCE), runtime=deepcopy(structured.ENGINE),
        transform_source=deepcopy(TRANSFORM_SOURCE), source_binding=deepcopy(binding),
        payload=dict(name="data.bin", byte_count=len(data), sample_count=count, sha256=hashlib.sha256(data).hexdigest()),
        result=tree)
    (directory / "data.bin").write_bytes(data)
    structured.write_json(directory / "color.json", meta)
    return meta


def binding_for(directory, kind, stem="frame"):
    records = {}
    for i, path in enumerate(sorted((directory / "source").iterdir()), 1):
        data = path.read_bytes()
        records[f"i{i:06d}"] = dict(name="source/" + path.name, byte_count=len(data), sha256=hashlib.sha256(data).hexdigest())
    return dict(kind="bundle_observation", source_kind=kind, format=FORMATS[kind], schema_version="1.0",
        configuration_policy="exact_source_binary64", entrypoint="source/" + stem if kind in ("single", "dual") else "source",
        files=records)


def make_fixture(directory, kind, *, mode="single", spatial_structured=False, sensor_changes=None):
    directory.mkdir()
    root = directory / "source"
    root.mkdir()
    geometry, physical, clipping = None, None, None
    selected_kind = "direct"
    if kind in ("single", "dual"):
        mode = kind
        sensor = spatial.small_sensor(image=(2, 3), pattern="RGGB")
        sensor.update(sensor_changes or {})
        cfg = sensor if mode == "single" else spatial.dual_config(sensor)
        common = dict(schema_version="1.0", synthetic=True, authentic_arriraw=False,
            exposure_s=.5, seed=3, runtime=deepcopy(structured.ENGINE), provenance=deepcopy(structured.SOURCE),
            byte_order="little-endian")
        if mode == "single":
            raw = {"single": [0, 1, 5, 14, 63, 255]}
            (root / "frame.raw").write_bytes(struct.pack("<6H", *raw["single"]))
            meta = dict(common, format=FORMATS[kind], calibrated=False, description="Artificial unit test source",
                height=2, width=3, byte_count=12, sample_type="uint16", layout="row-major", units="DN",
                cfa_pattern=sensor["cfa_pattern"], cfa_origin=[1, 1], sensor=cfg,
                algorithm_version="phase1-baseline-v1", sampler_version="Poisson-Knuth-PTRS-v1")
        else:
            data = spatial._readout_arrays([0, 3, 11, 18, 38, 60], cfg, mode)
            raw, physical, clipping = from_flags(data)
            names = dict(high_raw="frame.high.raw", low_raw="frame.low.raw", merged_electrons="frame.merged.f64", flags="frame.flags.u8")
            for key, values in data.items():
                code = "H" if key.endswith("raw") else "d" if key == "merged_electrons" else "B"
                (root / names[key]).write_bytes(struct.pack("<6" + code, *values))
            meta = dict(common, format=FORMATS[kind], calibrated_alev4=False, algorithm_version="phase2-dual-gain-v1",
                configuration=cfg, image_size=[2, 3], input_units=spatial.DENSITY, array_order="row-major",
                cfa_origin="top-left (1,1)", files=names,
                units=dict(high_raw="DN", low_raw="DN", merged_electrons="electrons", flags="bitmask"))
        structured.write_json(root / "frame.json", meta)
        cfg = typed_configuration(cfg, mode)
    elif kind == "spatial":
        # Pixel-aligned two-plane input and a one-based crop with BGGR parity.
        root.rmdir()
        sensor = spatial.small_sensor(image=(2, 3), pattern="BGGR")
        cfg = sensor if mode == "single" else spatial.dual_config(sensor)
        geom = spatial.geometry(full=(3, 4), roi=(2, 2, 2, 3))
        grid = spatial.grid([1, 2, 3, 4], [1, 2, 3])
        density = [1, 2, 3, 4, 5, 6, 2, 4, 6, 8, 10, 12]
        expected = [1.875, 2.75, 5.625, 5.5, 4.375, 8.25]
        spatial.write_bundle(root, mode=mode, stage="post_optics", configuration=cfg, geom=geom,
            input_grid=grid, optical_grid=grid, incident=density, optical=density, sampled=density, expected=expected)
        data = spatial._readout_arrays(expected, cfg, mode)
        if mode == "single":
            raw = {"single": data["raw"]}
        else:
            raw, physical, clipping = from_flags(data)
        geometry, cfg, selected_kind = typed_geometry(geom), typed_configuration(cfg, mode), "spatial"
    else:
        original = structured.make_spatial_result(mode) if spatial_structured else structured.make_result(mode)
        structured.write_bundle(root, original)
        cfg, geometry, readout = original["configuration"], original["geometry"], original["readout"]
        raw, clipping = {}, {}
        for path in (("single",) if mode == "single" else ("high_gain", "low_gain")):
            item = readout if mode == "single" else readout[path]
            raw[path] = item["raw_dn"].values
            clipping[path] = (item["adc_low_clipped"].values, item["adc_high_clipped"].values)
        physical = readout["full_well_saturated"].values
        selected_kind = "structured_spatial" if spatial_structured else "structured"
    result = color_fixture(cfg, raw, mode=mode, kind=selected_kind, geometry=geometry, physical=physical, clipping=clipping)
    return result, write_color(directory, result, binding_for(directory, kind))


def from_flags(data):
    raw = {"high_gain": data["high_raw"], "low_gain": data["low_raw"]}
    physical = [bool(flag & 1) for flag in data["flags"]]
    clipping = {path: ([bool(flag & low) for flag in data["flags"]], [bool(flag & high) for flag in data["flags"]])
                for path, low, high in (("high_gain", 2, 4), ("low_gain", 8, 16))}
    return raw, physical, clipping


def repair_source_hashes(directory):
    path = directory / "color.json"
    meta = json.loads(path.read_text())
    for record in meta["source_binding"]["files"].values():
        content = (directory / record["name"]).read_bytes()
        record.update(byte_count=len(content), sha256=hashlib.sha256(content).hexdigest())
    structured.write_json(path, meta)
    return meta


class SourceBindingTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.serial = 0

    def fixture(self, kind="single", **kwargs):
        self.serial += 1
        path = self.root / f"bundle_{self.serial}"
        result, metadata = make_fixture(path, kind, **kwargs)
        return path, result, metadata

    def test_all_source_kinds_and_both_envelope_modes(self):
        cases = [("single", {}), ("dual", {}), ("spatial", {}), ("spatial", {"mode": "dual"}),
                 ("structured", {}), ("structured", {"mode": "dual"}),
                 ("structured", {"spatial_structured": True}),
                 ("structured", {"mode": "dual", "spatial_structured": True})]
        for kind, options in cases:
            with self.subTest(kind=kind, options=options):
                path, result, meta = self.fixture(kind, **options)
                decoded = verifier.verify_bundle(path, expected_commit="1" * 40)
                self.assertTrue(decoded["source_binding_checked"])
                self.assertTrue(decoded["deterministic_arithmetic_checked"])
                self.assertFalse(decoded["input_source_authenticated"])
                self.assertFalse(decoded["random_stream_reproduced"])
                self.assertEqual(decoded["source_kind"], result["normalized"]["source_kind"])
                self.assertEqual(len(decoded["files"]), len(meta["source_binding"]["files"]) + 2)

    def test_in_memory_behavior_and_complete_acceptance_stay_distinct(self):
        path, result, _ = self.fixture()
        shutil.rmtree(path / "source")
        write_color(path, result, {"kind": "in_memory_observation"})
        decoded = verifier.verify_bundle(path)
        self.assertFalse(decoded["source_binding_checked"])
        self.assertEqual(decoded["source_files"], [])
        self.assertEqual(len(decoded["files"]), 2)
        with self.assertRaisesRegex(verifier.ArtifactError, "Missing/unreadable artifact directory"):
            verifier.verify_outputs(path)
        (path / "source").mkdir()
        with self.assertRaisesRegex(verifier.ArtifactError, "inventory disagrees"):
            verifier.verify_bundle(path)

    def test_hash_checks_actual_bytes(self):
        path, _, _ = self.fixture()
        raw = path / "source" / "frame.raw"
        content = bytearray(raw.read_bytes())
        content[2] += 1
        raw.write_bytes(content)
        with self.assertRaisesRegex(verifier.ArtifactError, "SHA-256"):
            verifier.verify_bundle(path)

    def test_repaired_hash_does_not_conceal_changed_raw(self):
        path, _, _ = self.fixture()
        raw = path / "source" / "frame.raw"
        raw.write_bytes(struct.pack("<6H", 0, 2, 5, 14, 63, 255))
        repair_source_hashes(path)
        with self.assertRaisesRegex(verifier.ArtifactError, "source single RAW"):
            verifier.verify_bundle(path)

    def test_source_configuration_is_exact_even_for_unused_spectral_parameters(self):
        for field in ("qe", "gain_dn_per_e", "read_noise_e"):
            with self.subTest(field=field):
                path, _, _ = self.fixture()
                source = path / "source" / "frame.json"
                meta = json.loads(source.read_text())
                if field == "qe":
                    meta["sensor"][field][0][0] = math.nextafter(meta["sensor"][field][0][0], math.inf)
                else:
                    meta["sensor"][field] = math.nextafter(meta["sensor"][field], math.inf)
                structured.write_json(source, meta)
                repair_source_hashes(path)
                with self.assertRaisesRegex(verifier.ArtifactError, "exact source binary64"):
                    verifier.verify_bundle(path)

    def test_decimal_tokens_and_signed_integer_zero_keep_exact_binary64(self):
        path, result, meta = self.fixture(sensor_changes={"read_noise_e": -0.0, "gain_dn_per_e": .1})
        source = path / "source" / "frame.json"
        source.write_text(source.read_text().replace('"read_noise_e":-0.0', '"read_noise_e":-0'))
        repair_source_hashes(path)
        decoded = verifier.verify_bundle(path)
        cfg = decoded["configuration"]
        self.assertEqual(cfg["gain_dn_per_e"].hex(), float("0.1").hex())
        self.assertEqual(math.copysign(1, cfg["read_noise_e"]), -1)
        result["normalized"]["configuration"]["read_noise_e"] = 0.0
        write_color(path, result, repair_source_hashes(path)["source_binding"])
        with self.assertRaisesRegex(verifier.ArtifactError, "exact source binary64"):
            verifier.verify_bundle(path)

    def test_direct_single_bin_qe_shapes_preserve_source_bytes_and_binary64(self):
        for kind in ("single", "dual"):
            for values in ([1, .5, .25], [.1, math.nextafter(.5, math.inf), -0.0]):
                shapes = {"vector": values, "row": [values], "column": [[value] for value in values]}
                for name, qe in shapes.items():
                    for wavelength in (550, [550]):
                        with self.subTest(kind=kind, values=values, shape=name, wavelength=wavelength):
                            path, _, meta = self.fixture(kind, sensor_changes={
                                "wavelength_nm": wavelength, "bin_width_nm": 10, "qe": values})
                            source = path / "source" / "frame.json"
                            original = json.loads(source.read_text())
                            sensor = original["sensor"] if kind == "single" else original["configuration"]["sensor"]
                            sensor["qe"] = qe
                            structured.write_json(source, original)
                            repair_source_hashes(path)
                            before = {item.name: item.read_bytes() for item in (path / "source").iterdir()}
                            decoded = verifier.verify_bundle(path)
                            self.assertTrue(decoded["source_binding_checked"])
                            self.assertEqual(decoded["sensor"]["qe"], [values])
                            self.assertEqual(struct.pack("<3d", *decoded["sensor"]["qe"][0]),
                                             struct.pack("<3d", *values))
                            self.assertEqual(before, {item.name: item.read_bytes()
                                                      for item in (path / "source").iterdir()})
                            parsed = verifier._source_json(source)
                            parsed_before = deepcopy(parsed)
                            verifier._direct_source({"root": source.parent, "json": {source.name: parsed}},
                                                    meta["source_binding"])
                            self.assertEqual(parsed, parsed_before)

    def test_direct_column_qe_still_binds_exact_values_and_spectral_shape(self):
        for kind in ("single", "dual"):
            for mutation in ("one_ulp", "zero_sign", "multiple_bins"):
                with self.subTest(kind=kind, mutation=mutation):
                    changes = {"wavelength_nm": 550, "bin_width_nm": 10, "qe": [.1, .5, -0.0]}
                    if mutation == "multiple_bins":
                        changes = {"wavelength_nm": [450, 550, 650], "bin_width_nm": [10, 10, 10],
                                   "qe": [[.1, .5, -0.0]] * 3}
                    path, _, _ = self.fixture(kind, sensor_changes=changes)
                    source = path / "source" / "frame.json"
                    original = json.loads(source.read_text())
                    sensor = original["sensor"] if kind == "single" else original["configuration"]["sensor"]
                    sensor["qe"] = [[.1], [.5], [-0.0]]
                    if mutation == "one_ulp":
                        sensor["qe"][0][0] = math.nextafter(.1, math.inf)
                    elif mutation == "zero_sign":
                        sensor["qe"][2][0] = 0.0
                    structured.write_json(source, original)
                    repair_source_hashes(path)
                    message = "QE .*RGB columns" if mutation == "multiple_bins" else "exact source binary64"
                    with self.assertRaisesRegex(verifier.ArtifactError, message):
                        verifier.verify_bundle(path)

    def test_ignored_source_values_obey_native_recursive_json_grammar(self):
        invalid = {"nul": "a\0b", "high_surrogate": "\ud800", "low_surrogate": "\udfff",
            "bad_surrogate_pair": "\ud800a", "reversed_surrogates": "\udc00\ud800",
            "separated_surrogates": "\ud800x\udc00", "null": None, "text_array": ["x"],
            "boolean_array": [True, False], "mixed_boolean_array": [1, False],
            "object_array": [{"value": 1}], "null_array": [None], "empty_row": [[]],
            "empty_rows": [[], []], "ragged_matrix": [[1], [2, 3]], "mixed_array": [1, [2]],
            "cube": [[[1]]]}
        for kind in ("single", "dual"):
            for name, value in invalid.items():
                for nested in (False, True):
                    with self.subTest(kind=kind, value=name, nested=nested):
                        path, _, _ = self.fixture(kind)
                        source = path / "source" / "frame.json"
                        original = json.loads(source.read_text())
                        original["description"] = {"nested": value} if nested else value
                        source.write_text(json.dumps(original, ensure_ascii=True, separators=(",", ":")),
                                          encoding="utf-8")
                        repair_source_hashes(path)
                        with mock.patch.object(verifier, "_source_projection") as projection:
                            with self.assertRaises(verifier.ArtifactError):
                                verifier.verify_bundle(path)
                            projection.assert_not_called()

    def test_ignored_source_values_accept_all_native_json_kinds(self):
        valid = {"empty_text": "", "whitespace": " \t\n", "escapes": "\x01\b\f\n\r\t\x1f",
            "unicode": "éλ😀", "literal_escapes": r"\u0000 \ud800", "number": .1, "signed_zero": -0.0,
            "true": True, "false": False, "object": {},
            "nested_object": {"text": "λ😀", "flag": True, "numbers": [[1, .5], [.25, -0.0]], "empty": []},
            "empty_array": [], "vector": [1, .5, -0.0], "singleton_vector": [1], "singleton_matrix": [[1]],
            "row_matrix": [[1, .5, .25]], "column_matrix": [[1], [.5], [.25]],
            "matrix": [[1, 2], [3, 4]], "long_vector": list(range(257))}
        for kind in ("single", "dual"):
            for name, value in valid.items():
                for escaped in (False, True):
                    with self.subTest(kind=kind, value=name, escaped=escaped):
                        path, _, _ = self.fixture(kind)
                        source = path / "source" / "frame.json"
                        original = json.loads(source.read_text())
                        original["description"] = {"nested": value}
                        source.write_text(json.dumps(original, ensure_ascii=escaped, separators=(",", ":")),
                                          encoding="utf-8")
                        repair_source_hashes(path)
                        before = source.read_bytes()
                        self.assertTrue(verifier.verify_bundle(path)["source_binding_checked"])
                        self.assertEqual(source.read_bytes(), before)

    def test_source_knownness_is_not_inferred_from_noiseless_expectations(self):
        for kind in ("single", "spatial"):
            with self.subTest(kind=kind):
                path, _, _ = self.fixture(kind)
                result = verifier.verify_bundle(path)["result"]["normalized"]
                self.assertEqual(list(result["masks"]["physical_saturation_known"]), [0] * 6)
                self.assertEqual(list(result["masks"]["paths"]["single"]["adc_clipping_known"]), [0] * 6)

    def test_repaired_valid_source_flags_cannot_change_color_diagnostics(self):
        for change in ("physical", "adc"):
            with self.subTest(change=change):
                path, _, _ = self.fixture("dual")
                flags = path / "source" / "frame.flags.u8"
                data = bytearray(flags.read_bytes())
                if change == "physical":
                    data[1] ^= 1 | 128
                else:
                    data[4] ^= 4  # high RAW is already on its upper rail
                flags.write_bytes(data)
                repair_source_hashes(path)
                with self.assertRaisesRegex(verifier.ArtifactError, "source .*saturation|source .*adc_high"):
                    verifier.verify_bundle(path)

    def test_repaired_spatial_geometry_is_bound_to_the_color_crop(self):
        path, _, _ = self.fixture("spatial")
        source = path / "source" / "spatial.json"
        meta = json.loads(source.read_text())
        meta["geometry"]["origin_xy_m"][0] += .25
        for key in ("input_grid", "optical_grid"):
            meta[key]["x_edges_m"] = [value + .25 for value in meta[key]["x_edges_m"]]
        structured.write_json(source, meta)
        repair_source_hashes(path)
        with self.assertRaisesRegex(verifier.ArtifactError, "source geometry"):
            verifier.verify_bundle(path)

    def test_repaired_structured_hidden_physics_still_requires_complete_original_semantics(self):
        for leaf in ("readout.raw_dn", "baseline_expected_electrons"):
            with self.subTest(leaf=leaf):
                path, _, _ = self.fixture("structured")
                original = structured.make_result()
                source = original
                for part in leaf.split("."):
                    source = source[part]
                values = list(source.values)
                values[1] += 1
                structured.replace_samples(path / "source", leaf, values)
                repair_source_hashes(path)
                with self.assertRaises(verifier.ArtifactError):
                    verifier.verify_bundle(path)

    def test_consistent_source_and_color_changes_do_not_claim_authenticity(self):
        path, result, _ = self.fixture()
        source = path / "source" / "frame.json"
        meta = json.loads(source.read_text())
        value = math.nextafter(meta["sensor"]["qe"][0][0], math.inf)
        meta["sensor"]["qe"][0][0] = value
        structured.write_json(source, meta)
        result["normalized"]["configuration"]["qe"].values[0] = value
        write_color(path, result, repair_source_hashes(path)["source_binding"])
        decoded = verifier.verify_bundle(path)
        self.assertTrue(decoded["source_binding_checked"])
        self.assertFalse(decoded["input_source_authenticated"])

    def test_empty_original_revision_observations_are_allowed(self):
        for kind in ("single", "dual"):
            with self.subTest(kind=kind):
                path, _, _ = self.fixture(kind)
                source = path / "source" / "frame.json"
                meta = json.loads(source.read_text())
                for key in ("repository_head", "isetcam_head", "isethdrsensor_head"):
                    meta["provenance"][key] = ""
                structured.write_json(source, meta)
                repair_source_hashes(path)
                self.assertTrue(verifier.verify_bundle(path)["source_binding_checked"])

    def test_binding_fields_identity_and_policy_are_strict(self):
        mutations = [lambda b: b.update(unexpected=True), lambda b: b.pop("configuration_policy"),
            lambda b: b.update(configuration_policy="legacy_jsondecode"), lambda b: b.update(source_kind="unknown"),
            lambda b: b.update(format=FORMATS["dual"]), lambda b: b.update(schema_version=1),
            lambda b: b["files"]["i000001"].update(extra=0), lambda b: b["files"]["i000001"].pop("sha256")]
        for index, change in enumerate(mutations):
            with self.subTest(index=index):
                path, _, meta = self.fixture()
                change(meta["source_binding"])
                structured.write_json(path / "color.json", meta)
                with self.assertRaises(verifier.ArtifactError):
                    verifier.verify_bundle(path)

    def test_descriptor_bounds_and_order_reject_before_source_hashing(self):
        mutations = [lambda b: b["files"]["i000001"].update(byte_count=True),
            lambda b: b["files"]["i000001"].update(byte_count=-1),
            lambda b: b["files"]["i000001"].update(byte_count=2_000_001),
            lambda b: b["files"]["i000002"].update(byte_count=800_000_001),
            lambda b: b["files"]["i000002"].update(byte_count=800_000_000),
            lambda b: b["files"]["i000001"].update(sha256="A" * 64),
            lambda b: b.update(files=dict(reversed(list(b["files"].items())))),
            lambda b: b["files"].update(i000003=deepcopy(b["files"]["i000001"])),
            lambda b: b.update(files={"i000001": b["files"]["i000001"]})]
        for index, change in enumerate(mutations):
            with self.subTest(index=index):
                path, _, meta = self.fixture()
                change(meta["source_binding"])
                structured.write_json(path / "color.json", meta)
                with mock.patch.object(verifier, "_source_digest") as digest:
                    with self.assertRaises(verifier.ArtifactError):
                        verifier.verify_bundle(path)
                    digest.assert_not_called()

    def test_paths_entrypoint_and_names_reject_aliases(self):
        for value in ("source/../frame.json", "source/sub/frame.json", "source\\frame.json", "source/:frame.json",
                      "source/./frame.json", "source/\x00frame.json", "source/" + "a" * 256):
            with self.subTest(name=value):
                path, _, meta = self.fixture()
                meta["source_binding"]["files"]["i000001"]["name"] = value
                structured.write_json(path / "color.json", meta)
                with self.assertRaises(verifier.ArtifactError):
                    verifier.verify_bundle(path)
        for entrypoint in ("source/../frame", "source/./frame", "source/other", "source", "/source/frame"):
            with self.subTest(entrypoint=entrypoint):
                path, _, meta = self.fixture()
                meta["source_binding"]["entrypoint"] = entrypoint
                structured.write_json(path / "color.json", meta)
                with self.assertRaises(verifier.ArtifactError):
                    verifier.verify_bundle(path)

    def test_source_inventory_missing_extra_directory_and_link_controls(self):
        for mutation in ("missing", "extra", "directory", "symlink", "hardlink", "source_symlink"):
            with self.subTest(mutation=mutation):
                path, _, _ = self.fixture()
                raw = path / "source" / "frame.raw"
                if mutation == "missing":
                    raw.unlink()
                elif mutation == "extra":
                    (path / "source" / "foreign").write_bytes(b"unbound")
                elif mutation == "directory":
                    raw.unlink()
                    raw.mkdir()
                elif mutation in ("symlink", "hardlink"):
                    other = self.root / f"other_{self.serial}.raw"
                    raw.rename(other)
                    raw.symlink_to(other) if mutation == "symlink" else os.link(other, raw)
                else:
                    other = self.root / f"other_source_{self.serial}"
                    (path / "source").rename(other)
                    (path / "source").symlink_to(other, target_is_directory=True)
                with self.assertRaises(verifier.ArtifactError):
                    verifier.verify_bundle(path)

    def test_duplicate_original_json_keys_reject_even_after_rehash(self):
        path, _, _ = self.fixture()
        source = path / "source" / "frame.json"
        source.write_text(source.read_text()[:-1] + ',"seed":3}')
        repair_source_hashes(path)
        with self.assertRaisesRegex(verifier.ArtifactError, "Duplicate JSON"):
            verifier.verify_bundle(path)

    def test_source_original_manifest_payload_association_is_validated(self):
        path, _, _ = self.fixture("dual")
        source = path / "source" / "frame.json"
        meta = json.loads(source.read_text())
        meta["files"]["high_raw"] = "frame.low.raw"
        structured.write_json(source, meta)
        repair_source_hashes(path)
        with self.assertRaisesRegex(verifier.ArtifactError, "basename association"):
            verifier.verify_bundle(path)

    def test_final_source_identity_and_inventory_are_rechecked(self):
        for mutation in ("replace", "rewrite", "extra"):
            with self.subTest(mutation=mutation):
                path, _, _ = self.fixture()
                original = verifier.verify_source_binding

                def change_after_validation(*args):
                    original(*args)
                    source = path / "source" / "frame.raw"
                    if mutation == "extra":
                        (path / "source" / "new_file").write_bytes(b"x")
                    elif mutation == "rewrite":
                        source.write_bytes(source.read_bytes())
                    else:
                        replacement = self.root / f"replacement_{self.serial}.raw"
                        replacement.write_bytes(source.read_bytes())
                        replacement.replace(source)

                with mock.patch.object(verifier, "verify_source_binding", side_effect=change_after_validation):
                    with self.assertRaisesRegex(verifier.ArtifactError, "Source inventory, identities or bytes"):
                        verifier.verify_bundle(path)


if __name__ == "__main__":
    unittest.main()

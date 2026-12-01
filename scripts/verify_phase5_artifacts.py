#!/usr/bin/env python3
"""Independently decode and replay Phase 5 synthetic color bundles.

Only the Python standard library is used. ``verify_bundle(directory)`` reads
the actual typed-tree-v1 bytes and reconstructs normalization, observed dual
merge, Bayer interpolation, contributor masks, white balance, the explicit
camera matrix and LogC4 through the separately implemented phase5_reference
oracle. It never invokes MATLAB/Octave or treats retained stage arrays as
inputs to their own validation. Shapes, native classes, labels and masks are
exact. Floating replay comparisons allow only a small operation-scaled
binary64 discrepancy, with exact signed zeros and no absolute tolerance floor.

Optional source bindings validate unchanged original single, dual, spatial or
structured bundles, then bind exact source configuration, geometry, observed
codes and diagnostic knownness to the independently replayed color result.
Hashes establish byte association, not source authenticity or PRNG origin.

The complete artifact gate additionally verifies fourteen frozen demo frames,
their independently reconstructed display previews, every retained file, the
ten Phase 5 numerical suite inventories and preserved Phase 1--4 reports,
all five runner-failure reports, and optional nonaliased byte-identical repeats.
It validates evidence; it does not authenticate numerical execution, process
independence or source cleanliness. The aggregate acceptance runner owns the
complete phase/release decision. ``--bundle`` checks one color bundle only.
"""
from __future__ import annotations

import argparse
import array
from copy import deepcopy
import hashlib
import importlib.util
import json
import math
import os
from pathlib import Path
import re
import stat
import sys


def _prior(name):
    spec = importlib.util.spec_from_file_location(name, Path(__file__).with_name(name + ".py"))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


phase4 = _prior("verify_phase4_artifacts")
phase3, phase2 = phase4.phase3, phase4.phase2
reference = _prior("phase5_reference")
report_contract = _prior("phase5_report_contract")
ArtifactError = phase4.ArtifactError
Array, Cell, Char = phase4.Array, phase4.Cell, phase4.Char
require, number, integer = phase4.require, phase4.number, phase4.integer
fields, numeric, scalar, boolean = phase4.fields, phase4.numeric, phase4.scalar, phase4.boolean
plain, directory_path = phase4.plain, phase4.directory_path
regular, bounded, entry_snapshot = phase4.regular, phase4.bounded, phase4.entry_snapshot
read_json, wire_shape = phase4.read_json, phase4.wire_shape

MAX_JSON, MAX_SAMPLES = 2_000_000, 100_000_000
MAX_SOURCE_BYTES = 800_000_000
FORMAT = "ALEV4-SYNTHETIC-COLOR"
SOURCE_FORMATS = {"single": "ALEV4-SYNTHETIC-RAW", "dual": "ALEV4-SYNTHETIC-DUAL-GAIN",
    "spatial": "ALEV4-SYNTHETIC-SPATIAL", "structured": "ALEV4-SYNTHETIC-STRUCTURED-NOISE"}
SOURCE_CONFIGURATION_POLICY = "exact_source_binary64"
PROVENANCE_MEANING = phase4.PROVENANCE_MEANING
TRANSFORM_SOURCE = {
    "specification_date": "2025-01-23",
    "pdf_sha256": "b8f9f86d12fd756ab1e852be4ad5b027648979b914225bfa63455144cc95baec",
    "transcription_sha256": "dba5bfc757fd871d5e68133b6fce75002f83c6d5d7c70d1864bda4ccd654f0c4",
}
MASK_KEYS = reference.MASK_KEYS
ORDER = ["observed_raw_reconstruction", "explicit_reference_normalization", "bilinear_demosaic"]
MAPPED_ORDER = ORDER + ["explicit_white_balance", "assumed_camera_to_awg4", "logc4_encode"]
RESULT_FIELDS = {"format", "schema_version", "result_kind", "profile", "normalized", "demosaic",
    "awg4", "logc4", "operation_order", "parameter_classification", "synthetic",
    "calibrated_alev4", "authentic_arriraw"}
NORMALIZED_FIELDS = {"schema_version", "stage", "domain", "units", "electrons", "mosaic",
    "reference_e", "image_size", "cfa_pattern", "configuration", "readout_mode", "geometry",
    "source_kind", "source_stage", "observed", "masks", "synthetic", "calibrated_alev4"}
PATH_MASK_FIELDS = {"rail_low", "rail_high", "usable", "adc_clipping_known",
    "adc_low_clipped", "adc_high_clipped"}
ARITHMETIC_POLICY = (
    "Exact native classes, shapes, masks, labels and signed zeros; nonzero replay error at most "
    "min(4*n*ulp(abs(reference)), 4*n*binary64_epsilon*abs(reference)), with n=2 for single "
    "reconstruction/normalization, 12 for dual reconstruction/normalization, 16 for demosaic, "
    "32 for camera mapping and 64 for LogC4. No absolute error floor."
)


def text(value, label, expected=None, nonempty=True, maximum=None):
    """Character rows preserve native extent; whitespace is valid assumption text."""
    require(isinstance(value, Char) and len(value.shape) == 2
            and (value.shape[0] == 1 or not value), f"{label}: expected a character row")
    require(not nonempty or bool(value), f"{label}: nonempty text required")
    phase3.text_value(str(value), label, nonempty=False)
    require(expected is None or value == expected, f"{label}: literal disagrees")
    require(maximum is None or math.prod(value.shape) <= maximum, f"{label}: native text is too long")
    return str(value)


def cell_text(value, label, expected=None, maximum=256, text_maximum=None):
    require(isinstance(value, Cell) and value.shape == (1, len(value))
            and 1 <= len(value) <= maximum, f"{label}: bounded character-cell row required")
    values = [text(item, label, maximum=text_maximum) for item in value]
    require(expected is None or values == expected, f"{label}: cell values/order disagree")
    return values


def leaf_units(path, class_name):
    name = path.rsplit(".", 1)[-1]
    if class_name == "logical":
        return "logical"
    if name == "reference_e":
        return "electrons relative^-1"
    if path in ("result.normalized.mosaic", "result.demosaic.rgb", "result.awg4.rgb"):
        return "relative"
    if path == "result.logc4.rgb":
        return "LogC4"
    if name == "support_radius_pixels":
        return "index/count"
    return phase4.leaf_units(path, class_name)


def decode_tree(tree, payload, content=None, engine=("GNU Octave", "unknown")):
    """Preflight with content=None, or decode bounded C-order payload bytes.

    Every descriptor is checked before opening the numerical payload during
    verify_bundle. Both passes enforce the same sizes, traversal and units.
    """
    offset = samples = nodes = 0

    def decode(node, path, depth):
        nonlocal offset, samples, nodes
        nodes += 1
        require(depth + 1 <= 64 and nodes <= 10_000, "Color typed tree exceeds depth/node bound")
        require(isinstance(node, dict) and type(node.get("kind")) is str, "Malformed color typed node")
        kind = node["kind"]
        if kind == "struct":
            fields(node, {"kind", "fields"}, "struct node")
            require(isinstance(node["fields"], dict) and len(node["fields"]) <= 256,
                    "Struct fields must be a bounded object")
            return {name: decode(child, path + "." + name, depth + 2)
                    for name, child in node["fields"].items()}
        if kind == "cell":
            fields(node, {"kind", "shape", "items"}, "cell node")
            shape = wire_shape(node["shape"])
            count = math.prod(shape)
            require(count <= 256 and isinstance(node["items"], dict), "Malformed or oversized cell")
            keys = [f"i{index:06d}" for index in range(1, count + 1)]
            require(list(node["items"]) == keys, "Cell keys must be contiguous and ordered")
            return Cell([decode(node["items"][key], path + "." + key, depth + 2)
                         for key in keys], shape)
        if kind == "char":
            fields(node, {"kind", "shape", "value"}, "character node")
            shape = wire_shape(node["shape"])
            require(type(node["value"]) is str, "Character value must be a JSON string")
            value = phase3.text_value(node["value"], "character value", nonempty=False)
            count = len(value.encode("utf-8")) if engine[0] == "GNU Octave" \
                else len(value.encode("utf-16-le")) // 2
            require(len(shape) == 2 and math.prod(shape) == count
                    and (not value or shape[0] == 1), "Character shape/runtime extent disagrees")
            return Char(value, shape)
        require(kind == "numeric", "Unknown color typed node kind")
        fields(node, {"kind", "class", "shape", "offset", "byte_count", "units"}, "numeric node")
        class_name = node["class"]
        require(type(class_name) is str and class_name in ("double", "uint16", "logical"),
                "Unsupported numeric native class")
        shape = wire_shape(node["shape"])
        count = math.prod(shape)
        code, size = {"double": ("d", 8), "uint16": ("H", 2), "logical": ("B", 1)}[class_name]
        byte_count = count * size
        require(integer(node["offset"], "numeric offset", 0, 8 * MAX_SAMPLES) == offset
                and integer(node["byte_count"], "numeric byte count", 0, 8 * MAX_SAMPLES) == byte_count
                and byte_count <= payload["byte_count"] - offset
                and count <= payload["sample_count"] - samples,
                "Numeric intervals must follow contiguous depth-first traversal")
        require(type(node["units"]) is str and node["units"] == leaf_units(path, class_name),
                "Numeric leaf units disagree")
        result = None
        if content is not None:
            require(offset + byte_count <= len(content), "Truncated numerical payload")
            values = array.array(code)
            require(values.itemsize == size, "Required packed numeric representation is unavailable")
            values.frombytes(content[offset:offset + byte_count])
            if sys.byteorder != "little" and size > 1:
                values.byteswap()
            require(all(math.isfinite(value) for value in values), "Nonfinite packed numeric sample")
            require(class_name != "logical" or all(value in (0, 1) for value in values),
                    "Logical payload bytes must be exactly zero or one")
            result = Array(class_name, shape, values, node["units"], offset)
        offset += byte_count
        samples += count
        return result

    result = decode(tree, "result", 2)
    require(offset == payload["byte_count"] and samples == payload["sample_count"]
            and (content is None or offset == len(content)),
            "The complete typed tree must consume every payload byte and sample")
    return result


def _literals(value, expected, label):
    for key, literal in expected.items():
        text(value[key], label + "." + key, literal)


def _empty(value, label):
    numeric(value, (0, 0), label)


def _flatten(value):
    if isinstance(value, (list, tuple)):
        for item in value:
            yield from _flatten(item)
    else:
        yield value


def _matrix(values, dimensions):
    height, width = dimensions
    return [list(values[row * width:(row + 1) * width]) for row in range(height)]


def replay_close(actual, expected, operations, label):
    """No absolute floor: subnormal comparisons become exact when needed."""
    require(math.isfinite(actual) and math.isfinite(expected), f"{label}: nonfinite replay arithmetic")
    require((actual == 0) == (expected == 0)
            and math.copysign(1.0, actual) == math.copysign(1.0, expected),
            f"{label}: exact zero or sign association disagrees")
    if expected == 0:
        return
    factor = 4 * max(1, operations)
    tolerance = min(factor * math.ulp(abs(expected)),
                    (factor * sys.float_info.epsilon) * abs(expected))
    require(abs(actual - expected) <= tolerance, f"{label}: independently replayed samples disagree")


def close_array(actual, expected, dimensions, operations, label):
    values = numeric(actual, dimensions, label)
    require(len(values) == len(expected), f"{label}: replay sample count disagrees")
    for observed, replayed in zip(values, expected):
        replay_close(observed, replayed, operations, label)
    return values


def exact_array(actual, expected, dimensions, label, class_name="logical"):
    values = numeric(actual, dimensions, label, class_name)
    require(len(values) == len(expected) and all(a == b for a, b in zip(values, expected)),
            f"{label}: independently derived samples disagree")
    return values


def color_profile(value):
    fields(value, {"schema_version", "reference_e", "mapping", "demosaic_method",
        "boundary_policy", "parameter_classification"}, "color profile")
    _literals(value, {"schema_version": "1.0", "demosaic_method": "bilinear",
        "boundary_policy": "reflect_about_sample_centers", "parameter_classification": "assumed"}, "profile")
    reference_e = scalar(value["reference_e"], "profile.reference_e", 0)
    require(reference_e > 0, "Explicit reference_e must be positive")
    mapping = value["mapping"]
    if isinstance(mapping, Array):
        _empty(mapping, "profile.mapping")
        return reference_e, None
    fields(mapping, {"matrix_camera_to_awg4", "white_balance_gains", "input_domain", "output_domain",
        "channel_order", "matrix_convention", "illuminant_assumption", "reference_white_assumption",
        "source_ids", "parameter_classification"}, "camera mapping")
    _literals(mapping, {"input_domain": "camera_rgb_linear", "output_domain": "awg4_linear",
        "channel_order": "RGB", "matrix_convention": "column_vector", "parameter_classification": "assumed"},
        "profile.mapping")
    matrix = numeric(mapping["matrix_camera_to_awg4"], (3, 3), "camera matrix")
    gains = numeric(mapping["white_balance_gains"], (1, 3), "white-balance gains")
    require(all(gain > 0 for gain in gains), "White-balance gains must be positive")
    for key in ("illuminant_assumption", "reference_white_assumption"):
        text(mapping[key], "mapping." + key, maximum=1024)
    sources = cell_text(mapping["source_ids"], "mapping.source_ids", maximum=32, text_maximum=128)
    require(len(set(sources)) == len(sources), "Mapping source IDs must be unique")
    return reference_e, (_matrix(matrix, (3, 3)), list(gains))


def _path_masks(value, codes, config, dimensions, label):
    fields(value, PATH_MASK_FIELDS, label + " masks")
    masks = {key: numeric(value[key], dimensions, label + "." + key, "logical")
             for key in PATH_MASK_FIELDS}
    observations = [reference.reconstruct_single(code, config) for code in codes]
    for key in ("rail_low", "rail_high", "usable"):
        exact_array(value[key], [item[key] for item in observations], dimensions, label + "." + key)
    require(all(not (low or high) or known for low, high, known in
                zip(masks["adc_low_clipped"], masks["adc_high_clipped"], masks["adc_clipping_known"])),
            label + ": unknown ADC clipping must have false value bits")
    require(all(not clipped or rail for clipped, rail in zip(masks["adc_low_clipped"], masks["rail_low"]))
            and all(not clipped or rail for clipped, rail in zip(masks["adc_high_clipped"], masks["rail_high"])),
            label + ": clipping diagnostics disagree with observed ADC rails")
    return observations


def _raw_shape(value, label):
    require(isinstance(value, Array) and value.class_name == "uint16" and len(value.shape) == 2
            and min(value.shape) >= 2, label + ": RAW requires dense uint16 with both dimensions at least two")
    return value.shape


def validate_normalized(value, profile_reference, represented):
    fields(value, NORMALIZED_FIELDS, "normalized result")
    _literals(value, {"schema_version": "1.0", "stage": "raw_normalized", "domain": "camera_linear_bayer",
        "units": "relative"}, "normalized")
    boolean(value["synthetic"], "normalized.synthetic", True)
    boolean(value["calibrated_alev4"], "normalized.calibrated_alev4", False)
    mode = text(value["readout_mode"], "readout mode")
    require(mode in ("single", "dual"), "Unsupported readout mode")
    observed = value["observed"]
    if mode == "single":
        fields(observed, {"raw_dn"}, "single observation")
        dimensions = _raw_shape(observed["raw_dn"], "single observation")
        paths = {"single": observed["raw_dn"]}
    else:
        fields(observed, {"high_gain", "low_gain"}, "dual observation")
        paths = {}
        for key in ("high_gain", "low_gain"):
            fields(observed[key], {"raw_dn"}, key + " observation")
            _raw_shape(observed[key]["raw_dn"], key + " observation")
            paths[key] = observed[key]["raw_dn"]
        dimensions = paths["high_gain"].shape
        require(paths["low_gain"].shape == dimensions, "Dual observed RAW shapes disagree")
    pixels = math.prod(dimensions)
    require(represented <= MAX_SAMPLES and pixels <= (MAX_SAMPLES - represented) // 128,
            "Retained result plus replay reservation exceeds 100 million values")
    require(3 * pixels <= reference.MAX_VALUES, "Demosaic exceeds the standalone RGB sample bound")
    configuration, sensor = phase4.configuration(value["configuration"], mode)
    require(tuple(sensor["image_size"]) == dimensions, "Observed RAW/configuration image size disagrees")
    exact_array(value["image_size"], sensor["image_size"], (1, 2), "normalized.image_size", "double")
    text(value["cfa_pattern"], "normalized CFA", sensor["cfa_pattern"])
    require(scalar(value["reference_e"], "normalized.reference_e") == profile_reference,
            "Normalized reference disagrees with the explicit profile")
    kind = text(value["source_kind"], "source kind")
    require(kind in ("direct", "spatial", "structured", "structured_spatial"), "Unknown source kind")
    text(value["source_stage"], "source stage", "direct" if kind == "direct" else "readout")
    if isinstance(value["geometry"], Array):
        _empty(value["geometry"], "normalized.geometry")
        require(kind == "direct", "An observed envelope must retain geometry")
    else:
        phase4.geometry(value["geometry"], sensor)
    masks = value["masks"]
    fields(masks, {*MASK_KEYS, "physical_saturation_known", "physical_saturated", "paths"}, "normalized masks")
    fields(masks["paths"], set(paths), "normalized path masks")
    states = {key: numeric(masks[key], dimensions, "normalized mask " + key, "logical")
              for key in (*MASK_KEYS, "physical_saturation_known", "physical_saturated")}
    decoded = {key: _path_masks(masks["paths"][key], codes,
        configuration if key == "single" else configuration[key], dimensions, key)
        for key, codes in paths.items()}
    if mode == "single":
        samples = decoded["single"]
    else:
        samples = [reference.merge_dual_gain(high, low, configuration)
                   for high, low in zip(paths["high_gain"], paths["low_gain"])]
    electrons = [sample["electrons"] for sample in samples]
    mosaic = [reference.normalize_electrons(sample, profile_reference) for sample in electrons]
    reconstruction = [reference.reconstruction_mask_state(bool(sample["usable"]), bool(known), bool(saturated))
                      for sample, known, saturated in zip(samples,
                          states["physical_saturation_known"], states["physical_saturated"])]
    replay_masks = {}
    for index, key in enumerate(MASK_KEYS):
        derived = [state[index] for state in reconstruction]
        exact_array(masks[key], derived, dimensions, "normalized." + key)
        replay_masks[key] = _matrix(derived, dimensions)
    operations = 2 if mode == "single" else 12
    close_array(value["electrons"], electrons, dimensions, operations, "normalized electrons")
    close_array(value["mosaic"], mosaic, dimensions, operations, "normalized mosaic")
    return {"configuration": configuration, "sensor": sensor, "image_size": dimensions,
            "readout_mode": mode, "source_kind": kind, "reference_e": profile_reference,
            "mosaic": _matrix(mosaic, dimensions), "masks": replay_masks}


def _stage_masks(value, expected, dimensions, label):
    fields(value, set(MASK_KEYS), label + " masks")
    for key in MASK_KEYS:
        exact_array(value[key], list(_flatten(expected[key])), dimensions, label + "." + key)


def validate_result(result):
    """Validate strict semantic schemas and replay only observed inputs."""
    fields(result, RESULT_FIELDS, "color result")
    _literals(result, {"format": FORMAT, "schema_version": "1.0", "result_kind": "sensor_development",
        "parameter_classification": "assumed"}, "result")
    for key, expected in (("synthetic", True), ("calibrated_alev4", False), ("authentic_arriraw", False)):
        boolean(result[key], key, expected)
    profile_reference, mapping = color_profile(result["profile"])
    replay = validate_normalized(result["normalized"], profile_reference, phase4.numeric_count(result))
    dimensions = (*replay["image_size"], 3)
    camera = reference.bilinear_bayer(replay["mosaic"], replay["sensor"]["cfa_pattern"], replay["masks"])
    demosaic = result["demosaic"]
    fields(demosaic, {"schema_version", "stage", "domain", "units", "channel_order", "method",
        "boundary_policy", "support_radius_pixels", "rgb", "masks"}, "demosaic result")
    _literals(demosaic, {"schema_version": "1.0", "stage": "demosaic", "domain": "camera_rgb_linear",
        "units": "relative", "channel_order": "RGB", "method": "bilinear",
        "boundary_policy": "reflect_about_sample_centers"}, "demosaic")
    require(scalar(demosaic["support_radius_pixels"], "demosaic support radius") == 1,
            "Bilinear support radius must be exactly one")
    close_array(demosaic["rgb"], list(_flatten(camera["rgb"])), dimensions, 16, "demosaic RGB")
    _stage_masks(demosaic["masks"], camera["masks"], dimensions, "demosaic")
    if mapping is None:
        _empty(result["awg4"], "unmapped AWG4 stage")
        _empty(result["logc4"], "unmapped LogC4 stage")
    else:
        awg4 = result["awg4"]
        fields(awg4, {"schema_version", "stage", "domain", "units", "channel_order", "rgb", "masks"}, "AWG4 result")
        _literals(awg4, {"schema_version": "1.0", "stage": "camera_to_awg4", "domain": "awg4_linear",
            "units": "relative", "channel_order": "RGB"}, "awg4")
        mapped = reference.camera_to_awg4(camera["rgb"], mapping[0], mapping[1], camera["masks"])
        mapped_values = list(_flatten(mapped["rgb"]))
        close_array(awg4["rgb"], mapped_values, dimensions, 32, "AWG4 RGB")
        _stage_masks(awg4["masks"], mapped["masks"], dimensions, "awg4")
        logc4 = result["logc4"]
        fields(logc4, {"schema_version", "stage", "domain", "units", "channel_order", "rgb", "masks", "source_ids"},
               "LogC4 result")
        _literals(logc4, {"schema_version": "1.0", "stage": "logc4_encode", "domain": "awg4_logc4",
            "units": "LogC4", "channel_order": "RGB"}, "logc4")
        cell_text(logc4["source_ids"], "LogC4 source IDs", ["S5-01", "S5-03"])
        close_array(logc4["rgb"], [reference.logc4_encode(item) for item in mapped_values],
                    dimensions, 64, "LogC4 RGB")
        _stage_masks(logc4["masks"], mapped["masks"], dimensions, "logc4")
    cell_text(result["operation_order"], "operation order", ORDER if mapping is None else MAPPED_ORDER)
    return {key: replay[key] for key in ("configuration", "sensor", "image_size", "readout_mode", "source_kind", "reference_e")} \
        | {"mapped": mapping is not None, "deterministic_arithmetic_checked": True}


def _source_basename(value):
    require(type(value) is str and 1 <= len(value) <= 255 and value not in (".", "..")
            and not any(c in value for c in "/\\:")
            and not any(ord(c) < 32 or ord(c) == 127 for c in value),
            "Source basenames must be bounded portable names without traversal or separators")
    phase3.text_value(value, "source basename", nonempty=False)
    return value


def validate_source_binding(binding):
    """Validate descriptors and complete format-specific inventory before reads."""
    require(isinstance(binding, dict) and type(binding.get("kind")) is str,
            "Source binding requires a string kind")
    if binding["kind"] == "in_memory_observation":
        fields(binding, {"kind"}, "in-memory source binding")
        return []
    fields(binding, {"kind", "source_kind", "format", "schema_version", "configuration_policy",
                     "entrypoint", "files"}, "source binding")
    kind = binding["source_kind"]
    require(binding["kind"] == "bundle_observation" and type(kind) is str and kind in SOURCE_FORMATS,
            "Unknown source binding kind")
    require(all(type(binding[key]) is str and binding[key] == expected for key, expected in
                (("format", SOURCE_FORMATS[kind]), ("schema_version", "1.0"),
                 ("configuration_policy", SOURCE_CONFIGURATION_POLICY))),
            "Source format, schema or exact configuration policy disagrees")
    entrypoint = binding["entrypoint"]
    require(type(entrypoint) is str, "Source entrypoint must be text")
    if kind in ("single", "dual"):
        require(entrypoint.startswith("source/"), "Direct source entrypoint must be source/<basename>")
        stem = _source_basename(entrypoint[7:])
        suffixes = (".json", ".raw") if kind == "single" else \
            (".flags.u8", ".high.raw", ".json", ".low.raw", ".merged.f64")
        expected = sorted(stem + suffix for suffix in suffixes)
    else:
        require(entrypoint == "source", "Directory source entrypoint must be exactly source")
        expected = ["data.bin", "structured.json"] if kind == "structured" else None
    records = binding["files"]
    require(isinstance(records, dict) and 2 <= len(records) <= 16,
            "Source descriptors require 2 to 16 files")
    require(list(records) == [f"i{index:06d}" for index in range(1, len(records) + 1)],
            "Source file keys must be contiguous and ordered")
    names, total = [], 0
    for record in records.values():
        fields(record, {"name", "byte_count", "sha256"}, "source file descriptor")
        name = record["name"]
        require(type(name) is str and name.startswith("source/"),
                "Source files must lie directly beneath source/")
        name = _source_basename(name[7:])
        names.append(name)
        count = integer(record["byte_count"], "source byte count", 0, MAX_SOURCE_BYTES)
        require(not name.endswith(".json") or 2 <= count <= MAX_JSON,
                "Source JSON byte count is outside its supported bound")
        require(count <= MAX_SOURCE_BYTES - total, "Aggregate source bytes exceed 800 million")
        total += count
        require(type(record["sha256"]) is str and re.fullmatch(r"[0-9a-f]{64}", record["sha256"]),
                "Source SHA-256 must be exactly 64 lowercase hexadecimal characters")
    require(names == sorted(set(names)), "Source basenames must be unique and lexically ordered")
    if kind == "spatial":
        expected = ["expected.f64", "input.f64", "optical.f64", "sampled.f64", "spatial.json", "readout.json"]
        if "psf.f64" in names:
            expected.append("psf.f64")
        expected += ["readout.raw"] if "readout.raw" in names else \
            ["readout.flags.u8", "readout.high.raw", "readout.low.raw", "readout.merged.f64"]
        expected.sort()
    require(names == expected, "Source inventory disagrees with its original format and entrypoint")
    return names


def _source_json_kind(value):
    """Match spatialDecodeJson's grammar, including ignored source values."""
    if isinstance(value, dict):
        for item in value.values():
            _source_json_kind(item)
        return "object"
    if isinstance(value, list):
        if not value:
            return "empty"
        kinds = {_source_json_kind(item) for item in value}
        if kinds == {"number"}:
            return "vector"
        if kinds == {"vector"} and all(len(row) == len(value[0]) for row in value):
            return "matrix"
        raise ArtifactError("Source JSON arrays must be numeric vectors or rectangular numeric matrices")
    if type(value) is str:
        phase3.text_value(value, "source JSON string", nonempty=False)
        return "text"
    if type(value) is bool:
        return "boolean"
    if type(value) in (int, float):
        return "number"  # The token parser already enforces finite binary64.
    raise ArtifactError("Source JSON null is unsupported")


def _source_json(path):
    """Interpret every original numeric token as binary64, including signed -0.

    The original formats have binary64 configuration, not arbitrary Python
    integers. Match the native source preflight's complete string, leaf and
    array grammar as well as its existing key/depth checks.
    No legacy native jsondecode approximation enters the color association.
    """
    content = bounded(path, MAX_JSON)
    try:
        result = json.loads(content.decode("utf-8"), object_pairs_hook=phase3._portable_pairs,
            parse_float=phase3._finite_float, parse_int=phase3._finite_float,
            parse_constant=phase2.reject_constant)
    except (UnicodeError, json.JSONDecodeError, RecursionError, ValueError) as exc:
        if isinstance(exc, ArtifactError):
            raise
        raise ArtifactError("Invalid source JSON: " + path.name) from exc
    require(isinstance(result, dict), "Source JSON requires a scalar object")
    phase3._container_depth(result)
    _source_json_kind(result)
    return result


def _source_digest(path, count):
    """Hash bounded actual bytes without allocating the entire source payload."""
    before = entry_snapshot(path)
    require(before[4] == count, "Source length differs from its descriptor")
    descriptor = os.open(path, os.O_RDONLY | getattr(os, "O_NOFOLLOW", 0))
    digest, total = hashlib.sha256(), 0
    with os.fdopen(descriptor, "rb") as handle:
        opened = os.fstat(handle.fileno())
        require(stat.S_ISREG(opened.st_mode) and opened.st_nlink == 1
                and (opened.st_dev, opened.st_ino) == before[:2] and opened.st_size == count,
                "Source identity, type, links or length changed while opening")
        while total < count:
            block = handle.read(min(1_048_576, count - total))
            require(bool(block), "Source payload is truncated")
            total += len(block)
            digest.update(block)
        require(not handle.read(1), "Source payload has undeclared trailing bytes")
        closed = os.fstat(handle.fileno())
        require((opened.st_size, opened.st_mtime_ns, opened.st_ctime_ns)
                == (closed.st_size, closed.st_mtime_ns, closed.st_ctime_ns),
                "Source changed during hashing")
    require(entry_snapshot(path) == before, "Source identity or metadata changed during hashing")
    return digest.hexdigest()


def _inspect_source(directory, binding, color_paths):
    if binding["kind"] == "in_memory_observation":
        return None
    root = directory_path(directory / "source")
    names = [record["name"][7:] for record in binding["files"].values()]
    require(sorted(path.name for path in root.iterdir()) == names,
            "Copied source inventory contains missing or extra entries")
    paths = [root / name for name in names]
    require(len({regular(path) for path in [*color_paths, *paths]}) == len(color_paths) + len(paths),
            "Source and color files must have distinct ordinary identities")
    state = {"root": root, "names": names, "paths": paths,
             "directory_before": entry_snapshot(root, directory=True),
             "files_before": [entry_snapshot(path) for path in paths], "json": {}}
    for path, record in zip(paths, binding["files"].values()):
        require(_source_digest(path, int(record["byte_count"])) == record["sha256"],
                "Source file SHA-256 disagrees with its actual bytes")
        if path.name.endswith(".json"):
            state["json"][path.name] = _source_json(path)
    return state


def _source_unchanged(state, binding):
    if state is None:
        return
    directory_path(state["root"])
    require(sorted(path.name for path in state["root"].iterdir()) == state["names"]
            and entry_snapshot(state["root"], directory=True) == state["directory_before"]
            and [entry_snapshot(path) for path in state["paths"]] == state["files_before"],
            "Source inventory, identities or bytes changed during verification")
    for path, record in zip(state["paths"], binding["files"].values()):
        require(_source_digest(path, int(record["byte_count"])) == record["sha256"],
                "Source bytes changed during semantic verification")


def _same_source_value(actual, expected, label):
    """Exact binary64 association, including signed zero; no tolerance budget."""
    if isinstance(expected, dict):
        fields(actual, expected, label)
        for key, value in expected.items():
            _same_source_value(actual[key], value, label + "." + key)
    elif isinstance(expected, (list, tuple)):
        require(isinstance(actual, (list, tuple)) and len(actual) == len(expected),
                label + ": source shape disagrees")
        for index, (a, b) in enumerate(zip(actual, expected)):
            _same_source_value(a, b, label + f"[{index}]")
    elif type(expected) is bool:
        require(actual is expected, label + ": source boolean disagrees")
    elif type(expected) in (int, float):
        a, b = number(actual, label), number(expected, label)
        require(a == b and math.copysign(1.0, a) == math.copysign(1.0, b),
                label + ": exact source binary64 value disagrees")
    else:
        require(type(actual) is str and type(expected) is str and actual == expected,
                label + ": source text disagrees")


def _direct_source(state, binding):
    """Adapt original RAW formats using their earlier independent primitives.

    Phase 1 has no standalone generic verifier. Phase 2's public verifier
    requires complete provenance SHAs; its configuration, binary decoding and
    observable merge checks are reused here with the general-format allowance
    for empty observed SHAs shared by the native readers and later phases.
    No expected physical charge or native random generator is invented.
    """
    kind, stem = binding["source_kind"], binding["entrypoint"][7:]
    meta = state["json"][stem + ".json"]
    needed = phase3.SINGLE_FIELDS - {"description"} if kind == "single" else phase3.DUAL_FIELDS
    require(needed <= set(meta), "Original RAW manifest lacks required fields")
    labels = {"format": SOURCE_FORMATS[kind], "schema_version": "1.0", "byte_order": "little-endian"}
    labels.update({"sample_type": "uint16", "layout": "row-major", "units": "DN",
                   "algorithm_version": "phase1-baseline-v1", "sampler_version": "Poisson-Knuth-PTRS-v1"}
                  if kind == "single" else {"algorithm_version": "phase2-dual-gain-v1",
                   "array_order": "row-major", "input_units": phase3.DENSITY_UNITS,
                   "cfa_origin": "top-left (1,1)"})
    require(all(type(meta[key]) is str and meta[key] == expected for key, expected in labels.items()),
            "Original RAW identity, algorithm, units or ordering disagrees")
    require(meta["synthetic"] is True and meta["authentic_arriraw"] is False
            and meta["calibrated" if kind == "single" else "calibrated_alev4"] is False,
            "Original RAW authenticity labels disagree")
    phase3.provenance(meta["provenance"])
    phase3.runtime(meta["runtime"])
    number(meta["exposure_s"], "source exposure", 0)
    integer(meta["seed"], "source seed", 0, 2**32 - 1)
    configuration = deepcopy(meta["sensor" if kind == "single" else "configuration"])
    require(isinstance(configuration, dict), "Original RAW configuration must be an object")
    sensor = configuration if kind == "single" else configuration.get("sensor")
    if isinstance(sensor, dict):
        wave, qe = sensor.get("wavelength_nm"), sensor.get("qe")
        # Earlier native readers and the new adapter canonicalize all three
        # singleton-bin QE vectors to one RGB row. The earlier Python parsers
        # already accept flat/row forms; adapt only the column on this copy.
        if (not isinstance(wave, list) or len(wave) == 1) and isinstance(qe, list) and len(qe) == 3 \
                and all(isinstance(row, list) and len(row) == 1 and type(row[0]) in (int, float) for row in qe):
            sensor["qe"] = [[row[0] for row in qe]]
    cfg, sensor = phase3.config(configuration, kind)
    dimensions, count = tuple(sensor["image_size"]), math.prod(sensor["image_size"])
    result = {"configuration": cfg, "sensor": sensor, "readout_mode": kind,
              "source_kind": "direct", "geometry": []}
    if kind == "single":
        require([integer(meta["height"], "source height", 1), integer(meta["width"], "source width", 1)]
                == sensor["image_size"] and meta["cfa_pattern"] == sensor["cfa_pattern"]
                and phase3.shape(meta["cfa_origin"], 2, "source CFA origin") == [1, 1]
                and integer(meta["byte_count"], "source RAW byte count", 2, 2 * MAX_SAMPLES) == 2 * count,
                "Original single RAW shape, CFA or length disagrees")
        raw = phase2.decode(state["root"] / (stem + ".raw"), "H", count)
        require(all(value <= 2**sensor["adc_bits"] - 1 for value in raw),
                "Original single RAW exceeds its configured ADC range")
        result["paths"] = {"single": {"raw": raw}}
    else:
        require(phase2.shape(meta["image_size"]) == list(dimensions), "Original dual RAW shape disagrees")
        fields(meta["files"], phase2.PAYLOADS, "original dual payload associations")
        require(meta["units"] == phase2.UNITS, "Original dual payload units disagree")
        data = {}
        for key, suffix in phase2.PAYLOADS.items():
            require(type(meta["files"][key]) is str and meta["files"][key] == stem + suffix,
                    "Original dual payload basename association disagrees")
            data[key] = phase2.decode(state["root"] / (stem + suffix),
                "H" if key.endswith("raw") else "d" if key == "merged_electrons" else "B", count)
        hmax, lmax = (2**cfg[path]["adc_bits"] - 1 for path in ("high_gain", "low_gain"))
        for high, low, merged, flag in zip(data["high_raw"], data["low_raw"], data["merged_electrons"], data["flags"]):
            require(high <= hmax and low <= lmax, "Original dual RAW exceeds configured ADC range")
            expected, _, hu, lu = phase2.merge_sample(high, low, cfg)
            phase2.close(merged, expected, "original observable dual merge", rel_tol=0,
                         abs_tol=64 * math.ulp(max(1.0, abs(expected))))
            require(bool(flag & 32) == hu and bool(flag & 64) == lu
                    and bool(flag & 128) == ((hu or lu) and not bool(flag & 1)),
                    "Original dual validity flags disagree")
            require(not (flag & 2 and flag & 4) and not (flag & 8 and flag & 16)
                    and (not flag & 2 or high == 0) and (not flag & 4 or high == hmax)
                    and (not flag & 8 or low == 0) and (not flag & 16 or low == lmax),
                    "Original dual clipping diagnostics contradict observed rails")
        result.update(_flag_projection(data))
    return result


def _flag_projection(data):
    flags = data["flags"]
    return {"physical": [bool(flag & 1) for flag in flags], "paths": {
        path: {"raw": data[key], "adc_low_clipped": [bool(flag & low) for flag in flags],
               "adc_high_clipped": [bool(flag & high) for flag in flags]}
        for path, key, low, high in (("high_gain", "high_raw", 2, 4), ("low_gain", "low_raw", 8, 16))}}


def _source_projection(state, binding):
    kind = binding["source_kind"]
    if kind in ("single", "dual"):
        return _direct_source(state, binding)
    if kind == "spatial":
        decoded = phase3.verify_bundle(state["root"])
        # Retain all original numeric token bits, including signed integer zero.
        meta = state["json"]["spatial.json"]
        mode = meta["readout_mode"]
        cfg, sensor = phase3.config(meta["configuration"], mode)
        geom = dict(meta["geometry"])
        geom["parameter_sources"] = phase3.keyed_list(geom["parameter_sources"], "id", "source geometry sources")
        result = {"configuration": cfg, "sensor": sensor, "readout_mode": mode,
                  "geometry": geom, "source_kind": "spatial"}
        result.update({"paths": {"single": {"raw": decoded["raw"]}}} if mode == "single"
                      else _flag_projection(decoded))
        return result
    decoded = phase4.verify_bundle(state["root"])
    original = decoded["result"]
    mode, readout = str(original["readout_mode"]), original["readout"]
    result = {"configuration": decoded["configuration"], "sensor": decoded["sensor"],
              "readout_mode": mode, "geometry": plain(original["geometry"]),
              "source_kind": "structured_spatial" if original["result_kind"] == "spatial_exposure" else "structured",
              "physical": [bool(value) for value in readout["full_well_saturated"]], "paths": {}}
    for path in (("single",) if mode == "single" else ("high_gain", "low_gain")):
        observed = readout if mode == "single" else readout[path]
        result["paths"][path] = {"raw": observed["raw_dn"],
            **{key: [bool(value) for value in observed[key]] for key in ("adc_low_clipped", "adc_high_clipped")}}
    return result


def verify_source_binding(result, validated, state, binding):
    """Bind all replay inputs to the independently validated original source."""
    if state is None:
        return
    expected = _source_projection(state, binding)
    normalized = result["normalized"]
    mode, dims = expected["readout_mode"], tuple(expected["sensor"]["image_size"])
    require(validated["readout_mode"] == mode and validated["image_size"] == dims
            and validated["source_kind"] == expected["source_kind"],
            "Selected original readout kind, mode or dimensions disagree")
    _same_source_value(validated["configuration"], expected["configuration"], "source configuration")
    _same_source_value(plain(normalized["geometry"]), expected["geometry"], "source geometry")
    masks = normalized["masks"]
    count = math.prod(dims)
    physical = expected.get("physical", [False] * count)
    physical_known = ["physical" in expected] * count
    exact_array(masks["physical_saturation_known"], physical_known, dims, "source physical knownness")
    exact_array(masks["physical_saturated"], physical, dims, "source physical saturation")
    for path, observed in expected["paths"].items():
        actual = normalized["observed"] if path == "single" else normalized["observed"][path]
        exact_array(actual["raw_dn"], observed["raw"], dims, "source " + path + " RAW", "uint16")
        path_masks = masks["paths"][path]
        exact_array(path_masks["adc_clipping_known"], ["adc_low_clipped" in observed] * count,
                    dims, "source " + path + " ADC knownness")
        for key in ("adc_low_clipped", "adc_high_clipped"):
            exact_array(path_masks[key], observed.get(key, [False] * count), dims, "source " + path + "." + key)
    # Replay from original observations/configuration as a separate association
    # check. The normal validate_result replay already checks every downstream
    # RGB stage and propagated mask using these now exactly bound inputs.
    if mode == "single":
        samples = [reference.reconstruct_single(code, expected["configuration"])
                   for code in expected["paths"]["single"]["raw"]]
    else:
        samples = [reference.merge_dual_gain(high, low, expected["configuration"])
                   for high, low in zip(expected["paths"]["high_gain"]["raw"], expected["paths"]["low_gain"]["raw"])]
    operations = 2 if mode == "single" else 12
    electrons = [sample["electrons"] for sample in samples]
    close_array(normalized["electrons"], electrons, dims, operations, "original-source electrons")
    close_array(normalized["mosaic"], [reference.normalize_electrons(value, validated["reference_e"])
                                    for value in electrons], dims, operations, "original-source mosaic")
    states = [reference.reconstruction_mask_state(bool(sample["usable"]), known, saturated)
              for sample, known, saturated in zip(samples, physical_known, physical)]
    for index, key in enumerate(MASK_KEYS):
        exact_array(masks[key], [value[index] for value in states], dims, "source " + key)


def validate_manifest(manifest, expected_commit=None):
    fields(manifest, {"format", "schema_version", "wire_version", "byte_order", "array_order",
        "synthetic", "calibrated_alev4", "authentic_arriraw", "parameter_classification", "provenance",
        "runtime", "transform_source", "source_binding", "payload", "result"}, "color manifest")
    literals = {"format": FORMAT, "schema_version": "1.0", "wire_version": "typed-tree-v1",
        "byte_order": "little-endian", "array_order": "row-major", "parameter_classification": "assumed"}
    require(all(type(manifest[key]) is str and manifest[key] == expected for key, expected in literals.items()),
            "Color manifest identity/order/classification disagrees")
    require(manifest["synthetic"] is True and manifest["calibrated_alev4"] is False
            and manifest["authentic_arriraw"] is False, "Manifest authenticity flags disagree")
    source = phase3.provenance(manifest["provenance"])
    require(manifest["provenance"]["meaning"] == PROVENANCE_MEANING, "Provenance meaning disagrees")
    phase3.expected_revision(source, expected_commit)
    engine = phase3.runtime(manifest["runtime"])
    fields(manifest["transform_source"], set(TRANSFORM_SOURCE), "transform source")
    require(all(type(manifest["transform_source"][key]) is str and manifest["transform_source"][key] == value
                for key, value in TRANSFORM_SOURCE.items()), "Transform source identity or checksum disagrees")
    validate_source_binding(manifest["source_binding"])
    payload = manifest["payload"]
    fields(payload, {"name", "byte_count", "sample_count", "sha256"}, "color payload")
    require(type(payload["name"]) is str and payload["name"] == "data.bin"
            and type(payload["sha256"]) is str and re.fullmatch(r"[0-9a-f]{64}", payload["sha256"]),
            "Payload name or hash is malformed")
    integer(payload["byte_count"], "payload byte count", 0, 8 * MAX_SAMPLES)
    integer(payload["sample_count"], "payload sample count", 0, MAX_SAMPLES)
    decode_tree(manifest["result"], payload, engine=engine)
    return source, engine


def verify_bundle(directory, expected_commit=None):
    """Return decoded result, metadata, config, source/runtime and checked files.

    Numeric leaves are Array instances retaining class_name, shape, units,
    offset and C-order values. Cell and Char similarly retain native shape.
    In-memory diagnostics are internally validated, not authenticated facts.
    Bundle-backed diagnostics/configuration are additionally bound to the
    validated original bytes. This still does not authenticate camera origin.
    """
    directory = directory_path(directory)
    inventory = {path.name for path in directory.iterdir()}
    require(inventory in ({"color.json", "data.bin"}, {"color.json", "data.bin", "source"}),
            "Color bundle requires color.json, data.bin and only its optional source directory")
    paths = [directory / "color.json", directory / "data.bin"]
    require(len({regular(path) for path in paths}) == 2, "Color bundle files alias one another")
    directory_before = entry_snapshot(directory, directory=True)
    files_before = [entry_snapshot(path) for path in paths]
    manifest = read_json(paths[0])
    source, engine = validate_manifest(manifest, expected_commit)
    binding = manifest["source_binding"]
    expected_inventory = {"color.json", "data.bin"}
    if binding["kind"] == "bundle_observation":
        expected_inventory.add("source")
    require(inventory == expected_inventory, "Color inventory disagrees with its source binding")
    source_state = _inspect_source(directory, binding, paths)
    payload = manifest["payload"]
    byte_count = integer(payload["byte_count"], "payload byte count", 0, 8 * MAX_SAMPLES)
    content = bounded(paths[1], byte_count)
    require(len(content) == byte_count
            and hashlib.sha256(content).hexdigest() == payload["sha256"],
            "Payload byte count or complete SHA-256 disagrees")
    result = decode_tree(manifest["result"], payload, content, engine)
    try:
        validated = validate_result(result)
        verify_source_binding(result, validated, source_state, binding)
    except (ValueError, OverflowError) as exc:
        if isinstance(exc, ArtifactError):
            raise
        raise ArtifactError("Independent color replay rejected input: " + str(exc)) from exc
    _source_unchanged(source_state, binding)
    directory_path(directory)
    require({path.name for path in directory.iterdir()} == expected_inventory
            and entry_snapshot(directory, directory=True) == directory_before
            and [entry_snapshot(path) for path in paths] == files_before,
            "Bundle identity or files changed during semantic validation")
    source_files = source_state["paths"] if source_state is not None else []
    return {**validated, "metadata": manifest, "manifest": manifest, "result": result,
            "source": source, "runtime": engine, "files": [*paths, *source_files], "arithmetic_policy": ARITHMETIC_POLICY,
            "source_binding_checked": source_state is not None, "source_files": source_files,
            "input_source_authenticated": False, "random_stream_reproduced": False}


NAMES = ("single_dark", "single_flat_rggb", "single_flat_bggr", "single_flat_grbg",
    "single_flat_gbrg", "single_ramp_signed", "single_edge", "color_patches",
    "dual_handoff", "dual_rails", "structured_crop_single", "structured_crop_dual",
    "unmapped_camera", "unknown_physical")
GATES = ("profile", "normalization", "demosaic", "mapping", "logc4", "pipeline",
    "preview", "artifact_io", "demo_contract", "numerical_edges")
SUMMARY_FIELDS = {"schema_version", "phase", "fixture_set_id", "frame_count", "frames", "status",
    "demo_complete", "export_readback_complete", "exported_frame_count", "verified_frame_count",
    "synthetic", "calibrated_alev4", "authentic_arriraw", "parameter_classification", "release_accepted",
    "completion_scope", "reproducibility", "runtime", "provenance"}
FRAME_FIELDS = {"name", "bundle_dir", "image_size", "readout_mode", "source_kind", "source_stage",
    "output_domain", "description", "preview_file", "preview_metadata_file", "files",
    "export_complete", "readback_verified"}
PREVIEW_FIELDS = {"format", "schema_version", "source_domain", "target_domain", "exposure_stops",
    "conversion", "source_ids", "transfer", "clip_policy", "quantization", "mask_policy", "invalid_rgb",
    "invalid_pixel_count", "unknown_reconstruction_pixel_count", "low_clipped_component_count",
    "high_clipped_component_count", "parameter_classification", "display_only", "synthetic", "calibrated_alev4"}
same_plain = phase4.same_plain

# Published ARRI Eq.5a and W3C CSS Color 4 S5-06. These are independent
# verifier constants, not matrices decoded from producer-supplied metadata.
AWG4_TO_XYZ = (
    (0.704858320407232064, 0.129760295170463003, 0.115837311473976537),
    (0.254524176404027025, 0.781477732712002049, -0.036001909116029039),
    (0.0, 0.0, 1.089057750759878429))
XYZ_TO_SRGB = ((12831 / 3959, -329 / 214, -1974 / 3959),
    (-851781 / 878810, 1648619 / 878810, 36519 / 878810),
    (705 / 12673, -2585 / 12673, 705 / 667))


def preview_bytes(bundle, options):
    """Recompute separate P6 pixels and all metadata from validated RGB bytes.

    No preview metadata or encoded image supplies a scientific input. The
    display equations deliberately retain their two matrix stages and scalar
    operation order. P6 has the exact canonical header and RGB interleaving.
    """
    fields(options, {"exposure_stops", "input_domain", "invalid_rgb"}, "preview options")
    stops = number(options["exposure_stops"], "preview exposure stops", -24, 24)
    domain = options["input_domain"]
    require(type(domain) is str and domain in ("awg4_linear", "camera_rgb_as_linear_srgb"),
            "Unsupported preview source domain")
    replacement = options["invalid_rgb"]
    require(isinstance(replacement, list) and len(replacement) == 3,
            "Preview invalid_rgb must be a three-value row")
    replacement = [number(value, "preview invalid RGB", 0, 1) for value in replacement]
    result = bundle["result"]
    require(domain != "awg4_linear" or bundle["mapped"], "AWG4 preview requires an explicit mapping")
    stage = result["awg4" if domain == "awg4_linear" else "demosaic"]
    dimensions = tuple(bundle["image_size"])
    values = numeric(stage["rgb"], (*dimensions, 3), "preview source RGB")
    masks = {key: numeric(stage["masks"][key], (*dimensions, 3), "preview source " + key, "logical")
             for key in MASK_KEYS}
    scale = 2.0 ** stops
    invalid_count = unknown_count = low_count = high_count = 0
    pixels = bytearray()
    for offset in range(0, len(values), 3):
        linear = [values[offset + channel] * scale for channel in range(3)]
        require(all(math.isfinite(value) for value in linear), "Preview exposure overflow")
        if domain == "awg4_linear":
            xyz = [row[0] * linear[0] + row[1] * linear[1] + row[2] * linear[2] for row in AWG4_TO_XYZ]
            require(all(math.isfinite(value) for value in xyz), "Preview XYZ conversion overflow")
            linear = [row[0] * xyz[0] + row[1] * xyz[1] + row[2] * xyz[2] for row in XYZ_TO_SRGB]
        require(all(math.isfinite(value) for value in linear), "Preview display conversion overflow")
        low_count += sum(value < 0 for value in linear)
        high_count += sum(value > 1 for value in linear)
        encoded = []
        for value in linear:
            clipped = min(1.0, max(0.0, value))
            encoded.append(12.92 * clipped if clipped <= 0.0031308
                           else 1.055 * clipped ** (1 / 2.4) - 0.055)
        invalid = any(not masks["observed_usable"][offset + channel]
                      or (masks["reconstruction_known"][offset + channel]
                          and not masks["reconstruction_valid"][offset + channel]) for channel in range(3))
        unknown = not invalid and any(not masks["reconstruction_known"][offset + channel] for channel in range(3))
        invalid_count += invalid
        unknown_count += unknown
        pixels.extend(math.floor(255 * value + .5) for value in (replacement if invalid else encoded))
    height, width = dimensions
    metadata = {"format": "ALEV4-SYNTHETIC-COLOR-PREVIEW", "schema_version": "1.0",
        "source_domain": domain, "target_domain": "srgb_display_encoded", "exposure_stops": stops,
        "conversion": "published_awg4_to_xyz_d65_then_linear_srgb" if domain == "awg4_linear"
            else "assumed_camera_rgb_as_linear_srgb",
        "source_ids": ["S5-02", "S5-06"] if domain == "awg4_linear"
            else ["ASSUMED-CAMERA-RGB-AS-SRGB", "S5-06"],
        "transfer": "srgb_piecewise", "clip_policy": "linear_clamp_0_1",
        "quantization": "round_half_up_8bit", "mask_policy": "usable_and_not_known_invalid",
        "invalid_rgb": replacement, "invalid_pixel_count": invalid_count,
        "unknown_reconstruction_pixel_count": unknown_count, "low_clipped_component_count": low_count,
        "high_clipped_component_count": high_count, "parameter_classification": "assumed",
        "display_only": True, "synthetic": True, "calibrated_alev4": False}
    return f"P6\n{width} {height}\n255\n".encode("ascii") + pixels, metadata


def fixture_spec(name):
    """Frozen small demo definitions, independent of the submitted summary."""
    require(name in NAMES, "Unknown Phase 5 demo fixture")
    crop = name.startswith("structured_crop_")
    dual = name in ("dual_handoff", "dual_rails", "structured_crop_dual")
    pattern = name[-4:].upper() if name.startswith("single_flat_") else "BGGR" if crop else "RGGB"
    kind = "structured_spatial" if crop else "structured" if name == "single_ramp_signed" \
        else "spatial" if name == "single_edge" else "direct"
    shot = name in ("single_dark", "dual_handoff", "structured_crop_single", "structured_crop_dual", "unmapped_camera")
    sensor = {"schema_version": "1.0", "image_size": [4, 5] if crop else [6, 8],
        "wavelength_nm": [450, 550, 650], "bin_width_nm": [10, 10, 10],
        "qe": [[0, 0, 1], [0, 1, 0], [1, 0, 0]], "pixel_pitch_m": 6e-6,
        "fill_factor": 1, "full_well_e": 3000, "shot_noise": shot, "cfa_pattern": pattern,
        "read_noise_e": 3 if name == "single_dark" or dual else .75 if crop else 1 if name == "unmapped_camera" else 0,
        "gain_dn_per_e": .5 if dual else 2, "black_level_dn": 64 if dual else 256,
        "adc_bits": 16 if dual else 12}
    cfg = {"schema_version": "2.0", "sensor": sensor,
        "high_gain": {"gain_dn_per_e": 4, "black_level_dn": 64, "adc_bits": 12, "read_noise_e": .6 if shot else 0},
        "low_gain": {"gain_dn_per_e": .5, "black_level_dn": 64, "adc_bits": 12, "read_noise_e": 1.2 if shot else 0},
        "merge": {"start_e": 600, "end_e": 900}} if dual else sensor
    geometry = [] if kind == "direct" else {"schema_version": "1.0", "full_grid_size": [6, 8],
        "active_roi": [2, 2, 4, 5] if crop else [1, 1, 6, 8], "pixel_pitch_m": 6e-6,
        "origin_xy_m": [0, 0], "full_grid_cfa_pattern": "RGGB",
        "parameter_sources": ["ASSUMED-GENERIC-GEOMETRY", "ASSUMED-CFA-ORIGIN"]}
    mapping = [] if name == "unmapped_camera" else {"matrix_camera_to_awg4":
        [[1.05, -.04, -.01], [-.02, 1.03, -.01], [.01, -.03, 1.02]] if name == "color_patches"
        else [[1, 0, 0], [0, 1, 0], [0, 0, 1]],
        "white_balance_gains": [1.25, .875, 1.125] if name == "color_patches" else [1, 1, 1],
        "input_domain": "camera_rgb_linear", "output_domain": "awg4_linear", "channel_order": "RGB",
        "matrix_convention": "column_vector",
        "illuminant_assumption": "Synthetic ideal three-band illumination; no measured camera illuminant.",
        "reference_white_assumption": "Assumed D65-relative display interpretation; no camera white calibration.",
        "source_ids": ["ASSUMED-P5-PATCH-MAPPING" if name == "color_patches" else "ASSUMED-P5-IDENTITY-MAPPING"],
        "parameter_classification": "assumed"}
    profile = {"schema_version": "1.0", "reference_e": 512, "mapping": mapping,
        "demosaic_method": "bilinear", "boundary_policy": "reflect_about_sample_centers",
        "parameter_classification": "assumed"}
    preview = {"exposure_stops": 0, "input_domain": "camera_rgb_as_linear_srgb" if not mapping else "awg4_linear",
        "invalid_rgb": [1, 0, 1]}
    return {"configuration": cfg, "sensor": sensor, "geometry": geometry, "profile": profile,
        "image_size": sensor["image_size"], "readout_mode": "dual" if dual else "single", "source_kind": kind,
        "source_stage": "direct" if kind == "direct" else "readout",
        "output_domain": "awg4_logc4" if mapping else "camera_rgb_linear", "preview_options": preview}


def verify_fixture(bundle, name):
    spec = fixture_spec(name)
    for key in ("configuration", "image_size", "readout_mode", "source_kind"):
        same_plain(list(bundle[key]) if key == "image_size" else bundle[key], spec[key], name + " " + key)
    normalized = bundle["result"]["normalized"]
    same_plain(plain(normalized["geometry"]), spec["geometry"], name + " geometry")
    same_plain(plain(bundle["result"]["profile"]), spec["profile"], name + " color profile")
    text(normalized["source_stage"], name + " source stage", spec["source_stage"])
    require(bundle["mapped"] is (name != "unmapped_camera"), name + ": explicit mapping state differs")
    binding = bundle["metadata"]["source_binding"]
    if name == "structured_crop_dual":
        require(bundle["source_binding_checked"] is True and binding["kind"] == "bundle_observation"
                and binding["source_kind"] == "structured", name + ": validated original structured source binding required")
    else:
        require(bundle["source_binding_checked"] is False and binding["kind"] == "in_memory_observation"
                and bundle["source_files"] == [], name + ": frozen demo requires in-memory source binding")
    height, width = spec["image_size"]
    count = height * width
    physical = normalized["masks"]
    expected_known = name != "unknown_physical"
    exact_array(physical["physical_saturation_known"], [expected_known] * count, (height, width),
                name + " physical diagnostic knownness")
    saturation = [column == 1 for row in range(height) for column in range(width)] if name == "dual_rails" \
        else [False] * count
    exact_array(physical["physical_saturated"], saturation, (height, width), name + " physical saturation")
    for key, path in physical["paths"].items():
        exact_array(path["adc_clipping_known"], [expected_known] * count, (height, width),
                    name + " " + key + " ADC diagnostic knownness")
    # Frozen deterministic observations also protect frame names from being
    # reassigned to a semantically valid but different color bundle. No seeded
    # stochastic frame is authenticated by this deterministic fixture check.
    expected_raw = None
    if name.startswith("single_flat_") or name in ("single_ramp_signed", "single_edge", "color_patches"):
        colors = ((512, 64, 32), (32, 512, 64), (64, 32, 512), (384, 384, 384),
                  (0, 0, 0), (1024, 512, 64), (64, 768, 768), (1536, 1536, 512))
        pattern = spec["sensor"]["cfa_pattern"]
        expected_raw = []
        for row in range(height):
            for column in range(width):
                channel = "RGB".index(pattern[2 * (row % 2) + column % 2])
                if name.startswith("single_flat_"):
                    charge = (128, 192, 256)[channel]
                elif name == "single_ramp_signed":
                    charge = (32, 64, 96, 128, 256, 512, 768, 1152)[column] - 96
                elif name == "single_edge":
                    charge = ((32, 64, 16) if column < 4 else (384, 256, 128))[channel]
                else:
                    charge = colors[(row // 3) * 4 + column // 2][channel]
                expected_raw.append(int(2 * charge + 256))
    if name == "unknown_physical":
        expected_raw = [value for _ in range(height) for value in (320, 384, 448, 512, 640, 768, 896, 1024)]
        expected_raw[0], expected_raw[-1] = 0, 4095
    if expected_raw is not None:
        exact_array(normalized["observed"]["raw_dn"], expected_raw, (height, width), name + " frozen RAW", "uint16")
    if name == "dual_rails":
        for key, row in (("high_gain", (0, 4095, 128, 64, 4095, 0, 4095, 200)),
                         ("low_gain", (0, 4095, 0, 64, 400, 400, 0, 80))):
            exact_array(normalized["observed"][key]["raw_dn"], list(row) * height,
                        (height, width), name + " frozen " + key, "uint16")
            path = physical["paths"][key]
            exact_array(path["adc_low_clipped"], [column == 0 for _ in range(height) for column in range(width)],
                        (height, width), name + " low clipping " + key)
            exact_array(path["adc_high_clipped"], [column in ((1, 4) if key == "high_gain" else (1,))
                        for _ in range(height) for column in range(width)], (height, width), name + " high clipping " + key)
    return spec


def digest(path):
    return hashlib.sha256(bounded(path, 8 * MAX_SAMPLES)).hexdigest()


def verify_demo(directory, source=None, engine=None):
    directory = directory_path(directory)
    directory_before = entry_snapshot(directory, directory=True)
    summary_path = directory / "phase5-demo-summary.json"
    summary = read_json(summary_path)
    fields(summary, SUMMARY_FIELDS, "Phase 5 demo summary")
    declarations = {"schema_version": "1.0", "phase": 5, "fixture_set_id": "ASSUMED-P5-DEMO-v1",
        "frame_count": 14, "status": "complete", "demo_complete": True, "export_readback_complete": True,
        "exported_frame_count": 14, "verified_frame_count": 14, "synthetic": True, "calibrated_alev4": False,
        "authentic_arriraw": False, "parameter_classification": "assumed", "release_accepted": False,
        "completion_scope": "all_14_color_bundles_previews_and_native_readbacks",
        "reproducibility": "same_runtime_and_version_only"}
    for key, value in declarations.items():
        same_plain(summary[key], value, "demo " + key)
    observed_source = phase3.provenance(summary["provenance"], complete=True)
    require(summary["provenance"]["meaning"] == PROVENANCE_MEANING, "Demo provenance meaning disagrees")
    observed_engine = phase3.runtime(summary["runtime"])
    require((source is None or observed_source == source) and (engine is None or observed_engine == engine),
            "Demo source/runtime differs from numerical evidence")
    source, engine = observed_source, observed_engine
    require(all(source[key] == value for key, value in phase3.PINNED_HEADS.items()),
            "Demo dependency observations disagree with the frozen pins")
    records = summary["frames"]
    require(isinstance(records, list) and len(records) == len(NAMES)
            and all(isinstance(record, dict) for record in records)
            and [record.get("name") for record in records] == list(NAMES),
            "Frozen fourteen-frame inventory/order disagrees")
    inventory = {"phase5-demo-summary.json", *NAMES,
                 *(name + ".ppm" for name in NAMES), *(name + "-preview.json" for name in NAMES)}
    require({path.name for path in directory.iterdir()} == inventory, "Demo has missing/extra entries")
    files, metrics = [summary_path], {}
    snapshots = {summary_path: entry_snapshot(summary_path)}
    for record, name in zip(records, NAMES):
        fields(record, FRAME_FIELDS, name + " summary record")
        bundle = verify_bundle(directory / name)
        require(bundle["source"] == source and bundle["runtime"] == engine
                and bundle["metadata"]["provenance"] == summary["provenance"],
                name + ": source/runtime association differs")
        spec = verify_fixture(bundle, name)
        associated = {"name": name, "bundle_dir": name,
            **{key: spec[key] for key in ("image_size", "readout_mode", "source_kind", "source_stage", "output_domain")},
            "preview_file": name + ".ppm", "preview_metadata_file": name + "-preview.json",
            "export_complete": True, "readback_verified": True}
        for key, value in associated.items():
            same_plain(record[key], value, name + " summary " + key)
        require(type(record["description"]) is str and 0 < len(record["description"]) <= 2048
                and not any(character in record["description"] for character in "\0\r\n"),
                name + ": bounded single-line fixture description required")
        image_path, metadata_path = directory / associated["preview_file"], directory / associated["preview_metadata_file"]
        frame_files = [*bundle["files"], image_path, metadata_path]
        require(len(set(frame_files)) == len(frame_files), name + ": repeated artifact path")
        for path in frame_files:
            snapshots[path] = entry_snapshot(path)
        expected_image, expected_metadata = preview_bytes(bundle, spec["preview_options"])
        require(bounded(image_path, len(expected_image)) == expected_image,
                name + ": exact P6 header, dimensions, RGB order or independently rendered pixels disagree")
        preview = read_json(metadata_path)
        fields(preview, PREVIEW_FIELDS, name + " preview metadata")
        same_plain(preview, expected_metadata, name + " independently computed preview metadata")
        # The sole frozen source-bound frame retains two original files.
        # Derive their paths from the validated bundle and preserve all bytes.
        expected_files = []
        for path in sorted(frame_files, key=lambda path: path.relative_to(directory).as_posix()):
            relative = path.relative_to(directory).as_posix()
            expected_files.append({"path": relative, "byte_count": path.lstat().st_size, "sha256": digest(path)})
        same_plain(record["files"], expected_files, name + " actual file inventory/length/hash")
        files.extend(frame_files)
        metrics[name] = {"image_size": spec["image_size"], "readout_mode": spec["readout_mode"],
            "source_kind": spec["source_kind"], "output_domain": spec["output_domain"],
            "artifact_count": len(frame_files), "source_binding_checked": bundle["source_binding_checked"],
            "source_file_count": len(bundle["source_files"]), "demo_fixture_checked": True,
            "preview_pixels_checked": True,
            **{key: expected_metadata[key] for key in ("invalid_pixel_count", "unknown_reconstruction_pixel_count",
                "low_clipped_component_count", "high_clipped_component_count")}}
    require(len(files) == 59, "Frozen Phase 5 demo requires exactly 59 files")
    require(len(files) == len(set(files)) and len({regular(path) for path in files}) == len(files),
            "Demo files are missing or aliased across frames")
    require(entry_snapshot(directory, directory=True) == directory_before
            and {path.name for path in directory.iterdir()} == inventory
            and all(entry_snapshot(path) == observed for path, observed in snapshots.items()),
            "Demo entries changed during verification")
    return files, metrics


# The frozen execution inventories below are verifier data. Never derive
# required group names from a submitted report or load native test source
# while verifying evidence. Metrics remain supplementary, not pass substitutes.
NUMERICAL_SUITES = {
    "profile": ("phase5_profile", (
        "explicit_reference_and_defaults",
        "strict_profile_schema_and_arguments",
        "reference_scale_numeric_domain",
        "complete_mapping_required_no_inference",
        "matrix_and_white_balance_domains",
        "exact_color_domain_descriptors",
        "assumption_text_bounds",
        "source_id_row_uniqueness_bounds",
        "dense_binary64_canonicalization",
        "singular_forward_matrices",
        "preconversion_shape_guards",
        "rng_and_input_immutability")),
    "normalization": ("phase5_normalization", (
        "single_fractional_black_signed_values_and_exact_schema",
        "minimal_decoded_observations_unknown_diagnostics",
        "partial_known_diagnostic_replay",
        "strict_logical_diagnostics_and_rail_consistency",
        "independent_dual_handoff_and_both_invalid_fallback",
        "single_inaccessible_truth_does_not_correct_values",
        "dual_retained_merge_and_truth_are_ignored",
        "complete_configuration_resolution_and_canonical_agreement",
        "all_cfa_crop_parities_and_direct_geometry_identity",
        "geometry_binding_conflicts_reject",
        "legacy_spatial_envelope_observation_selection",
        "enabled_structured_single_and_dual_observations",
        "structured_spatial_readout_excludes_retained_baseline",
        "disabled_models_keep_actual_legacy_dispatch",
        "raw_type_range_shape_and_layout_rejections",
        "recognized_source_identity_and_missing_observations",
        "whole_source_profile_configuration_preflight",
        "explicit_overflow_and_nonzero_underflow_rejections",
        "rng_purity_repeatability_and_input_immutability")),
    "demosaic": ("phase5_demosaic", (
        "exact_output_schema_domains_and_logical_masks",
        "constant_channel_isolation_all_patterns_and_shapes",
        "own_samples_bit_preserved_including_signed_zero_and_subnormals",
        "exhaustive_impulses_independent_scalar_reference",
        "signed_ramps_edges_and_colour_coded_scalar_reference",
        "explicit_two_by_two_and_repeated_reflection_weights",
        "crop_adjusted_cfa_parity_and_equivalent_interior_support",
        "each_unusable_contributor_propagates_without_renormalization",
        "reconstruction_knownness_exhaustive_four_contributor_truth_table",
        "mixed_unknown_and_known_invalid_masks_all_patterns",
        "strict_descriptor_and_cfa_validation",
        "numeric_input_shape_type_and_finiteness_validation",
        "logical_mask_shape_and_canonical_truth_validation",
        "numeric_representations_sparse_inputs_rng_and_immutability",
        "sparse_size_preflight_before_dense_and_rgb_allocation",
        "finite_extremes_signed_cancellation_and_wrong_model_controls")),
    "mapping": ("phase5_mapping", (
        "explicit_camera_mapping_and_metadata",
        "camera_orientation_channel_and_white_balance_controls",
        "singular_identity_and_zero_forward_matrices",
        "exhaustive_usable_known_valid_support",
        "exact_nonzero_support_and_matrix_underflow",
        "published_xyz_basis_neutral_and_signed_anchors",
        "independent_primary_derived_xyz",
        "published_aces_ap0_basis_neutral_and_signed_anchors",
        "published_transpose_and_channel_controls",
        "last_axis_shapes_and_numeric_representations",
        "strict_masks_profiles_inputs_and_finite_values",
        "white_balance_and_matrix_numeric_boundaries",
        "represented_size_preflight_before_sparse_expansion",
        "success_failure_rng_and_input_isolation")),
    "logc4": ("phase5_logc4", (
        "independent_forward_equation_anchors",
        "independent_inverse_equation_anchors",
        "appendix_b_rounded_neutral_vectors",
        "branch_thresholds_and_representable_neighbors",
        "piecewise_continuity_and_matching_slopes",
        "signed_and_overrange_component_values",
        "monotone_nondecrease_in_both_domains",
        "signed_and_extreme_round_trips",
        "shape_and_numeric_representation_preservation",
        "caller_input_and_rng_preservation",
        "malformed_nonfinite_and_extra_argument_rejections",
        "intermediate_and_result_overflow_rejections",
        "represented_value_bound_before_densification",
        "independent_wrong_model_controls")),
    "pipeline": ("phase5_pipeline", (
        "unmapped_exact_schema_and_camera_rgb_stop",
        "mapped_independent_scalar_chain_and_curve_sources",
        "direct_single_and_dual_legacy_readouts",
        "spatial_single_and_dual_source_identity",
        "structured_single_and_dual_observed_selection",
        "structured_spatial_selected_readout_not_baseline",
        "configuration_resolution_matches_normalizer",
        "all_cfa_crop_parities_and_direct_geometry",
        "unknown_partial_and_known_diagnostic_replay",
        "observed_inputs_ignore_hidden_truth_and_retained_merge",
        "mapped_masks_and_known_valid_zero_rows",
        "exact_operation_order_and_empty_stage_contract",
        "complete_nested_schema_mutations_reject",
        "all_numeric_logical_leaf_native_classes_reject",
        "fixed_domain_unit_stage_and_source_labels_reject",
        "every_deterministic_stage_value_mutation_rejects",
        "derived_masks_and_invalid_diagnostic_mutations_reject",
        "profile_configuration_and_geometry_mismatches_reject",
        "whole_input_and_retained_replay_preflight_closure",
        "numeric_failures_shapes_and_signed_zero_bits",
        "success_failure_rng_repeatability_and_input_immutability")),
    "preview": ("phase5_preview", (
        "neutral_srgb_anchors",
        "independent_awg4_xyz_srgb_color",
        "explicit_exposure_and_clipping",
        "signed_linear_values_only_clip_in_preview",
        "unmapped_domain_requires_explicit_assumption",
        "camera_preview_selects_camera_stage",
        "unusable_contributor_visualization",
        "known_physical_invalidity_visualization",
        "unknown_physical_state_retained",
        "strict_option_validation",
        "finite_exposure_boundaries_and_overflow",
        "scientific_result_and_rng_unchanged",
        "preview_metadata_and_source_identity")),
    "artifact_io": ("phase5_artifacts", (
        "in_memory_mapped_and_unmapped_exact_native_roundtrips",
        "all_source_kinds_exact_binary64_and_unchanged_independent_copies",
        "independent_asymmetric_rgb_uint16_and_matrix_c_order_bytes",
        "strict_native_producer_rejection_before_staging",
        "rehashed_observations_stages_masks_domains_and_mapping_corruption",
        "strict_typed_fields_classes_shapes_and_role_units",
        "contiguous_offsets_lengths_totals_and_no_padding",
        "strict_json_wire_kinds_unicode_duplicates_and_byte_bound",
        "strict_manifest_identity_provenance_runtime_and_source_checksums",
        "payload_hash_truncation_nonfinite_and_canonical_logical_bytes",
        "original_source_hashes_repaired_hashes_and_projection_replay",
        "strict_source_binding_fields_names_inventory_and_bounds",
        "exact_inventory_and_no_symbolic_or_hard_links",
        "canonical_paths_no_overwrite_and_source_destination_disjointness",
        "typed_tree_node_depth_container_and_sample_bounds",
        "caller_rng_file_handles_and_independent_repeat_bytes",
        "preexisting_stages_and_ambiguous_creation_preserved",
        "injected_write_and_source_copy_failure_owned_cleanup",
        "injected_publication_failure_and_substituted_identity_cleanup",
        "injected_read_write_and_source_close_failures",
        "nested_source_owned_cleanup_preserves_foreign_content")),
    "demo_contract": ("phase5_demo", (
        "fixed_inventory_and_seeded_same_runtime_repeatability",
        "signed_domains_four_cfas_and_explicit_mapping_assumptions",
        "source_selection_ignores_hidden_maps_and_spatial_baseline",
        "rails_unknown_diagnostics_and_separate_display_policy",
        "fourteen_real_native_readbacks_previews_and_actual_file_hashes",
        "existing_destinations_unsafe_paths_and_symlink_ancestors_reject",
        "missing_dependency_fails_before_generation_or_creation",
        "failure_cleanup_completion_order_and_foreign_stage_preservation",
        "publication_failure_nested_destination_and_summary_integrity")),
    "numerical_edges": ("phase5_numerical_edges", (
        "signed_subnormal_normalization_interpolation_and_amplification",
        "later_scales_cannot_rescue_invalid_normalization_intermediates",
        "finite_signed_camera_extremes_and_separate_preview",
        "known_invalid_samples_do_not_suppress_arithmetic_rejections",
        "cancelled_and_underflowed_outputs_keep_contributor_knowledge",
        "dual_rail_rescue_unknown_and_saturated_support_through_preview",
        "represented_numeric_node_depth_and_field_inventory_boundaries",
        "ignored_nested_history_obeys_public_preflight_bounds",
        "exact_source_reservation_through_mapped_and_unmapped_development",
        "public_preflight_precedes_sparse_conversion_and_numeric_scan")),
}
RUNNER_FAILURE_SCENARIOS = {
    3: (
        ('core_only_never_accepted', None, 'core_only', False),
        ('missing_prerequisite', 'ALEV4:MissingSubmodules', 'failed', False),
        ('missing_iset_suite', 'Octave:undefined-function', 'failed', False),
        ('false_iset_suite', 'ALEV4:Phase3SuiteFailed', 'failed', False),
        ('skipped_iset_suite', 'ALEV4:Phase3SuiteFailed', 'failed', False),
        ('missing_iset_pass_flag', 'ALEV4:Phase3SuiteFailed', 'failed', False),
        ('missing_iset_inventory', 'ALEV4:Phase3SuiteFailed', 'failed', False),
        ('missing_phase2_prerequisite', 'Octave:undefined-function', 'failed', False),
        ('false_phase2_prerequisite', 'ALEV4:Phase2Prerequisite', 'failed', False),
        ('core_only_phase2_prerequisite', 'ALEV4:Phase2Prerequisite', 'failed', False),
        ('missing_phase2_pass_flag', 'ALEV4:Phase2Prerequisite', 'failed', False),
        ('malformed_phase2_prerequisite', 'ALEV4:Phase2Prerequisite', 'failed', False),
        ('numeric_phase2_pass_flag', 'ALEV4:Phase2Prerequisite', 'failed', False),
        ('malformed_phase2_status', 'ALEV4:Phase2Prerequisite', 'failed', False),
        ('missing_phase1_prerequisite', 'ALEV4:Phase2Prerequisite', 'failed', False),
        ('false_phase1_prerequisite', 'ALEV4:Phase2Prerequisite', 'failed', False),
        ('missing_phase1_requirement', 'ALEV4:Phase2Prerequisite', 'failed', False),
        ('false_phase1_requirement', 'ALEV4:Phase2Prerequisite', 'failed', False),
        ('numeric_phase1_pass_flag', 'ALEV4:Phase2Prerequisite', 'failed', False),
        ('missing_preserved_iset', 'ALEV4:Phase2Prerequisite', 'failed', False),
        ('failed_preserved_iset', 'ALEV4:Phase2Prerequisite', 'failed', False),
        ('malformed_preserved_iset', 'ALEV4:Phase2Prerequisite', 'failed', False),
        ('late_assertion', 'ALEV4:InjectedPhase3Failure', 'failed', False),
        ('missing_required_suite', '', 'failed', False),
        ('malformed_suite_inventory', 'ALEV4:Phase3SuiteFailed', 'failed', False),
        ('missing_suite_inventory', 'ALEV4:Phase3SuiteFailed', 'failed', False),
        ('empty_suite_inventory', 'ALEV4:Phase3SuiteFailed', 'failed', False),
        ('fractional_test_count', 'ALEV4:Phase3SuiteFailed', 'failed', False),
        ('nonfinite_test_count', 'ALEV4:Phase3SuiteFailed', 'failed', False),
        ('unpassed_inventory_test', 'ALEV4:Phase3SuiteFailed', 'failed', False),
        ('skipped_inventory_test', 'ALEV4:Phase3SuiteFailed', 'failed', False),
        ('missing_inventory_pass_flag', 'ALEV4:Phase3SuiteFailed', 'failed', False),
        ('blank_inventory_test_name', 'ALEV4:Phase3SuiteFailed', 'failed', False),
        ('duplicate_test_names', 'ALEV4:Phase3SuiteFailed', 'failed', False),
        ('false_suite_pass_flag', 'ALEV4:Phase3SuiteFailed', 'failed', False),
        ('numeric_suite_pass_flag', 'ALEV4:Phase3SuiteFailed', 'failed', False),
        ('numeric_inventory_pass_flag', 'ALEV4:Phase3SuiteFailed', 'failed', False),
        ('malformed_suite_status', 'ALEV4:Phase3SuiteFailed', 'failed', False),
        ('malformed_inventory_status', 'ALEV4:Phase3SuiteFailed', 'failed', False),
        ('malformed_tests_type', 'ALEV4:Phase3SuiteFailed', 'failed', False),
        ('initial_report_write_failure', 'ALEV4:ReportWrite', 'passed', True),
        ('final_report_write_failure', 'ALEV4:ReportWrite', 'running', False),
        ('process_failure_after_success', 'ALEV4:InjectedProcessFailure', 'passed', False),
    ),
    4: (
        ('core_only_never_accepted', None, 'core_only', False),
        ('missing_submodules', 'ALEV4:MissingSubmodules', 'failed', False),
        ('missing_setup', 'Octave:undefined-function', 'failed', False),
        ('missing_iset_entrypoint', 'ALEV4:ISETCamNotOnPath', 'failed', False),
        ('missing_iset_required_api', 'ALEV4:ISETPathConflict', 'failed', False),
        ('missing_phase3_runner', 'Octave:undefined-function', 'failed', False),
        ('config_missing', '', 'failed', False),
        ('config_skipped', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('config_malformed', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('config_false_suite_flag', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('config_false_group_flag', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('config_skipped_group', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('config_test_count_mismatch', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('config_missing_inventory', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('core_missing', '', 'failed', False),
        ('core_skipped', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('core_malformed', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('core_false_suite_flag', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('core_false_group_flag', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('core_skipped_group', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('core_test_count_mismatch', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('core_missing_inventory', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('noise_missing', '', 'failed', False),
        ('noise_skipped', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('noise_malformed', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('noise_false_suite_flag', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('noise_false_group_flag', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('noise_skipped_group', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('noise_test_count_mismatch', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('noise_missing_inventory', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('rng_missing', '', 'failed', False),
        ('rng_skipped', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('rng_malformed', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('rng_false_suite_flag', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('rng_false_group_flag', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('rng_skipped_group', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('rng_test_count_mismatch', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('rng_missing_inventory', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('sequence_missing', '', 'failed', False),
        ('sequence_skipped', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('sequence_malformed', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('sequence_false_suite_flag', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('sequence_false_group_flag', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('sequence_skipped_group', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('sequence_test_count_mismatch', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('sequence_missing_inventory', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('spatial_missing', '', 'failed', False),
        ('spatial_skipped', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('spatial_malformed', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('spatial_false_suite_flag', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('spatial_false_group_flag', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('spatial_skipped_group', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('spatial_test_count_mismatch', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('spatial_missing_inventory', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('artifact_io_missing', '', 'failed', False),
        ('artifact_io_skipped', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('artifact_io_malformed', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('artifact_io_false_suite_flag', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('artifact_io_false_group_flag', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('artifact_io_skipped_group', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('artifact_io_test_count_mismatch', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('artifact_io_missing_inventory', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('demo_contract_missing', '', 'failed', False),
        ('demo_contract_skipped', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('demo_contract_malformed', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('demo_contract_false_suite_flag', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('demo_contract_false_group_flag', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('demo_contract_skipped_group', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('demo_contract_test_count_mismatch', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('demo_contract_missing_inventory', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('numerical_edges_missing', '', 'failed', False),
        ('numerical_edges_skipped', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('numerical_edges_malformed', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('numerical_edges_false_suite_flag', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('numerical_edges_false_group_flag', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('numerical_edges_skipped_group', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('numerical_edges_test_count_mismatch', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('numerical_edges_missing_inventory', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('nonscalar_suite', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('missing_suite_status', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('malformed_suite_status', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('missing_suite_pass_flag', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('numeric_suite_pass_flag', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('nonscalar_suite_pass_flag', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('missing_test_count', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('fractional_test_count', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('nonfinite_test_count', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('complex_test_count', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('logical_test_count', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('nonscalar_test_count', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('empty_inventory', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('malformed_inventory', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('missing_group_name', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('blank_group_name', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('malformed_group_name', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('matrix_group_name', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('duplicate_group_names', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('missing_group_status', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('malformed_group_status', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('missing_group_pass_flag', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('numeric_group_pass_flag', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('nonscalar_group_pass_flag', 'ALEV4:Phase4SuiteFailed', 'failed', False),
        ('phase3_empty', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase3_nonscalar', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase3_missing_status', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase3_malformed_status', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase3_core_only', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase3_false_flag', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase3_missing_flag', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase3_numeric_flag', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase2_missing_requirement', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase2_false_requirement', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase2_numeric_requirement', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase2_missing', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase2_empty', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase2_nonscalar', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase2_missing_status', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase2_malformed_status', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase2_core_only', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase2_false_flag', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase2_missing_flag', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase2_numeric_flag', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase1_missing_requirement', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase1_false_requirement', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase1_numeric_requirement', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase1_missing', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase1_empty', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase1_nonscalar', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase1_missing_status', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase1_malformed_status', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase1_core_only', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase1_false_flag', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase1_missing_flag', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('phase1_numeric_flag', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('iset_spatial_missing', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('iset_spatial_empty', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('iset_spatial_nonscalar', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('iset_spatial_missing_status', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('iset_spatial_malformed_status', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('iset_spatial_skipped', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('iset_spatial_false_flag', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('iset_spatial_missing_flag', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('iset_spatial_numeric_flag', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('iset_spatial_false_group', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('iset_spatial_skipped_group', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('iset_spatial_missing_inventory', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('iset_spatial_count_mismatch', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('iset_missing', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('iset_empty', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('iset_nonscalar', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('iset_missing_status', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('iset_malformed_status', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('iset_skipped', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('iset_failed', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('iset_missing_count', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('iset_zero_count', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('iset_fractional_count', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('iset_numeric_flag_as_count', 'ALEV4:Phase3Prerequisite', 'failed', False),
        ('late_assertion', 'ALEV4:InjectedPhase4Failure', 'failed', False),
        ('initial_report_write_failure', 'ALEV4:ReportWrite', 'passed', True),
        ('final_report_write_failure', 'ALEV4:ReportWrite', 'running', False),
        ('failure_report_write_failure', 'ALEV4:ReportWrite', 'running', False),
        ('process_failure_after_success', 'ALEV4:InjectedProcessFailure', 'passed', False),
    ),
    5: (
        ('core_only_never_accepted', None, 'core_only', False),
        ('missing_submodules', 'ALEV4:MissingSubmodules', 'failed', False),
        ('missing_setup', 'Octave:undefined-function', 'failed', False),
        ('missing_iset_entrypoint', 'ALEV4:ISETCamNotOnPath', 'failed', False),
        ('missing_iset_required_api', 'ALEV4:ISETPathConflict', 'failed', False),
        ('missing_phase4_runner', 'Octave:undefined-function', 'failed', False),
        ('profile_missing', '', 'failed', False),
        ('profile_skipped', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('profile_malformed', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('profile_false_suite_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('profile_false_group_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('profile_skipped_group', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('profile_test_count_mismatch', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('profile_missing_inventory', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('normalization_missing', '', 'failed', False),
        ('normalization_skipped', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('normalization_malformed', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('normalization_false_suite_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('normalization_false_group_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('normalization_skipped_group', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('normalization_test_count_mismatch', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('normalization_missing_inventory', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('demosaic_missing', '', 'failed', False),
        ('demosaic_skipped', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('demosaic_malformed', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('demosaic_false_suite_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('demosaic_false_group_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('demosaic_skipped_group', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('demosaic_test_count_mismatch', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('demosaic_missing_inventory', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('mapping_missing', '', 'failed', False),
        ('mapping_skipped', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('mapping_malformed', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('mapping_false_suite_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('mapping_false_group_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('mapping_skipped_group', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('mapping_test_count_mismatch', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('mapping_missing_inventory', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('logc4_missing', '', 'failed', False),
        ('logc4_skipped', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('logc4_malformed', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('logc4_false_suite_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('logc4_false_group_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('logc4_skipped_group', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('logc4_test_count_mismatch', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('logc4_missing_inventory', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('pipeline_missing', '', 'failed', False),
        ('pipeline_skipped', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('pipeline_malformed', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('pipeline_false_suite_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('pipeline_false_group_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('pipeline_skipped_group', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('pipeline_test_count_mismatch', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('pipeline_missing_inventory', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('preview_missing', '', 'failed', False),
        ('preview_skipped', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('preview_malformed', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('preview_false_suite_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('preview_false_group_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('preview_skipped_group', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('preview_test_count_mismatch', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('preview_missing_inventory', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('artifact_io_missing', '', 'failed', False),
        ('artifact_io_skipped', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('artifact_io_malformed', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('artifact_io_false_suite_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('artifact_io_false_group_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('artifact_io_skipped_group', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('artifact_io_test_count_mismatch', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('artifact_io_missing_inventory', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('demo_contract_missing', '', 'failed', False),
        ('demo_contract_skipped', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('demo_contract_malformed', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('demo_contract_false_suite_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('demo_contract_false_group_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('demo_contract_skipped_group', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('demo_contract_test_count_mismatch', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('demo_contract_missing_inventory', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('numerical_edges_missing', '', 'failed', False),
        ('numerical_edges_skipped', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('numerical_edges_malformed', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('numerical_edges_false_suite_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('numerical_edges_false_group_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('numerical_edges_skipped_group', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('numerical_edges_test_count_mismatch', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('numerical_edges_missing_inventory', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('nonscalar_suite', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('missing_suite_status', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('malformed_suite_status', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('missing_suite_pass_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('numeric_suite_pass_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('nonscalar_suite_pass_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('missing_test_count', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('fractional_test_count', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('nonfinite_test_count', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('complex_test_count', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('logical_test_count', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('nonscalar_test_count', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('empty_inventory', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('malformed_inventory', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('missing_group_name', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('blank_group_name', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('malformed_group_name', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('matrix_group_name', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('duplicate_group_names', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('missing_group_status', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('malformed_group_status', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('missing_group_pass_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('numeric_group_pass_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('nonscalar_group_pass_flag', 'ALEV4:Phase5SuiteFailed', 'failed', False),
        ('phase3_empty', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase3_nonscalar', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase3_missing_status', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase3_malformed_status', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase3_core_only', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase3_false_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase3_missing_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase3_numeric_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase2_missing_requirement', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase2_false_requirement', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase2_numeric_requirement', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase2_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase2_empty', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase2_nonscalar', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase2_missing_status', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase2_malformed_status', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase2_core_only', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase2_false_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase2_missing_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase2_numeric_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase1_missing_requirement', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase1_false_requirement', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase1_numeric_requirement', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase1_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase1_empty', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase1_nonscalar', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase1_missing_status', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase1_malformed_status', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase1_core_only', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase1_false_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase1_missing_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase1_numeric_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('iset_spatial_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('iset_spatial_empty', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('iset_spatial_nonscalar', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('iset_spatial_missing_status', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('iset_spatial_malformed_status', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('iset_spatial_skipped', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('iset_spatial_false_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('iset_spatial_missing_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('iset_spatial_numeric_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('iset_spatial_false_group', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('iset_spatial_skipped_group', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('iset_spatial_missing_inventory', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('iset_spatial_count_mismatch', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('iset_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('iset_empty', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('iset_nonscalar', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('iset_missing_status', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('iset_malformed_status', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('iset_skipped', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('iset_failed', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('iset_missing_count', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('iset_zero_count', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('iset_fractional_count', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('iset_numeric_flag_as_count', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_empty', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_nonscalar', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_missing_status', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_malformed_status', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_core_only', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_false_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_missing_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_numeric_flag', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase3_missing_requirement', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase3_false_requirement', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase3_numeric_requirement', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase3_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_config_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_config_skipped', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_config_false_group', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_config_missing_inventory', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_core_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_core_skipped', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_core_false_group', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_core_missing_inventory', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_noise_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_noise_skipped', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_noise_false_group', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_noise_missing_inventory', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_rng_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_rng_skipped', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_rng_false_group', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_rng_missing_inventory', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_sequence_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_sequence_skipped', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_sequence_false_group', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_sequence_missing_inventory', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_spatial_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_spatial_skipped', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_spatial_false_group', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_spatial_missing_inventory', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_artifact_io_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_artifact_io_skipped', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_artifact_io_false_group', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_artifact_io_missing_inventory', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_demo_contract_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_demo_contract_skipped', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_demo_contract_false_group', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_demo_contract_missing_inventory', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_numerical_edges_missing', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_numerical_edges_skipped', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_numerical_edges_false_group', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('phase4_numerical_edges_missing_inventory', 'ALEV4:Phase4Prerequisite', 'failed', False),
        ('late_assertion', 'ALEV4:InjectedPhase5Failure', 'failed', False),
        ('initial_report_write_failure', 'ALEV4:ReportWrite', 'passed', True),
        ('final_report_write_failure', 'ALEV4:ReportWrite', 'running', False),
        ('failure_report_write_failure', 'ALEV4:ReportWrite', 'running', False),
        ('process_failure_after_success', 'ALEV4:InjectedProcessFailure', 'passed', False),
    ),
}


def _numerical_suite(report, name):
    require(name in NUMERICAL_SUITES, "Missing frozen Phase 5 numerical inventory: " + name)
    identity, expected_names = NUMERICAL_SUITES[name]
    gate = report.get(name)
    require(isinstance(gate, dict) and gate.get("suite") == identity
            and gate.get("status") == "passed" and gate.get("passed") is True,
            "Missing, misidentified or failed Phase 5 numerical suite: " + name)
    count = integer(gate.get("test_count"), name + " test count", 1)
    tests = gate.get("tests")
    require(count == len(expected_names) and isinstance(tests, list) and len(tests) == len(expected_names),
            name + ": complete frozen test inventory/count is required")
    require(all(isinstance(test, dict) and test.get("name") == expected
                for test, expected in zip(tests, expected_names)), name + ": frozen test names/order disagree")
    require(all(test.get("status") == "passed" and test.get("passed") is True for test in tests),
            name + ": missing or unpassed individual test group")
    return count


def check_numerical_report(report, expected_commit=None):
    require(isinstance(report, dict) and report.get("schema_version") == "1.0"
            and integer(report.get("phase"), "numerical phase", 5, 5) == 5 and report.get("status") == "passed"
            and report.get("phase5_passed") is True and report.get("phase4_required") is True
            and report.get("calibrated_alev4") is False,
            "Complete executed Phase 5 numerical evidence requiring Phase 4/3/2/1 is required")
    source = phase3.provenance(report.get("provenance"), complete=True)
    require(report["provenance"]["meaning"] == PROVENANCE_MEANING, "Numerical provenance meaning disagrees")
    engine = phase3.runtime({"name": report.get("runtime"), "version": report.get("runtime_version")})
    phase3.expected_revision(source, expected_commit)
    require(all(source[key] == value for key, value in phase3.PINNED_HEADS.items()),
            "Phase 5 numerical report does not identify the frozen dependency pins")
    groups = sum(_numerical_suite(report, name) for name in GATES)
    previous = report.get("phase4")
    require(isinstance(previous, dict), "Complete Phase 4 numerical prerequisite is missing")
    previous_source, previous_engine, phase4_groups, phase3_groups, phase2_groups = \
        phase4.check_numerical_report(previous, expected_commit)
    report_contract.check_preserved_reports(previous.get("phase3"), require=require, integer=integer)
    require(source == previous_source and engine == previous_engine, "Earlier phase numerical source/runtime differs")
    return source, engine, groups, phase4_groups, phase3_groups, phase2_groups


def _nonzero_exit(value, label):
    value = integer(value, label, -2**31, 2**31 - 1)
    require(value != 0, label + ": a nonzero current process exit is required")
    return value


def read_numerical_report_json(path):
    """Read bounded numerical evidence without imposing a native wire schema.

    Octave diagnostic metric names can exceed MATLAB's 63-character field
    limit. Reports are consumed by the strict numerical gate below, not
    decoded as portable typed/source structs. Preserve their exact ASCII
    identifier spelling with a 256-character bound; artifact/source readers
    retain their separate 63-character portability contract unchanged.
    """
    def pairs(items):
        value = phase2.unique_pairs(items)
        require(len(value) <= 256, "Numerical-report JSON object exceeds the field bound")
        require(all(re.fullmatch(r"[A-Za-z][A-Za-z0-9_]{0,255}", key)
                    and key not in phase3.PORTABLE_KEYWORDS for key in value),
                "Numerical-report keys must retain exact bounded identifier spelling")
        return value

    content = bounded(path, MAX_JSON)
    try:
        result = json.loads(content.decode("utf-8"), object_pairs_hook=pairs,
            parse_float=phase3._finite_float, parse_constant=phase2.reject_constant)
    except (UnicodeError, json.JSONDecodeError, RecursionError, ValueError) as exc:
        if isinstance(exc, ArtifactError):
            raise
        raise ArtifactError("Invalid numerical-report JSON: " + Path(path).name) from exc
    require(isinstance(result, dict), "Numerical-report JSON requires a scalar object")
    phase3._container_depth(result)
    return result


def read_runner_failure_json(path):
    """Bounded strict JSON, permitting the explicitly required source paths.

    Runner receipts use filenames as copied-source hash keys, unlike native
    MATLAB struct manifests. Each allowed key is validated by the report
    schema below; duplicate fields and nonfinite numbers still reject.
    """
    def pairs(items):
        value = phase2.unique_pairs(items)
        require(len(value) <= 256, "Runner JSON object exceeds the field bound")
        return value

    content = bounded(path, MAX_JSON)
    try:
        result = json.loads(content.decode("utf-8"), object_pairs_hook=pairs,
            parse_float=phase3._finite_float, parse_constant=phase2.reject_constant)
    except (UnicodeError, json.JSONDecodeError, RecursionError, ValueError) as exc:
        if isinstance(exc, ArtifactError):
            raise
        raise ArtifactError("Invalid runner-failure JSON: " + Path(path).name) from exc
    require(isinstance(result, dict), "Runner-failure JSON requires a scalar object")
    phase3._container_depth(result)
    return result


def check_runner_failure_report(report, phase, engine):
    """Require complete failure controls without claiming scientific execution."""
    require(isinstance(report, dict) and report.get("status") == "passed", "Missing or failed runner-failure report")
    expected_test = "failed_rerun_invalidates_stale_success" if phase == 1 else f"phase{phase}_runner_failure_contract"
    require(report.get("test") == expected_test, f"Phase {phase} runner-failure identity disagrees")
    if phase == 1:
        fields(report, {"status", "test", "runtime", "runtime_version", "observed_error", "nonzero_exit",
                        "stale_success_removed"}, "Phase 1 runner-failure report")
        require((report["runtime"], report["runtime_version"]) == engine
                and report["observed_error"] == "ALEV4:MissingSubmodules"
                and report["stale_success_removed"] is True, "Phase 1 failure/runtime evidence disagrees")
        _nonzero_exit(report["nonzero_exit"], "Phase 1 failure process exit")
        return 1
    if phase == 2:
        fields(report, {"status", "test", "scenarios"}, "Phase 2 runner-failure report")
        expected = (("missing_prerequisite", "ALEV4:MissingSubmodules"),
                    ("late_assertion", "ALEV4:InjectedPhase2Failure"),
                    ("malformed_suite_inventory", "ALEV4:Phase2SuiteFailed"),
                    ("duplicate_test_names", "ALEV4:Phase2SuiteFailed"),
                    ("initial_report_write_failure", "ALEV4:ReportWrite"))
        scenarios = report["scenarios"]
        require(isinstance(scenarios, list) and len(scenarios) == len(expected), "Phase 2 failure inventory incomplete")
        for scenario, (name, error) in zip(scenarios, expected):
            initial = name == "initial_report_write_failure"
            extras = {"stale_report_unchanged", "report_invalidation_possible", "current_process_failure_required"} \
                if initial else {"stale_success_removed", "runtime_version"}
            fields(scenario, {"scenario", "status", "observed_error", "nonzero_exit", *extras}, "Phase 2 failure scenario")
            require(scenario["scenario"] == name and scenario["status"] == "passed" and scenario["observed_error"] == error,
                    "Phase 2 frozen failure scenario/order disagrees")
            _nonzero_exit(scenario["nonzero_exit"], "Phase 2 failure process exit")
            if initial:
                require(scenario["stale_report_unchanged"] is True and scenario["report_invalidation_possible"] is False
                        and scenario["current_process_failure_required"] is True, "Phase 2 write-refusal evidence disagrees")
            else:
                require(scenario["stale_success_removed"] is True and scenario["runtime_version"] == engine[1],
                        "Phase 2 invalidation/runtime evidence disagrees")
        return len(expected)
    require(phase in RUNNER_FAILURE_SCENARIOS, f"Missing frozen Phase {phase} runner-failure inventory")
    expected = RUNNER_FAILURE_SCENARIOS[phase]
    common = {"status", "test", "fixture_suites_only", "numerical_acceptance_executed", "scenario_count",
              "nonzero_process_scenarios", "control_runtime", "control_runtime_version", "scenarios"}
    extra = {"iset_computation_executed", "positive_fixture_control_count", f"required_phase{phase}_suites",
             "unchanged_copied_source_sha256"} if phase >= 4 else set()
    fields(report, common | extra, f"Phase {phase} runner-failure report")
    require(report["fixture_suites_only"] is True and report["numerical_acceptance_executed"] is False,
            "Runner failure controls must remain distinct from numerical acceptance")
    require((report["control_runtime"], report["control_runtime_version"]) == engine and engine[0] == "GNU Octave",
            "Runner failure control runtime/version differs from numerical evidence")
    if phase >= 4:
        require(report["iset_computation_executed"] is False
                and integer(report["positive_fixture_control_count"], "positive runner controls", 1, 1) == 1,
                "Runner positive-control or ISET execution boundary disagrees")
        same_plain(report[f"required_phase{phase}_suites"], list(phase4.GATES if phase == 4 else GATES),
                   "Runner required numerical suites")
        hashes = report["unchanged_copied_source_sha256"]
        fields(hashes, {f"run_phase{phase}_tests.m", "setup_project.m", "+alev4/sourceProvenance.m"}, "Copied runner source hashes")
        require(all(type(value) is str and re.fullmatch(r"[0-9a-f]{64}", value) for value in hashes.values()),
                "Copied runner source hashes must be complete SHA-256 values")
    require(integer(report["scenario_count"], "runner scenario count", 1) == len(expected),
            f"Phase {phase} complete frozen runner scenario count is required")
    scenarios = report["scenarios"]
    require(isinstance(scenarios, list) and len(scenarios) == len(expected), "Runner failure inventory incomplete")
    for scenario, (name, error, status, initial) in zip(scenarios, expected):
        fields(scenario, {"scenario", "status", "observed_error", "process_exit", "observed_report_status",
            f"observed_phase{phase}_passed", "stale_success_removed", "report_invalidation_possible",
            "current_process_failure_required", "runtime_version"}, f"Phase {phase} runner failure scenario")
        require(scenario["scenario"] == name and scenario["status"] == "passed"
                and scenario["observed_error"] == error and scenario["observed_report_status"] == status,
                f"Phase {phase} frozen failure scenario/order/error disagrees")
        require(scenario[f"observed_phase{phase}_passed"] is (status == "passed")
                and scenario["stale_success_removed"] is (not initial)
                and scenario["report_invalidation_possible"] is (not initial)
                and scenario["current_process_failure_required"] is (error is not None)
                and scenario["runtime_version"] == engine[1], "Runner failure flags/runtime disagree")
        if error is None:
            integer(scenario["process_exit"], "core-only control process exit", 0, 0)
        else:
            _nonzero_exit(scenario["process_exit"], "runner failure process exit")
    require(integer(report["nonzero_process_scenarios"], "nonzero failure scenario count", 0)
            == sum(error is not None for _, error, _, _ in expected), "Runner nonzero process count disagrees")
    return len(expected)


def verify_outputs(root, expected_commit=None, compare_dir=None):
    root = directory_path(root)
    validation = directory_path(root / "validation")
    report_path = validation / "phase5-validation.json"
    source, engine, groups, phase4_groups, phase3_groups, phase2_groups = \
        check_numerical_report(read_numerical_report_json(report_path), expected_commit)
    evidence = [report_path]
    failure_counts, failure_hashes = {}, {}
    for phase in range(1, 6):
        path = validation / f"phase{phase}-runner-failures.json"
        failure_counts[f"phase{phase}"] = check_runner_failure_report(read_runner_failure_json(path), phase, engine)
        failure_hashes[path.name] = digest(path)
        evidence.append(path)
    require(len({regular(path) for path in evidence}) == len(evidence), "Numerical/failure reports alias one another")
    demo = root / "demo"
    files, metrics = verify_demo(demo, source, engine)
    require({regular(path) for path in files}.isdisjoint({regular(path) for path in evidence}),
            "Demo aliases numerical/failure evidence")
    hashes = {path.relative_to(demo).as_posix(): digest(path) for path in files}
    if compare_dir is not None:
        comparison = directory_path(compare_dir)
        require(comparison.resolve() != demo.resolve()
                and (comparison.stat().st_dev, comparison.stat().st_ino) != (demo.stat().st_dev, demo.stat().st_ino),
                "Comparison requires a distinct resolved directory and identity")
        other, _ = verify_demo(comparison, source, engine)
        require({regular(path) for path in other}.isdisjoint({regular(path) for path in [*files, *evidence]}),
                "Repeated demo aliases primary artifacts or evidence, including cross-filename aliases")
        counterparts = {path.relative_to(comparison).as_posix(): path for path in other}
        require(set(counterparts) == set(hashes), "Repeated demo artifact inventory differs")
        require(all(digest(counterparts[name]) == value for name, value in hashes.items()),
                "Fresh-directory repeat is not byte-identical")
    return {"status": "passed", "phase": 5, "scope": "phase5_artifacts_and_preserved_numerical_evidence",
        "complete_phase_acceptance": False, "release_accepted": False,
        "phase5_artifact_evidence_complete": compare_dir is not None,
        "frame_count": len(NAMES), "artifact_count": len(files), "numerical_test_groups": groups,
        "phase4_numerical_test_groups": phase4_groups, "phase3_numerical_test_groups": phase3_groups,
        "phase2_numerical_test_groups": phase2_groups, "phase4_phase3_phase2_phase1_prerequisites_checked": True,
        "source": source, "runtime": {"name": engine[0], "version": engine[1]}, "frames": metrics,
        "artifact_sha256": hashes, "numerical_report_sha256": digest(report_path),
        "runner_failure_scenarios": failure_counts, "runner_failure_report_sha256": failure_hashes,
        "all_five_runner_failure_reports_checked": True, "compared_demo_byte_identical": compare_dir is not None,
        "general_format_checked": True, "deterministic_arithmetic_checked": True, "demo_fixtures_checked": True,
        "preview_pixels_and_metadata_checked": True, "source_binding_files_checked": True,
        "arithmetic_policy": ARITHMETIC_POLICY, "input_source_authenticated": False,
        "random_stream_reproduced": False, "calibrated_alev4": False, "authentic_arriraw": False,
        "verification_boundary": "Actual typed bytes, observed-input deterministic color replay, original source bindings, "
            "frozen demo definitions, exact P6 preview pixels/metadata, complete nested numerical inventories and "
            "runner-failure reports are checked. Python does not authenticate PRNG origin, numerical execution, "
            "source cleanliness or process independence. Complete phase acceptance additionally requires the "
            "aggregate runner's separate-process earlier-phase demos/repeats, source and dependency gates."}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output_root", type=Path, nargs="?", default=Path("outputs/phase5"))
    parser.add_argument("--expected-commit")
    parser.add_argument("--compare-dir", type=Path)
    parser.add_argument("--bundle", action="store_true", help="verify one color bundle only; not release acceptance")
    args = parser.parse_args(argv)
    try:
        if args.bundle:
            require(args.compare_dir is None, "Bundle-only verification does not accept --compare-dir")
            bundle = verify_bundle(args.output_root, args.expected_commit)
            result = {"status": "passed", "phase": 5, "scope": "one_color_bundle",
                "complete_phase_acceptance": False, "format": FORMAT,
                "image_size": bundle["image_size"], "readout_mode": bundle["readout_mode"],
                "mapped": bundle["mapped"], "source": bundle["source"],
                "runtime": {"name": bundle["runtime"][0], "version": bundle["runtime"][1]},
                "arithmetic_policy": ARITHMETIC_POLICY, "deterministic_arithmetic_checked": True,
                "input_source_authenticated": False, "calibrated_alev4": False}
        else:
            result = verify_outputs(args.output_root, args.expected_commit, args.compare_dir)
    except (ArtifactError, OSError, TypeError, KeyError, OverflowError, RecursionError, ValueError) as exc:
        print(f"FAIL: {exc}", file=sys.stderr)
        return 1
    print(json.dumps(result, indent=2, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

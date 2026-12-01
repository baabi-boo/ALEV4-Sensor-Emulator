"""Small artificial color-wire fixtures, independent of native execution.

The unmapped scalar/Bayer builder is shared read-only with the source-binding
tests. Mapping, mask support, LogC4 and packed bytes are calculated here without
calling the verifier or its reference implementation. Runtime/source labels are
deliberately artificial; these fixtures are neither camera nor execution proof.
"""
from copy import deepcopy
import hashlib
import json
import math
from pathlib import Path
import struct

import phase3_fixture_support as spatial
import phase4_fixture_support as typed
from test_phase5_source_binding import color_fixture, typed_configuration


FORMAT = "ALEV4-SYNTHETIC-COLOR"
MASKS = ("observed_usable", "reconstruction_known", "reconstruction_valid")
TRANSFORM_SOURCE = dict(specification_date="2025-01-23",
    pdf_sha256="b8f9f86d12fd756ab1e852be4ad5b027648979b914225bfa63455144cc95baec",
    transcription_sha256="dba5bfc757fd871d5e68133b6fce75002f83c6d5d7c70d1864bda4ccd654f0c4")
MATRIX = ((1.25, -.25, .125), (.5, .75, -.125), (-.25, .25, 1.5))
GAINS = (2, .5, 1.25)
numbers, vector, cell_row = typed.numbers, typed.vector, typed.cell_row
tree_node = typed.tree_node


def supports(shape, pattern):
    """Yield fixed reflected contributors for each C-order RGB component."""
    height, width = shape

    def channel(row, col):
        return pattern[(row % 2) * 2 + col % 2]

    def reflect(index, extent):
        return -index if index < 0 else 2 * extent - 2 - index if index >= extent else index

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
                yield [reflect(row + dy, height) * width + reflect(col + dx, width) for dy, dx in offsets]


def mask_support(masks, indexes):
    values = {key: [masks[key][index] for index in indexes] for key in MASKS}
    return dict(observed_usable=all(values["observed_usable"]),
        reconstruction_known=all(values["reconstruction_known"]) or any(
            known and not valid for known, valid in
            zip(values["reconstruction_known"], values["reconstruction_valid"])),
        reconstruction_valid=all(values["reconstruction_valid"]))


def set_physical_knownness(result, known, saturated):
    """Retain partial diagnostic evidence and recompute its fixed support."""
    normalized = result["normalized"]
    dimensions = tuple(normalized["image_size"].values)
    masks = normalized["masks"]
    usable = masks["observed_usable"].values
    masks["physical_saturation_known"] = numbers(known, dimensions, "logical")
    masks["physical_saturated"] = numbers(saturated, dimensions, "logical")
    masks["reconstruction_known"] = numbers([not u or k for u, k in zip(usable, known)], dimensions, "logical")
    masks["reconstruction_valid"] = numbers([u and k and not s for u, k, s in
                                            zip(usable, known, saturated)], dimensions, "logical")
    states = {key: masks[key].values for key in MASKS}
    output = [mask_support(states, indexes) for indexes in supports(dimensions, normalized["cfa_pattern"])]
    result["demosaic"]["masks"] = {key: numbers([state[key] for state in output], (*dimensions, 3), "logical")
                                     for key in MASKS}


def logc4(value):
    """Independent direct transcription of the signed Section 4 expression."""
    a, b, c = (2**18 - 16) / 117.45, (1023 - 95) / 1023, 95 / 1023
    s = 7 * math.log(2) * 2**(7 - 14 * c / b) / (a * b)
    t = (2**(6 - 14 * c / b) - 64) / a
    return (value - t) / s if value < t else (math.log2(a * value + 64) - 6) * b / 14 + c


def set_mapped_values(result, values):
    dimensions = result["demosaic"]["rgb"].shape
    result["awg4"]["rgb"] = numbers(values, dimensions)
    result["logc4"]["rgb"] = numbers([logc4(value) for value in values], dimensions)


def add_mapping(result, matrix=MATRIX, gains=GAINS):
    dimensions = result["demosaic"]["rgb"].shape
    result["profile"]["mapping"] = dict(
        matrix_camera_to_awg4=numbers([value for row in matrix for value in row], (3, 3)),
        white_balance_gains=vector(gains), input_domain="camera_rgb_linear", output_domain="awg4_linear",
        channel_order="RGB", matrix_convention="column_vector", illuminant_assumption="Artificial assumed illuminant",
        reference_white_assumption="Artificial assumed white", source_ids=cell_row(["ARTIFICIAL-MAPPING-v1"]),
        parameter_classification="assumed")
    camera = result["demosaic"]["rgb"].values
    camera_masks = {key: value.values for key, value in result["demosaic"]["masks"].items()}
    values, states = [], []
    for offset in range(0, len(camera), 3):
        balanced = [camera[offset + channel] * gains[channel] for channel in range(3)]
        for row in matrix:
            values.append(sum(coefficient * component for coefficient, component in zip(row, balanced)))
            states.append(mask_support(camera_masks, [offset + channel for channel, coefficient in
                                                      enumerate(row) if coefficient != 0]))
    masks = {key: numbers([state[key] for state in states], dimensions, "logical") for key in MASKS}
    result["awg4"] = dict(schema_version="1.0", stage="camera_to_awg4", domain="awg4_linear",
        units="relative", channel_order="RGB", rgb=numbers(values, dimensions), masks=masks)
    result["logc4"] = dict(schema_version="1.0", stage="logc4_encode", domain="awg4_logc4",
        units="LogC4", channel_order="RGB", rgb=numbers([logc4(value) for value in values], dimensions),
        masks=deepcopy(masks), source_ids=cell_row(["S5-01", "S5-03"]))
    result["operation_order"] = cell_row(["observed_raw_reconstruction", "explicit_reference_normalization",
        "bilinear_demosaic", "explicit_white_balance", "assumed_camera_to_awg4", "logc4_encode"])
    return result


def make_result(*, mapped=False, mode="single", shape=(2, 3), pattern="RGGB", raw=None,
                physical=None, physical_known=None, clipping=None, sensor_changes=None,
                matrix=MATRIX, gains=GAINS):
    sensor = spatial.small_sensor(image=shape, pattern=pattern)
    sensor.update(gain_dn_per_e=2, black_level_dn=8)
    sensor.update(sensor_changes or {})
    configuration = sensor if mode == "single" else spatial.dual_config(sensor)
    if raw is None:
        raw = {"single": [0, 4, 8, 20, 40, 255]} if mode == "single" else \
              {"high_gain": [0, 1, 80, 120, 255, 255], "low_gain": [0, 3, 25, 35, 80, 1023]}
    result = color_fixture(typed_configuration(configuration, mode), raw, mode=mode,
                           physical=physical, clipping=clipping)
    if physical_known is not None:
        set_physical_knownness(result, physical_known, physical or [False] * math.prod(shape))
    return add_mapping(result, matrix, gains) if mapped else result


def write_bundle(directory, result, *, engine=None):
    """Encode the documented wire directly, including RGB's last-index order."""
    directory = Path(directory)
    directory.mkdir(parents=True, exist_ok=True)
    engine = deepcopy(typed.ENGINE if engine is None else engine)
    tree, data, count = typed.encode_result(dict(result, runtime=engine))
    del tree["fields"]["runtime"]

    def units(node, path):
        if node["kind"] in ("struct", "cell"):
            for key, child in node["fields" if node["kind"] == "struct" else "items"].items():
                units(child, path + "." + key)
        elif node["kind"] == "numeric":
            if path.endswith(".reference_e"):
                node["units"] = "logical" if node["class"] == "logical" else "electrons relative^-1"
            elif path in ("result.normalized.mosaic", "result.demosaic.rgb", "result.awg4.rgb"):
                node["units"] = "relative"
            elif path == "result.logc4.rgb":
                node["units"] = "LogC4"
            elif path.endswith(".support_radius_pixels"):
                node["units"] = "index/count"
    units(tree, "result")
    metadata = dict(format=FORMAT, schema_version="1.0", wire_version="typed-tree-v1", byte_order="little-endian",
        array_order="row-major", synthetic=True, calibrated_alev4=False, authentic_arriraw=False,
        parameter_classification="assumed", provenance=deepcopy(typed.SOURCE), runtime=engine,
        transform_source=deepcopy(TRANSFORM_SOURCE), source_binding=dict(kind="in_memory_observation"),
        payload=dict(name="data.bin", byte_count=len(data), sample_count=count, sha256=hashlib.sha256(data).hexdigest()),
        result=tree)
    (directory / "data.bin").write_bytes(data)
    write_metadata(directory, metadata)
    return metadata


def read_metadata(directory):
    return json.loads((Path(directory) / "color.json").read_text(encoding="utf-8"))


def write_metadata(directory, metadata):
    typed.write_json(Path(directory) / "color.json", metadata)


def replace_samples(directory, path, values, *, rehash=True):
    metadata = read_metadata(directory)
    node = tree_node(metadata, path)
    code = {"double": "d", "uint16": "H", "logical": "B"}[node["class"]]
    blob = struct.pack("<" + str(len(values)) + code, *values)
    if len(blob) != node["byte_count"]:
        raise ValueError("A corruption must retain the packed segment length")
    payload = Path(directory) / "data.bin"
    data = bytearray(payload.read_bytes())
    data[node["offset"]:node["offset"] + len(blob)] = blob
    payload.write_bytes(data)
    if rehash:
        metadata["payload"]["sha256"] = hashlib.sha256(data).hexdigest()
        write_metadata(directory, metadata)
    return metadata

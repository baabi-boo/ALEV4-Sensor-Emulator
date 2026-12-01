"""Independent, standard-library numerical oracle for Phase 5 artifacts.

This module implements the written contracts in ``docs/PHASE5_DESIGN.md`` and
the Section 4 ARRI definitions frozen in ``fixtures/phase5/sources.json``.
It never imports production MATLAB, generated artifacts, or an earlier Python
verifier. The fixture digests identify reviewed transcriptions, not camera
calibration. Matrix inverses are deliberately absent: the published forward
matrices are sufficient for the artifact pipeline.

Public API (all indices and nested lists use Python/C row-major order):

* ``logc4_encode(x)`` / ``logc4_decode(y)``: one finite real binary64 scalar.
  Both branches preserve signed range; direct-expression intermediate/result
  overflow raises ValueError. Values near zero may round together. No claim
  is made that every finite binary64 input has a supported finite evaluation.
* ``matrix3_vector(matrix, rgb, white_balance_gains=None)``: one column RGB
  vector. ``rgb_matrix(rgb, matrix, white_balance_gains=None)`` recursively
  applies it to any nonempty rectangular nested array with final extent 3.
  White balance precedes the matrix; exact zero coefficients have no support.
* ``awg4_to_xyz(rgb)`` / ``awg4_to_aces(rgb)`` use the full published D65 XYZ
  and already-CAT02-adapted ACES AP0 matrices without clipping.
* ``bilinear_bayer(mosaic, cfa_pattern, masks)`` returns ``{'rgb': ..., 'masks':
  ...}``. Mosaic and each input mask are H-by-W lists; each returned value is
  H-by-W-by-3. The minimum size is 2-by-2. Reflection is about sample centers.
* ``camera_to_awg4(rgb, matrix, white_balance_gains, masks)`` returns the same
  two-key layout; it requires explicit gains and an explicit matrix.
* ``propagate_matrix_masks(masks, matrix)`` propagates a three-channel mask
  array. ``combine_mask_states(states)`` combines scalar (usable, known, valid)
  triples over nonzero contributors; empty support is known-valid usable zero.
* ``reconstruct_single(raw_dn, configuration, reference_e=1)`` and
  ``merge_dual_gain(high_dn, low_dn, configuration)`` operate on scalar observed
  codes only. The merge result contains electrons, usable, weight_high,
  high_usable and low_usable. Complete sensor/schema/geometry validation belongs
  to the artifact reader; these helpers validate only consumed electronics,
  codes and merge bounds. No expected charge, noise, PRNU or dark model enters.
* ``normalize_electrons(e, reference_e)`` and
  ``reconstruction_mask_state(usable, physical_known, physical_saturated)``
  implement explicit scalar normalization and diagnostic knownness.
* ``load_sources()`` / ``load_reference_vectors()`` return newly parsed,
  checksum-verified dictionaries; ``canonical_json_bytes(value)`` implements
  the documented canonical serialization with exactly one trailing LF.

Masks must have exactly observed_usable, reconstruction_known and
reconstruction_valid keys, native bool leaves and exactly matching shapes.
Unknown validity bits must be false; valid implies usable and known. Lists and
tuples are accepted as arrays; output arrays are lists. Invalid inputs and
unsupported arithmetic raise ValueError. Bool is not accepted as numeric data.
The 10-million-value standalone bound is an allocation guard, not a throughput
claim. All functions are deterministic and consume no random samples.
"""

import hashlib
import json
import math
from pathlib import Path


SOURCE_PAYLOAD_SHA256 = "dba5bfc757fd871d5e68133b6fce75002f83c6d5d7c70d1864bda4ccd654f0c4"
REFERENCE_VECTORS_SHA256 = "072406d278800538bf2e05e6b8fe10874b9d5df320f920c4fbe8769324dbe5e0"
MAX_VALUES = 10_000_000
MASK_KEYS = ("observed_usable", "reconstruction_known", "reconstruction_valid")
_FIXTURE_ROOT = Path(__file__).resolve().parents[1] / "fixtures" / "phase5"


def canonical_json_bytes(value):
    """Canonical reviewed-payload bytes, including one final LF."""
    return (json.dumps(value, sort_keys=True, separators=(",", ":"),
                       ensure_ascii=True, allow_nan=False) + "\n").encode("utf-8")


def _unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError("Duplicate key in reference fixture")
        result[key] = value
    return result


def _load_fixture(name, expected):
    value = json.loads((_FIXTURE_ROOT / name).read_text(encoding="utf-8"),
                       object_pairs_hook=_unique_object)
    if hashlib.sha256(canonical_json_bytes(value)).hexdigest() != expected:
        raise ValueError("Reviewed reference fixture checksum mismatch: " + name)
    return value


def load_sources():
    return _load_fixture("sources.json", SOURCE_PAYLOAD_SHA256)


def load_reference_vectors():
    return _load_fixture("reference-vectors.json", REFERENCE_VECTORS_SHA256)


_SOURCES = load_sources()
AWG4_TO_XYZ = tuple(tuple(float(v) for v in row)
                    for row in _SOURCES["awg4_to_xyz_d65"])
AWG4_TO_ACES_AP0 = tuple(tuple(float(v) for v in row)
                         for row in _SOURCES["awg4_to_aces_ap0_cat02"])

# Section 4 software constants, evaluated independently of any MATLAB code.
LOGC4_A = (2.0 ** 18 - 16.0) / 117.45
LOGC4_B = 928.0 / 1023.0
LOGC4_C = 95.0 / 1023.0
LOGC4_S = (7.0 * math.log(2.0) * 2.0 ** (7.0 - 14.0 * LOGC4_C / LOGC4_B)
           / (LOGC4_A * LOGC4_B))
LOGC4_T = (2.0 ** (6.0 - 14.0 * LOGC4_C / LOGC4_B) - 64.0) / LOGC4_A


def _number(value, label="value"):
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        raise ValueError(label + " must be a real numeric scalar")
    try:
        result = float(value)
    except OverflowError as error:
        raise ValueError(label + " is outside binary64") from error
    if not math.isfinite(result):
        raise ValueError(label + " must be finite")
    return result


def _finite(value, label="arithmetic"):
    if not math.isfinite(value):
        raise ValueError(label + " overflow")
    return value


def _positive(value, label):
    result = _number(value, label)
    if result <= 0:
        raise ValueError(label + " must be positive")
    return result


def logc4_encode(linear):
    """Section 4 forward curve, with finite direct-expression policy."""
    x = _number(linear, "linear component")
    if x < LOGC4_T:
        return _finite((x - LOGC4_T) / LOGC4_S, "LogC4 encode")
    argument = _finite(LOGC4_A * x + 64.0, "LogC4 encode intermediate")
    return _finite((math.log2(argument) - 6.0) * LOGC4_B / 14.0 + LOGC4_C,
                   "LogC4 encode")


def logc4_decode(encoded):
    """Section 4 inverse curve; positive-branch exponent overflow rejects."""
    y = _number(encoded, "encoded component")
    if y < 0:
        return _finite(y * LOGC4_S + LOGC4_T, "LogC4 decode")
    exponent = _finite(14.0 * (y - LOGC4_C) / LOGC4_B + 6.0,
                       "LogC4 decode exponent")
    try:
        power = 2.0 ** exponent
    except OverflowError as error:
        raise ValueError("LogC4 decode intermediate overflow") from error
    return _finite((_finite(power, "LogC4 decode intermediate") - 64.0) / LOGC4_A,
                   "LogC4 decode")


def _shape(value, depth=0):
    if depth > 64:
        raise ValueError("Array nesting is too deep")
    if not isinstance(value, (list, tuple)):
        return ()
    if not value:
        raise ValueError("Array must be nonempty")
    child = _shape(value[0], depth + 1)
    if any(_shape(value[index], depth + 1) != child for index in range(1, len(value))):
        raise ValueError("Array must be rectangular")
    shape = (len(value),) + child
    if math.prod(shape) > MAX_VALUES:
        raise ValueError("Array exceeds the standalone sample limit")
    return shape


def _map_leaves(value, function):
    if isinstance(value, (list, tuple)):
        return [_map_leaves(item, function) for item in value]
    return function(value)


def _matrix(matrix):
    if _shape(matrix) != (3, 3):
        raise ValueError("Matrix must be 3-by-3")
    return [[_number(value, "matrix coefficient") for value in row]
            for row in matrix]


def _gains(gains):
    if gains is None:
        return [1.0, 1.0, 1.0]
    if _shape(gains) != (3,):
        raise ValueError("White-balance gains must be a length-three RGB vector")
    return [_positive(value, "white-balance gain") for value in gains]


def _scaled(value, scale, label):
    result = _finite(value * scale, label)
    if value != 0 and result == 0:
        raise ValueError(label + " erases a nonzero value through underflow")
    return result


def _dot(row, vector):
    total = 0.0
    for coefficient, component in zip(row, vector):
        term = _finite(coefficient * component, "matrix product")
        total = _finite(total + term, "matrix sum")
    return total


def _matrix_vector(matrix, vector, gains):
    balanced = [_scaled(_number(value, "RGB component"), gain, "white balance")
                for value, gain in zip(vector, gains)]
    return [_dot(row, balanced) for row in matrix]


def matrix3_vector(matrix, rgb, white_balance_gains=None):
    """Column-vector M * diag(gains) * RGB, retaining signed values."""
    coefficients, gains = _matrix(matrix), _gains(white_balance_gains)
    if _shape(rgb) != (3,):
        raise ValueError("RGB must be a length-three vector")
    return _matrix_vector(coefficients, rgb, gains)


def rgb_matrix(rgb, matrix, white_balance_gains=None):
    """Transform any rectangular nested RGB array; preserve its shape."""
    shape = _shape(rgb)
    if not shape or shape[-1] != 3:
        raise ValueError("RGB must have a final dimension of three")
    coefficients, gains = _matrix(matrix), _gains(white_balance_gains)

    def transform(value, rank):
        if rank == 1:
            return _matrix_vector(coefficients, value, gains)
        return [transform(item, rank - 1) for item in value]

    return transform(rgb, len(shape))


def awg4_to_xyz(rgb):
    return rgb_matrix(rgb, AWG4_TO_XYZ)


def awg4_to_aces(rgb):
    return rgb_matrix(rgb, AWG4_TO_ACES_AP0)


def _state(state):
    if not isinstance(state, (list, tuple)) or len(state) != 3:
        raise ValueError("A mask state has three boolean entries")
    if any(type(value) is not bool for value in state):
        raise ValueError("Mask entries must be native bool")
    usable, known, valid = state
    if valid and not (usable and known):
        raise ValueError("Valid reconstruction must be known and usable")
    return usable, known, valid


def combine_mask_states(states):
    """All usable/valid; known when any known-invalid or all known."""
    values = [_state(state) for state in states]
    usable = all(state[0] for state in values)
    known = (all(state[1] for state in values)
             or any(state[1] and not state[2] for state in values))
    valid = all(state[2] for state in values)
    return usable, known, valid


def _validate_masks(masks, shape):
    if not isinstance(masks, dict) or set(masks) != set(MASK_KEYS):
        raise ValueError("Masks must contain exactly the three declared keys")
    if any(_shape(masks[key]) != shape for key in MASK_KEYS):
        raise ValueError("Masks must have exactly the data shape")

    def check(planes, rank):
        if rank == 0:
            _state(planes)
        else:
            for index in range(len(planes[0])):
                check(tuple(plane[index] for plane in planes), rank - 1)

    check(tuple(masks[key] for key in MASK_KEYS), len(shape))


def propagate_matrix_masks(masks, matrix):
    """Apply the support of precisely nonzero matrix coefficients."""
    coefficients = _matrix(matrix)
    if not isinstance(masks, dict) or set(masks) != set(MASK_KEYS):
        raise ValueError("Masks must contain exactly the three declared keys")
    shape = _shape(masks[MASK_KEYS[0]])
    if not shape or shape[-1] != 3:
        raise ValueError("RGB masks must have a final dimension of three")
    _validate_masks(masks, shape)

    def transform(planes, rank):
        if rank == 1:
            states = [combine_mask_states(
                [tuple(plane[channel] for plane in planes)
                 for channel, coefficient in enumerate(row) if coefficient != 0])
                for row in coefficients]
            return [[state[key] for state in states] for key in range(3)]
        children = [transform(tuple(plane[index] for plane in planes), rank - 1)
                    for index in range(len(planes[0]))]
        return [[child[key] for child in children] for key in range(3)]

    values = transform(tuple(masks[key] for key in MASK_KEYS), len(shape))
    return dict(zip(MASK_KEYS, values))


def camera_to_awg4(rgb, matrix, white_balance_gains, masks):
    """Explicit assumed mapping; profile/provenance validation is external."""
    if white_balance_gains is None:
        raise ValueError("Camera mapping requires explicit white-balance gains")
    _validate_masks(masks, _shape(rgb))
    return {"rgb": rgb_matrix(rgb, matrix, white_balance_gains),
            "masks": propagate_matrix_masks(masks, matrix)}


def _reflect(index, length):
    # Only the radius-one Bayer stencil is needed: -1 -> 1; N -> N-2.
    if index < 0:
        return -index
    if index >= length:
        return 2 * (length - 1) - index
    return index


def bilinear_bayer(mosaic, cfa_pattern, masks):
    """Scalar parity-preserving interpolation with unchanged fixed weights."""
    shape = _shape(mosaic)
    if len(shape) != 2 or min(shape) < 2:
        raise ValueError("Bayer mosaic must be at least 2-by-2")
    height, width = shape
    if height * width * 3 > MAX_VALUES:
        raise ValueError("Demosaic exceeds the standalone sample limit")
    if cfa_pattern not in ("RGGB", "GRBG", "GBRG", "BGGR"):
        raise ValueError("Unsupported or missing Bayer pattern")
    _validate_masks(masks, shape)
    data = _map_leaves(mosaic, _number)

    def color(row, column):
        return cfa_pattern[2 * (row % 2) + column % 2]

    def contributors(row, column, target):
        own = color(row, column)
        if own == target:
            offsets = [(0, 0)]
        elif own != "G" and target != "G":
            offsets = [(-1, -1), (-1, 1), (1, -1), (1, 1)]
        else:
            offsets = [(dr, dc) for dr, dc in [(-1, 0), (1, 0), (0, -1), (0, 1)]
                       if color(row + dr, column + dc) == target]
        return [(_reflect(row + dr, height), _reflect(column + dc, width))
                for dr, dc in offsets]

    rgb = []
    output_masks = {key: [] for key in MASK_KEYS}
    for row in range(height):
        row_rgb = []
        row_masks = {key: [] for key in MASK_KEYS}
        for column in range(width):
            pixel, states = [], []
            for target in "RGB":
                support = contributors(row, column, target)
                if len(support) == 1:
                    value = data[row][column]
                else:
                    value = 0.0
                    for r, c in support:
                        value = _finite(value + data[r][c] / len(support),
                                        "bilinear sum")
                pixel.append(value)
                states.append(combine_mask_states(
                    [tuple(masks[key][r][c] for key in MASK_KEYS)
                     for r, c in support]))
            row_rgb.append(pixel)
            for index, key in enumerate(MASK_KEYS):
                row_masks[key].append([state[index] for state in states])
        rgb.append(row_rgb)
        for key in MASK_KEYS:
            output_masks[key].append(row_masks[key])
    return {"rgb": rgb, "masks": output_masks}


def normalize_electrons(electrons, reference_e):
    e = _number(electrons, "electrons")
    scale = _positive(reference_e, "reference_e")
    result = _finite(e / scale, "reference normalization")
    if e != 0 and result == 0:
        raise ValueError("Reference normalization erases nonzero electrons")
    return result


def reconstruction_mask_state(usable, physical_known, physical_saturated):
    if any(type(value) is not bool
           for value in (usable, physical_known, physical_saturated)):
        raise ValueError("Diagnostic states must be native bool")
    if physical_saturated and not physical_known:
        raise ValueError("Unknown physical saturation must have a false value bit")
    return (usable, not usable or physical_known,
            usable and physical_known and not physical_saturated)


def reconstruct_single(raw_dn, configuration, reference_e=1.0):
    """Observed DN -> electrons and relative mosaic; no sensor-physics model."""
    if not isinstance(configuration, dict):
        raise ValueError("Electronics configuration must be a dictionary")
    try:
        gain = _positive(configuration["gain_dn_per_e"], "gain_dn_per_e")
        black = _number(configuration["black_level_dn"], "black_level_dn")
        bits = _number(configuration["adc_bits"], "adc_bits")
    except KeyError as error:
        raise ValueError("Missing electronics configuration field") from error
    if not bits.is_integer() or not 1 <= bits <= 16:
        raise ValueError("ADC bits must be an integer from 1 through 16")
    maximum = 2 ** int(bits) - 1
    code = _number(raw_dn, "raw_dn")
    if not code.is_integer() or not 0 <= code <= maximum or not 0 <= black <= maximum:
        raise ValueError("RAW code or black offset outside configured ADC range")
    difference = code - black
    electrons = _finite(difference / gain, "observed electron reconstruction")
    if difference != 0 and electrons == 0:
        raise ValueError("Observed electron reconstruction underflow")
    return {"electrons": electrons,
            "mosaic": normalize_electrons(electrons, reference_e),
            "usable": 0 < code < maximum,
            "rail_low": code == 0, "rail_high": code == maximum}


def merge_dual_gain(high_dn, low_dn, configuration):
    """Unchanged scalar Phase 2 observable merge, with finite fallback."""
    if not isinstance(configuration, dict):
        raise ValueError("Dual configuration must be a dictionary")
    try:
        high = reconstruct_single(high_dn, configuration["high_gain"])
        low = reconstruct_single(low_dn, configuration["low_gain"])
        start = _number(configuration["merge"]["start_e"], "merge start")
        end = _number(configuration["merge"]["end_e"], "merge end")
    except (KeyError, TypeError) as error:
        raise ValueError("Missing dual electronics or merge configuration") from error
    if not 0 <= start < end:
        raise ValueError("Merge bounds require 0 <= start < end")
    if not high["usable"]:
        weight = 0.0
    elif not low["usable"]:
        weight = 1.0
    elif low["electrons"] <= start:
        weight = 1.0
    elif low["electrons"] >= end:
        weight = 0.0
    else:
        fraction = (low["electrons"] - start) / (end - start)
        weight = 1.0 - fraction * fraction * (3.0 - 2.0 * fraction)
    electrons = _finite(weight * high["electrons"] + (1.0 - weight) * low["electrons"],
                        "dual merge")
    return {"electrons": electrons, "usable": high["usable"] or low["usable"],
            "weight_high": weight, "high_usable": high["usable"],
            "low_usable": low["usable"]}

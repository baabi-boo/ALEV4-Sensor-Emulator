"""Independent source, arithmetic and handwritten-support tests for Phase 5.

No MATLAB code or generated MATLAB output supplies an expected value. Decimal
equations use 80 digits and exact decimal/rational constants. Forward and
inverse anchors are checked separately before round trips. Binary64 checks
use 3e-14 relative / 5e-16 absolute tolerance; source rounded-table checks use
half a unit in the last published decimal place instead.
"""

import copy
from decimal import Decimal as D, localcontext
import hashlib
import importlib.util
import itertools
import json
import math
from pathlib import Path
import random
import re
import sys
import tempfile
import unittest
from unittest.mock import patch


ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("phase5_reference", ROOT / "scripts/phase5_reference.py")
ref = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(ref)


def decimal_constants():
    """Source arithmetic, not rounded binary64 constants from the oracle."""
    with localcontext() as context:
        context.prec = 80
        a = (D(2) ** 18 - D(16)) / D("117.45")
        b, c = D(928) / D(1023), D(95) / D(1023)
        ln2 = D(2).ln()
        s = 7 * ln2 * ((7 - 14 * c / b) * ln2).exp() / (a * b)
        t = (((6 - 14 * c / b) * ln2).exp() - 64) / a
        return {"a": a, "b": b, "c": c, "s": s, "t": t}


def decimal_encode(value):
    with localcontext() as context:
        context.prec = 80
        p = decimal_constants()
        x = D(value)
        if x < p["t"]:
            return (x - p["t"]) / p["s"]
        return p["b"] * ((p["a"] * x + 64).ln() / D(2).ln() - 6) / 14 + p["c"]


def decimal_decode(value):
    with localcontext() as context:
        context.prec = 80
        p = decimal_constants()
        y = D(value)
        if y < 0:
            return y * p["s"] + p["t"]
        return (((14 * (y - p["c"]) / p["b"] + 6) * D(2).ln()).exp() - 64) / p["a"]


def decimal_solve(matrix, vector):
    """Independent pivoted elimination at the caller's Decimal precision."""
    rows = [[D(v) for v in row] + [D(value)] for row, value in zip(matrix, vector)]
    for column in range(3):
        pivot = max(range(column, 3), key=lambda index: abs(rows[index][column]))
        rows[column], rows[pivot] = rows[pivot], rows[column]
        divisor = rows[column][column]
        if not divisor:
            raise ValueError("Singular reference system")
        rows[column] = [value / divisor for value in rows[column]]
        for row in range(3):
            if row != column:
                factor = rows[row][column]
                rows[row] = [left - factor * right
                             for left, right in zip(rows[row], rows[column])]
    return [row[-1] for row in rows]


def masks_for(shape, state=(True, True, True)):
    def plane(value, dimensions):
        if not dimensions:
            return value
        return [plane(value, dimensions[1:]) for _ in range(dimensions[0])]
    return {key: plane(value, shape) for key, value in zip(ref.MASK_KEYS, state)}


class ReferenceAssertions(unittest.TestCase):
    def assert_number(self, actual, expected, relative=3e-14, absolute=5e-16):
        expected = float(expected)
        self.assertTrue(math.isclose(actual, expected, rel_tol=relative, abs_tol=absolute),
                        f"{actual!r} != {expected!r}")

    def assert_vector(self, actual, expected, **tolerances):
        self.assertEqual(len(actual), len(expected))
        for left, right in zip(actual, expected):
            self.assert_number(left, right, **tolerances)


class FrozenSourceTests(ReferenceAssertions):
    def test_fixtures_equal_canonical_document_payloads_and_pinned_digests(self):
        entries = (
            ("docs/PHASE5_SOURCES.md", "sources.json", "canonical_source_payload_sha256",
             ref.SOURCE_PAYLOAD_SHA256, ref.load_sources),
            ("docs/development/phase5/agent-reports/a002.md", "reference-vectors.json",
             "canonical_reference_vectors_sha256", ref.REFERENCE_VECTORS_SHA256,
             ref.load_reference_vectors),
        )
        for document, filename, label, digest, loader in entries:
            with self.subTest(filename=filename):
                text = (ROOT / document).read_text()
                blocks = re.findall(r"```json\n(.*?)\n```", text, re.S)
                self.assertEqual(len(blocks), 1)
                payload = json.loads(blocks[0])
                content = ref.canonical_json_bytes(payload)
                self.assertEqual((ROOT / "fixtures/phase5" / filename).read_bytes(), content)
                self.assertEqual(hashlib.sha256(content).hexdigest(), digest)
                self.assertEqual(re.search(label + r"=([a-f0-9]{64})", text).group(1), digest)
                self.assertEqual(loader(), payload)

    def test_modified_source_and_duplicate_keys_reject(self):
        source = ref.load_sources()
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source["curve"]["a"] = "(2^18-16)/117.44595"
            (root / "sources.json").write_bytes(ref.canonical_json_bytes(source))
            with patch.object(ref, "_FIXTURE_ROOT", root):
                with self.assertRaisesRegex(ValueError, "checksum"):
                    ref.load_sources()
                original = (ROOT / "fixtures/phase5/sources.json").read_text()
                duplicate = '{"specification_date":"2025-01-23",' + original[1:]
                (root / "sources.json").write_text(duplicate)
                with self.assertRaisesRegex(ValueError, "Duplicate"):
                    ref.load_sources()

    def test_high_precision_reference_anchors_reproduce_independently(self):
        anchors = ref.load_reference_vectors()
        with localcontext() as context:
            context.prec = 80
            for name, value in decimal_constants().items():
                self.assertLessEqual(abs(value - D(anchors["constants"][name])),
                                     abs(value) * D("6e-34"))
            for operation, function in (("encode", decimal_encode), ("decode", decimal_decode)):
                for argument, expected in anchors[operation]:
                    with self.subTest(operation=operation, argument=argument):
                        actual = function(argument)
                        self.assertLessEqual(abs(actual - D(expected)),
                                             max(abs(actual), D("1e-30")) * D("6e-34"))


class CurveTests(ReferenceAssertions):
    def test_binary64_constants_match_independent_exact_decimal_definitions(self):
        for name, expected in decimal_constants().items():
            self.assert_number(getattr(ref, "LOGC4_" + name.upper()), expected,
                               relative=3e-16, absolute=1e-17)

    def test_forward_anchors_separately(self):
        for argument, expected in ref.load_reference_vectors()["encode"]:
            with self.subTest(argument=argument):
                self.assert_number(ref.logc4_encode(float(argument)), expected)

    def test_inverse_anchors_separately(self):
        for argument, expected in ref.load_reference_vectors()["decode"]:
            with self.subTest(argument=argument):
                self.assert_number(ref.logc4_decode(float(argument)), expected)

    def test_appendix_b_rounded_neutral_table_has_decimal_precision_tolerance(self):
        # S5-03, Appendix B, printed p.10. These printed values are rounded.
        for linear, rounded_logc in ((0.0, 0.0929), (0.18, 0.2784), (469.8, 1.0)):
            self.assertLessEqual(abs(ref.logc4_encode(linear) - rounded_logc), 0.00005)
        self.assertLessEqual(abs(ref.logc4_decode(0.0) - (-0.0181)), 0.00005)
        self.assertLessEqual(abs(ref.logc4_decode(1.0) - 469.80), 0.005)
        for encoded, rounded_ap0 in ((0.0929, 0.0), (0.2784, 0.18), (0.0, -0.0181)):
            decoded = ref.logc4_decode(encoded)
            for component in ref.awg4_to_aces([decoded] * 3):
                self.assertLessEqual(abs(component - rounded_ap0), 0.00005)
        # Decoding rounded codes is not an exact inverse of the named neutral.
        self.assertGreater(abs(ref.logc4_decode(0.2784) - 0.18), 9e-6)
        self.assertGreater(abs(ref.logc4_decode(0.0929)), 1e-5)

    def test_join_and_representable_neighbors_have_correct_branches(self):
        t = ref.LOGC4_T
        points = [math.nextafter(t, -math.inf), t, math.nextafter(t, math.inf)]
        results = [ref.logc4_encode(x) for x in points]
        for x, y in zip(points, results):
            self.assert_number(y, decimal_encode(D.from_float(x)), relative=0, absolute=6e-17)
        self.assertLess(results[0], 0)
        self.assertEqual(results, sorted(results))
        subnormal = math.nextafter(0.0, 1.0)
        for y in (-subnormal, 0.0, subnormal):
            self.assert_number(ref.logc4_decode(y), decimal_decode(D.from_float(y)),
                               relative=0, absolute=8e-18)
        self.assert_number(ref.logc4_encode(0.0), D(95) / D(1023))

    def test_join_continuity_and_both_local_slopes(self):
        t, step = ref.LOGC4_T, 1e-7
        join = ref.logc4_encode(t)
        left_slope = (join - ref.logc4_encode(t - step)) / step
        right_slope = (ref.logc4_encode(t + step) - join) / step
        expected_slope = float(1 / decimal_constants()["s"])
        self.assert_number(left_slope, expected_slope, relative=1e-9)
        self.assert_number(right_slope, expected_slope, relative=5e-6)
        left_decode = (ref.logc4_decode(0.0) - ref.logc4_decode(-step)) / step
        right_decode = (ref.logc4_decode(step) - ref.logc4_decode(0.0)) / step
        self.assert_number(left_decode, decimal_constants()["s"], relative=1e-9)
        self.assert_number(right_decode, decimal_constants()["s"], relative=1e-6)

    def test_monotonic_signed_overrange_and_both_round_trip_directions(self):
        linear = sorted([-1000., -10., -1., -0.1, -0.02, ref.LOGC4_T, -0.01, 0.]
                        + [10.0 ** exponent for exponent in range(-10, 7)])
        encoded = [ref.logc4_encode(value) for value in linear]
        self.assertEqual(encoded, sorted(encoded))
        self.assertLess(encoded[0], 0)
        self.assertGreater(encoded[-1], 1)
        for x in linear:
            self.assert_number(ref.logc4_decode(ref.logc4_encode(x)), x)
        for y in (-100., -1., -0.01, 0., 0.05, 0.1, 0.2784, 0.5, 1., 2., 10., 60.):
            self.assert_number(ref.logc4_encode(ref.logc4_decode(y)), y)

    def test_supported_large_values_have_independent_forward_inverse_checks(self):
        # Deliberately separated from round trips and from rounded edge limits.
        for x in (-1e300, 1e300):
            self.assert_number(ref.logc4_encode(x), decimal_encode(D.from_float(x)))
        for y in (-1e300, 60.0):
            self.assert_number(ref.logc4_decode(y), decimal_decode(D.from_float(y)),
                               relative=1e-13)

    def test_nonfinite_nonreal_and_intermediate_overflow_reject(self):
        for invalid in (True, False, None, "0.18", 1j, [], float("nan"), math.inf, -math.inf,
                        10 ** 1000):
            for function in (ref.logc4_encode, ref.logc4_decode):
                with self.subTest(invalid=repr(invalid)[:40], function=function.__name__):
                    with self.assertRaises(ValueError):
                        function(invalid)
        for value in (sys.float_info.max, -sys.float_info.max):
            with self.assertRaisesRegex(ValueError, "overflow"):
                ref.logc4_encode(value)
        for value in (66.1, 67.0, sys.float_info.max):
            with self.assertRaisesRegex(ValueError, "overflow"):
                ref.logc4_decode(value)
        # At 66.1 the mathematical final result fits: the direct exponential
        # intermediate does not. This pins policy without a guessed endpoint.
        self.assertLess(decimal_decode("66.1"), D.from_float(sys.float_info.max))

    def test_wrong_curve_models_are_distinguished(self):
        a, b, c, s, t = (getattr(ref, "LOGC4_" + name) for name in "ABCST")
        self.assertGreater(abs((-0.01 - t) / s - ref.logc4_encode(-0.01)), 0.01)
        with self.assertRaises(ValueError):
            math.log2(a * (-1.0) + 64)
        self.assertTrue(math.isfinite(ref.logc4_encode(-1.0)))
        wrong_base = (math.log10(a * 0.18 + 64) - 6) * b / 14 + c
        wrong_constant = (math.log2(((2 ** 18 - 16) / 117.44595) * 0.18 + 64) - 6) * b / 14 + c
        self.assertGreater(abs(wrong_base - ref.logc4_encode(0.18)), 0.1)
        self.assertGreater(abs(wrong_constant - ref.logc4_encode(0.18)), 1e-6)
        self.assertGreater(abs(ref.logc4_encode(0.36) - ref.logc4_encode(0.18)), 0.05)
        self.assertGreater(abs(ref.logc4_encode(0.0) - ref.logc4_encode(-1.0)), 8.0)
        self.assertGreater(abs((0.05 * s + t) - ref.logc4_decode(0.05)), 0.001)


class MatrixTests(ReferenceAssertions):
    def test_primary_derived_xyz_matrix_agrees_with_published_decimals(self):
        sources = ref.load_sources()
        with localcontext() as context:
            context.prec = 80
            primaries = [[D(x), D(y)] for x, y in sources["awg4_xy"]]
            columns = [[x / y, D(1), (1 - x - y) / y] for x, y in primaries]
            basis = [list(row) for row in zip(*columns)]
            xw, yw = map(D, sources["d65_xy"])
            white = [xw / yw, D(1), (1 - xw - yw) / yw]
            scales = decimal_solve(basis, white)
            published = [[D(v) for v in row] for row in sources["awg4_to_xyz_d65"]]
            for row in range(3):
                for column in range(3):
                    derived = basis[row][column] * scales[column]
                    self.assertLess(abs(derived - published[row][column]), D("1.1e-16"))
                    self.assert_number(ref.AWG4_TO_XYZ[row][column], derived,
                                       relative=3e-16, absolute=2e-16)

    def test_basis_vectors_are_columns_and_negative_components_survive(self):
        sources = ref.load_sources()
        for function, key in ((ref.awg4_to_xyz, "awg4_to_xyz_d65"),
                              (ref.awg4_to_aces, "awg4_to_aces_ap0_cat02")):
            for channel in range(3):
                basis = [float(index == channel) for index in range(3)]
                self.assert_vector(function(basis), [row[channel] for row in sources[key]],
                                   relative=0, absolute=0)
        self.assertLess(ref.awg4_to_xyz([0, 0, 1])[1], 0)
        self.assertLess(ref.awg4_to_aces([0, 0, 1])[1], 0)
        self.assertLess(ref.awg4_to_aces([1, 0, 0])[2], 0)
        self.assertLess(ref.awg4_to_aces([0, 1, 0])[2], 0)

    def test_neutral_signed_and_overrange_vectors_from_source_audit(self):
        # Independent scalar products printed in a002, using published digits.
        anchors = (
            ([1, 1, 1], ["0.950455927051671604", "1.000000000000000035", "1.089057750759878429"],
             ["1.000000000000000180", "0.999999999999999818", "0.999999999999999928"]),
            ([0.18] * 3, ["0.17108206686930088872", "0.18000000000000000630", "0.19603039513677811722"],
             ["0.18000000000000003240", "0.17999999999999996724", "0.17999999999999998704"]),
            ([-1, 0.5, 2], ["-0.4083035498740474885", "0.0642108717199159215", "2.178115501519756858"],
             ["-0.469506268538837659", "0.486438111434354224", "2.0027811222777557255"]),
        )
        for rgb, xyz, aces in anchors:
            self.assert_vector(ref.awg4_to_xyz(rgb), xyz)
            self.assert_vector(ref.awg4_to_aces(rgb), aces)

    def test_derived_inverse_coefficients_and_both_multiplication_orders(self):
        # Derived (not separately published) 18-decimal tables from a002.
        inverse_tables = (
            ("awg4_to_xyz_d65", [
                ["1.509215472242108931", "-0.250597345204379982", "-0.168811475294073072"],
                ["-0.491545451660618932", "1.361245545929350740", "0.097282942013729026"],
                ["0", "0", "0.918224951158247271"]]),
            ("awg4_to_aces_ap0_cat02", [
                ["1.331748922051992428", "-0.191041831151284855", "-0.140707090900707858"],
                ["-0.001081026063187816", "0.992818721501261530", "0.008262304561926467"],
                ["0.000663988214432721", "0.000751513727048606", "0.998584498058518745"]]),
        )
        with localcontext() as context:
            context.prec = 80
            for key, table in inverse_tables:
                source = [[D(v) for v in row] for row in ref.load_sources()[key]]
                columns = [decimal_solve(source, [int(i == j) for i in range(3)]) for j in range(3)]
                inverse = [list(row) for row in zip(*columns)]
                for row in range(3):
                    for column in range(3):
                        self.assertLess(abs(inverse[row][column] - D(table[row][column])), D("5.1e-19"))
                forward64 = [[float(value) for value in row] for row in source]
                inverse64 = [[float(value) for value in row] for row in inverse]
                for left, right in ((forward64, inverse64), (inverse64, forward64)):
                    for column in range(3):
                        product = ref.matrix3_vector(left, [row[column] for row in right])
                        self.assert_vector(product, [int(row == column) for row in range(3)],
                                           relative=0, absolute=4e-16)

    def test_nested_shape_white_balance_order_and_singular_forward_mapping(self):
        matrix = [[1, 2, 0], [0, 1, 1], [0, 0, 1]]
        rgb = [[[1, 10, 100], [-1, -10, -100]]]
        expected = [[[62, 430, 400], [-62, -430, -400]]]
        self.assertEqual(ref.rgb_matrix(rgb, matrix, [2, 3, 4]), expected)
        result = ref.camera_to_awg4(rgb, matrix, [2, 3, 4], masks_for((1, 2, 3)))
        self.assertEqual(result["rgb"], expected)
        self.assertEqual(ref.rgb_matrix([1, 2, 3], [[1, 0, 0], [1, 0, 0], [0, 0, 0]]),
                         [1, 1, 0])

    def test_matrix_support_masks_and_exact_zero_rows(self):
        masks = {"observed_usable": [True, True, False],
                 "reconstruction_known": [True, False, True],
                 "reconstruction_valid": [True, False, False]}
        matrix = [[1, 0, 0], [0, 1, 1], [0, 0, 0]]
        self.assertEqual(ref.propagate_matrix_masks(masks, matrix),
                         {"observed_usable": [True, False, True],
                          "reconstruction_known": [True, True, True],
                          "reconstruction_valid": [True, False, True]})
        tiny = math.nextafter(0.0, 1.0)
        matrix = [[-0.0, tiny, 0], [1, 0, 0], [0, 0, 0]]
        mapped = ref.camera_to_awg4([1, 0.1, 2], matrix, [1, 1, 1], masks)
        self.assertEqual(mapped["rgb"][0], 0)  # Product underflow is allowed.
        self.assertFalse(mapped["masks"]["reconstruction_known"][0])
        self.assertTrue(mapped["masks"]["reconstruction_valid"][1])
        self.assertTrue(mapped["masks"]["reconstruction_valid"][2])

    def test_wrong_matrix_orientation_channels_reapplication_and_operation_order(self):
        x = [-1, 0.5, 2]
        correct = ref.awg4_to_xyz(x)
        transposed = ref.rgb_matrix(x, list(zip(*ref.AWG4_TO_XYZ)))
        self.assertGreater(max(abs(a - b) for a, b in zip(correct, transposed)), 0.1)
        reversed_channels = ref.awg4_to_xyz(list(reversed(x)))
        self.assertGreater(max(abs(a - b) for a, b in zip(correct, reversed_channels)), 0.1)
        aces = ref.awg4_to_aces(x)
        self.assertGreater(max(abs(a - b) for a, b in zip(aces, ref.awg4_to_aces(aces))), 0.1)
        encoded = [0.1, 0.5, 0.9]
        right = ref.awg4_to_xyz([ref.logc4_decode(value) for value in encoded])
        wrong = [ref.logc4_decode(value) for value in ref.awg4_to_xyz(encoded)]
        self.assertGreater(max(abs(a - b) for a, b in zip(right, wrong)), 1.0)

    def test_matrix_validation_finite_arithmetic_and_scale_underflow(self):
        identity = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]
        for invalid in ([1, 2], [[1, 2, 3], [4]], [], [True, 0, 1], [math.inf, 0, 1]):
            with self.assertRaises(ValueError):
                ref.rgb_matrix(invalid, identity)
        for matrix in ([[1, 2, 3]], [[math.nan, 0, 0], [0, 1, 0], [0, 0, 1]]):
            with self.assertRaises(ValueError):
                ref.rgb_matrix([1, 2, 3], matrix)
        with self.assertRaisesRegex(ValueError, "overflow"):
            ref.matrix3_vector([[2, -2, 0], [0, 1, 0], [0, 0, 1]],
                               [sys.float_info.max, sys.float_info.max, 0])
        with self.assertRaisesRegex(ValueError, "overflow"):
            ref.matrix3_vector([[1, 1, -1], [0, 0, 0], [0, 0, 0]],
                               [sys.float_info.max] * 3)
        with self.assertRaisesRegex(ValueError, "underflow"):
            ref.matrix3_vector(identity, [math.nextafter(0.0, 1.0), 1, 1], [0.1, 1, 1])
        with self.assertRaisesRegex(ValueError, "explicit"):
            ref.camera_to_awg4([1, 2, 3], identity, None, masks_for((3,)))


class BayerAndMaskTests(ReferenceAssertions):
    def test_all_four_two_by_two_phases_have_handwritten_answers(self):
        expected = {
            "RGGB": [[[1, 3, 8], [1, 2, 8]], [[1, 4, 8], [1, 3, 8]]],
            "BGGR": [[[8, 3, 1], [8, 2, 1]], [[8, 4, 1], [8, 3, 1]]],
            "GRBG": [[[2, 1, 4], [2, 4.5, 4]], [[2, 4.5, 4], [2, 8, 4]]],
            "GBRG": [[[4, 1, 2], [4, 4.5, 2]], [[4, 4.5, 2], [4, 8, 2]]],
        }
        for pattern, rgb in expected.items():
            result = ref.bilinear_bayer([[1, 2], [4, 8]], pattern, masks_for((2, 2)))
            self.assertEqual(result["rgb"], rgb)
            self.assertEqual(result["masks"], masks_for((2, 2, 3)))

    def test_odd_nonsquare_reflection_ramp_and_own_samples(self):
        mosaic = [[10 * row + column for column in range(5)] for row in range(3)]
        result = ref.bilinear_bayer(mosaic, "RGGB", masks_for((3, 5)))["rgb"]
        self.assertEqual(result[0][0], [0, 5.5, 11])
        self.assertEqual(result[0][4], [4, 8.5, 13])
        self.assertEqual(result[2][0], [20, 15.5, 11])
        self.assertEqual(result[2][4], [24, 18.5, 13])
        self.assertEqual(result[1][2], [12, 12, 12])
        for row in range(3):
            for column in range(5):
                channel = "RGB".index("RGGB"[2 * (row % 2) + column % 2])
                self.assertEqual(result[row][column][channel], mosaic[row][column])

    def test_channel_constant_and_isolated_fields_all_patterns_and_sizes(self):
        for pattern, shape in itertools.product(("RGGB", "GRBG", "GBRG", "BGGR"),
                                                 ((2, 7), (3, 5), (5, 3))):
            for rgb in ((-2, 3, 11), (1, 0, 0), (0, 1, 0), (0, 0, 1)):
                mosaic = [[rgb["RGB".index(pattern[2 * (row % 2) + column % 2])]
                           for column in range(shape[1])] for row in range(shape[0])]
                result = ref.bilinear_bayer(mosaic, pattern, masks_for(shape))
                for row in result["rgb"]:
                    self.assertEqual(row, [list(rgb)] * shape[1])

    def test_red_impulse_has_handwritten_bilinear_support(self):
        mosaic = [[0] * 5 for _ in range(5)]
        mosaic[2][2] = 1
        red = [[0, 0, 0, 0, 0], [0, 0.25, 0.5, 0.25, 0],
               [0, 0.5, 1, 0.5, 0], [0, 0.25, 0.5, 0.25, 0], [0, 0, 0, 0, 0]]
        rgb = ref.bilinear_bayer(mosaic, "RGGB", masks_for((5, 5)))["rgb"]
        self.assertEqual([[pixel[0] for pixel in row] for row in rgb], red)
        self.assertTrue(all(pixel[1:] == [0, 0] for row in rgb for pixel in row))

    def test_crop_adjusted_parity_agrees_where_full_support_is_retained(self):
        mosaic = [[row * row - 3 * column + row * column for column in range(9)] for row in range(7)]
        full = ref.bilinear_bayer(mosaic, "RGGB", masks_for((7, 9)))["rgb"]
        # Odd row/column offset turns RGGB into BGGR. Compare interior only.
        crop = [row[1:8] for row in mosaic[1:6]]
        rgb = ref.bilinear_bayer(crop, "BGGR", masks_for((5, 7)))["rgb"]
        for row in range(1, 4):
            for column in range(1, 6):
                self.assertEqual(rgb[row][column], full[row + 1][column + 1])

    def test_unknown_and_known_invalid_contributors_use_fixed_weights(self):
        masks = masks_for((2, 2))
        masks["reconstruction_known"][0][1] = False
        masks["reconstruction_valid"][0][1] = False
        result = ref.bilinear_bayer([[1, 2], [4, 8]], "RGGB", masks)
        self.assertEqual(result["masks"]["reconstruction_known"],
                         [[[True, False, True], [True, False, True]],
                          [[True, True, True], [True, False, True]]])
        masks["observed_usable"][1][0] = False
        masks["reconstruction_valid"][1][0] = False
        result = ref.bilinear_bayer([[1, 2], [4, 8]], "RGGB", masks)
        self.assertEqual(result["rgb"][0][0], [1, 3, 8])
        self.assertFalse(result["masks"]["observed_usable"][0][0][1])
        self.assertTrue(result["masks"]["reconstruction_known"][0][0][1])
        self.assertFalse(result["masks"]["reconstruction_valid"][0][0][1])
        self.assertNotEqual(result["rgb"][0][0][1], 2)  # Dropping invalid 4s is wrong.
        self.assertNotEqual(result["rgb"][0][0][1], 4)  # Dropping unknown 2s is wrong.

    def test_scalar_mask_truth_table_and_empty_support(self):
        valid, unknown, invalid = (True, True, True), (True, False, False), (False, True, False)
        for states, expected in (
            ([], valid), ([valid], valid), ([unknown], unknown),
            ([valid, unknown], unknown), ([unknown, invalid], invalid),
            ([valid, invalid], invalid), ([(True, True, False), unknown], (True, True, False)),
        ):
            self.assertEqual(ref.combine_mask_states(states), expected)
        for state in ((True, False, True), (False, True, True), (1, True, True)):
            with self.assertRaises(ValueError):
                ref.combine_mask_states([state])

    def test_shape_mask_and_range_errors_reject_before_rgb_allocation(self):
        for mosaic in ([[1, 2]], [[1], [2]], [[1, 2], [3]], [], [[math.inf, 2], [3, 4]]):
            with self.assertRaises(ValueError):
                ref.bilinear_bayer(mosaic, "RGGB", masks_for((2, 2)))
        with self.assertRaises(ValueError):
            ref.bilinear_bayer([[1, 2], [3, 4]], "RGBG", masks_for((2, 2)))
        mutations = (
            lambda masks: masks.update(extra=[[True] * 2] * 2),
            lambda masks: masks.pop("observed_usable"),
            lambda masks: masks.update(observed_usable=[[True]]),
            lambda masks: masks["observed_usable"][0].__setitem__(0, 1),
            lambda masks: masks["reconstruction_known"][0].__setitem__(0, False),
        )
        for mutate in mutations:
            masks = masks_for((2, 2))
            mutate(masks)
            with self.assertRaises(ValueError):
                ref.bilinear_bayer([[1, 2], [3, 4]], "RGGB", masks)
        with patch.object(ref, "MAX_VALUES", 10):
            with self.assertRaisesRegex(ValueError, "limit"):
                ref.bilinear_bayer([[1, 2], [3, 4]], "RGGB", masks_for((2, 2)))


class ObservedReconstructionTests(ReferenceAssertions):
    def setUp(self):
        self.single = {"gain_dn_per_e": 2, "black_level_dn": 16.5, "adc_bits": 8}
        self.dual = {"high_gain": {"gain_dn_per_e": 4, "black_level_dn": 16, "adc_bits": 12},
                     "low_gain": {"gain_dn_per_e": 1, "black_level_dn": 16, "adc_bits": 12},
                     "merge": {"start_e": 100, "end_e": 200}}

    def test_fractional_black_offset_signed_single_and_both_rails(self):
        self.assertEqual(ref.reconstruct_single(17, self.single, 4),
                         {"electrons": 0.25, "mosaic": 0.0625, "usable": True,
                          "rail_low": False, "rail_high": False})
        self.assertEqual(ref.reconstruct_single(16, self.single, 4)["mosaic"], -0.0625)
        self.assertTrue(ref.reconstruct_single(0, self.single)["rail_low"])
        self.assertTrue(ref.reconstruct_single(255, self.single)["rail_high"])
        self.assertFalse(ref.reconstruct_single(0, self.single)["usable"])

    def test_dual_low_observation_selects_analytical_smoothstep(self):
        midpoint = ref.merge_dual_gain(496, 166, self.dual)  # E_high=120, E_low=150.
        self.assertEqual(midpoint["weight_high"], 0.5)
        self.assertEqual(midpoint["electrons"], 135)
        self.assertTrue(midpoint["usable"])
        quarter = ref.merge_dual_gain(496, 141, self.dual)
        self.assertEqual(quarter["weight_high"], 0.84375)
        self.assertEqual(quarter["electrons"], 120.78125)
        self.assertEqual(ref.merge_dual_gain(496, 116, self.dual)["weight_high"], 1)
        self.assertEqual(ref.merge_dual_gain(496, 216, self.dual)["weight_high"], 0)
        wrong_weight = 1 - 0.2 ** 2 * (3 - 2 * 0.2)  # Using high observation is wrong.
        self.assertGreater(abs(wrong_weight * 120 + (1 - wrong_weight) * 150 - 135), 10)

    def test_dual_rails_select_finite_fallback_without_claiming_physical_validity(self):
        for high_dn, low_dn, electrons, weight, usable in (
            (496, 0, 120, 1, True), (4095, 166, 150, 0, True),
            (0, 4095, 4079, 0, False), (4095, 0, -16, 0, False),
            (15, 15, -0.25, 1, True),
        ):
            result = ref.merge_dual_gain(high_dn, low_dn, self.dual)
            self.assertEqual((result["electrons"], result["weight_high"], result["usable"]),
                             (electrons, weight, usable))

    def test_knownness_comes_from_usable_and_physical_diagnostics(self):
        for usable, known, saturated, expected in (
            (True, False, False, (True, False, False)),
            (False, False, False, (False, True, False)),
            (True, True, False, (True, True, True)),
            (True, True, True, (True, True, False)),
            (False, True, False, (False, True, False)),
        ):
            self.assertEqual(ref.reconstruction_mask_state(usable, known, saturated), expected)
        with self.assertRaises(ValueError):
            ref.reconstruction_mask_state(True, False, True)
        with self.assertRaises(ValueError):
            ref.reconstruction_mask_state(1, False, False)

    def test_reconstruction_invalid_codes_config_and_normalization_reject(self):
        for code in (-1, 256, 1.5, True, math.nan):
            with self.assertRaises(ValueError):
                ref.reconstruct_single(code, self.single)
        for field, value in (("gain_dn_per_e", 0), ("gain_dn_per_e", math.inf),
                             ("adc_bits", 0), ("adc_bits", 2.5), ("black_level_dn", 256)):
            config = dict(self.single, **{field: value})
            with self.assertRaises(ValueError):
                ref.reconstruct_single(1, config)
        for reference in (0, -1, math.inf, True):
            with self.assertRaises(ValueError):
                ref.normalize_electrons(1, reference)
        with self.assertRaisesRegex(ValueError, "overflow"):
            ref.normalize_electrons(sys.float_info.max, 0.5)
        with self.assertRaisesRegex(ValueError, "erases"):
            ref.normalize_electrons(math.nextafter(0.0, 1.0), 2)
        for merge in ({"start_e": 1, "end_e": 1}, {"start_e": -1, "end_e": 2}, {}):
            with self.assertRaises(ValueError):
                ref.merge_dual_gain(496, 166, dict(self.dual, merge=merge))

    def test_inputs_are_unchanged_and_random_state_is_not_consumed(self):
        mosaic = [[1, -2], [3, 4]]
        masks = masks_for((2, 2))
        before = copy.deepcopy((mosaic, masks, self.single, self.dual))
        state = random.getstate()
        ref.bilinear_bayer(mosaic, "RGGB", masks)
        ref.reconstruct_single(17, self.single, 4)
        ref.merge_dual_gain(496, 166, self.dual)
        ref.awg4_to_xyz([1, -2, 3])
        ref.logc4_decode(0.5)
        with self.assertRaises(ValueError):
            ref.logc4_encode(math.inf)
        self.assertEqual((mosaic, masks, self.single, self.dual), before)
        self.assertEqual(random.getstate(), state)


if __name__ == "__main__":
    unittest.main()

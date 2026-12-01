# Phase 5: develop synthetic Bayer observations

Phase 5 adds deterministic post-capture development to the existing sensor
model. It reconstructs signed electrons from recorded single- or dual-gain
codes, divides by an explicit electron reference, demosaics to linear camera
RGB, and optionally applies a declared assumed camera-to-AWG4 mapping followed
by the published LogC4 curve. Display previews are separate outputs.

The implementation and acceptance runner are present and under integration;
complete clean-source Phase 5 acceptance remains pending. The
[development record](development/phase5/README.md) identifies executed checks;
a working example is not complete release acceptance.
The [numerical contract](PHASE5_DESIGN.md), [source register](PHASE5_SOURCES.md),
and [artifact contract](PHASE5_ARTIFACTS.md) define exact interfaces and limits.
All camera mappings and normalization choices here are assumed. Native MATLAB
execution and real ALEV4 color calibration remain unverified.

## Start with a small working example

Run from the repository root in GNU Octave:

```matlab
addpath('matlab');
setup_project(false);
fixtures = alev4.phase5Fixtures();
input = fixtures(2);  % A noiseless three-band RGGB flat.
color = alev4.developSyntheticRaw( ...
    input.result, input.profile, input.configuration);
camera_rgb = color.demosaic.rgb;
linear_awg4 = color.awg4.rgb;
logc4 = color.logc4.rgb;
preview = alev4.renderColorPreview(color, input.preview_options);
```

`setup_project(false)` loads the standalone core. Full acceptance uses
`setup_project(true)` through its runner and requires the pinned ISETCam
checkout and image package. The fixture values deliberately use tiny images;
they are reproducible mathematical examples rather than camera measurements.

Every RGB cube is `height × width × 3` in R, G, B order. Scientific stages
retain signed binary64 values, including negative values and values above one.
Use the returned domain and masks along with the values. A finite number does
not imply a physically recoverable observation.

## Create an explicit profile

A profile always needs a positive, finite `reference_e`: the number of
electrons corresponding to one camera-linear unit. The library does not infer
it from full well, the ADC maximum, EI, the image maximum, or an image average.

```matlab
unmapped = alev4.createColorProfile(struct('reference_e', 512));
color = alev4.developSyntheticRaw( ...
    input.result, unmapped, input.configuration);
assert(isempty(color.awg4) && isempty(color.logc4));
assert(strcmp(color.demosaic.domain, 'camera_rgb_linear'));
```

An unmapped result ends at camera RGB. To request AWG4, supply every mapping
field explicitly, even when the chosen matrix is an identity:

```matlab
mapping = struct( ...
    'matrix_camera_to_awg4', eye(3), ...
    'white_balance_gains', [1 1 1], ...
    'input_domain', 'camera_rgb_linear', ...
    'output_domain', 'awg4_linear', ...
    'channel_order', 'RGB', ...
    'matrix_convention', 'column_vector', ...
    'illuminant_assumption', 'Synthetic example; no measured illuminant fit', ...
    'reference_white_assumption', 'Assumed camera RGB to AWG4 correspondence', ...
    'source_ids', {{'ASSUMED-EXAMPLE-v1'}}, ...
    'parameter_classification', 'assumed');
profile = alev4.createColorProfile(struct( ...
    'reference_e', 512, 'mapping', mapping));
color = alev4.developSyntheticRaw( ...
    input.result, profile, input.configuration);
```

The operation is white balance first, then column-vector matrix multiplication:
`awg4 = M * (gains .* camera_rgb)` at each pixel. No automatic white balance,
exposure adjustment, camera fitting, or inverse is introduced. A singular
forward matrix is allowed; it makes no reversibility claim. The mapping source
IDs describe the caller's assumption and do not establish calibration.

## Choose the observed input explicitly

`developSyntheticRaw(result, profile, configuration)` accepts legacy direct
single/dual results or a minimal observed-code structure with its complete
configuration. For single gain, a minimal observation is
`struct('raw_dn', uint16_codes)`. Dual gain supplies `high_gain.raw_dn` and
`low_gain.raw_dn`. Legacy direct results and these minimal structures do not
carry their complete configuration, so the third argument is required. A
direct structure that explicitly retains `configuration` can use two arguments.

Spatial and enabled structured envelopes carry their configuration and can
use two arguments. An optional third configuration must agree with the retained
configuration after normal validation and canonicalization. For an
enabled structured spatial result, the selected observation is `.readout`;
the retained `.spatial_baseline` is verification history. Geometry and the
crop-adjusted Bayer pattern remain attached to the normalized result.

Single gain uses `(double(raw_dn) - black_level_dn) / gain_dn_per_e`.
Dual gain recomputes the existing observable-channel `mergeDualGain` policy.
Both then divide reconstructed electrons by `reference_e`. Retained PRNU,
dark expectations, electronic offsets, component draws, and noiseless charge
are never used to correct these recorded observations.

`normalizeSyntheticRaw(result, profile, configuration)` and
`demosaicBayerLinear(mosaic, descriptor)` are also callable separately; the
normalizer has the same configuration rules as the composite developer.
The demosaic descriptor contains exactly `cfa_pattern`, `observed_usable`,
`reconstruction_known`, and `reconstruction_valid`. The three masks must be
logical arrays with exactly the mosaic's shape. It supports
RGGB, BGGR, GRBG, and GBRG, requires at least two rows and columns, and uses
fixed bilinear weights with reflection about edge sample centers. It preserves
the measured sample in its own channel. Invalid contributors retain their
weights; there is no repair or renormalization.

## Read masks with the values

The following fields belong to `color.normalized.masks`:

| Mask | Meaning |
| --- | --- |
| `observed_usable` | The single recorded code avoids both ADC rails, or at least one dual-gain path does. |
| `physical_saturation_known` | Physical-well diagnostic evidence exists for this sample. |
| `physical_saturated` | The known physical-well diagnostic reports saturation. |
| `reconstruction_known` | The valid/invalid reconstruction state is established. |
| `reconstruction_valid` | The observation is usable and known not to have lost charge at physical full well. |

The input diagnostic is named `full_well_saturated`; normalization records it
as `physical_saturated`. The normalized stage retains path-specific ADC
clipping evidence and its knownness under `masks.paths`, separately from
conservative rail usability. A RAW pair without simulation diagnostics records
unknown physical state. Missing evidence never becomes a claim that saturation
did not occur.

Demosaic and later color stages retain the three masks `observed_usable`,
`reconstruction_known`, and `reconstruction_valid`. Demosaic propagates them
over its fixed support. A known invalid contributor makes the output known
invalid; otherwise all contributors
must be known before the result is known. Matrix outputs use every input
channel whose coefficient is exactly nonzero. An all-zero matrix row is a known
valid zero independent of the input channels. LogC4 preserves the mapped masks.

## Published transforms without a sensor simulation

The published AWG4 matrices and LogC4 curve are useful for analytical vectors:

```matlab
awg4 = [0 0 0; .18 .18 .18; 1 0 0; -.01 .5 2];
xyz_d65 = alev4.awg4ToXYZ(awg4);
aces_ap0 = alev4.awg4ToACES(awg4);
encoded = alev4.logC4Encode(awg4);
decoded = alev4.logC4Decode(encoded);
```

Matrix helpers accept real finite arrays whose last dimension has length
three. LogC4 helpers preserve input shape and use the specified signed
piecewise software curve, without clamping or EI scaling. Encoding arbitrary
camera RGB with the curve alone does not make those samples AWG4/LogC4 color.
The published AWG4-to-ACES AP0 matrix already contains its chromatic adaptation;
do not apply a second adaptation. See the [source register](PHASE5_SOURCES.md)
for the exact reviewed specification, constants, matrices, and reference vectors.

## Export and read a retained color result

Use a fresh destination whose parent already exists:

```matlab
if ~isfolder('outputs'), mkdir('outputs'); end
alev4.exportColorBundle(color, 'outputs/my-color');
[restored, manifest] = alev4.readColorBundle('outputs/my-color');
assert(isequaln(restored, color));
```

The ordinary bundle contains exactly `color.json` and `data.bin` and identifies
itself as `ALEV4-SYNTHETIC-COLOR`. The typed payload retains complete observed
inputs, configuration, profile, geometry, stages, masks, shapes, units, and
domains. It uses little-endian binary64/uint16/logical values and C row-major
order, including RGB cubes. Existing destinations reject without overwrite.

Profile character-row bounds alone do not guarantee exportable text. The
color wire requires valid Unicode/UTF-8 and preserves the recorded runtime's
native character extent. Use correctly encoded ordinary text or decode
explicit UTF-8 bytes, for example:

```matlab
mapping.illuminant_assumption = native2unicode(uint8([195 169]), 'UTF-8'); % é
```

Supply that mapping when creating the profile and developing the result.
Arbitrary numeric `char` inputs can have different meanings across runtimes.
In Octave 9.4.0, the isolated byte `char(233)` passes native profile validation
but fails manifest preflight before any stage or target is created. Malformed
encoding must be corrected before export; exception identifiers may differ by
runtime. Valid `é` and `λ😀` round-tripped exactly in the focused Octave probe.
Native readers compare character extents in the reader's native units, so a
non-ASCII bundle can reject when moved between Octave and MATLAB. For example,
Octave records `é` as two UTF-8 bytes, whereas MATLAB decodes one UTF-16 code
unit. Cross-runtime native I/O is not promised. The independent Python reader
uses the recorded producer runtime to validate these extents.
See the [text interoperability contract](PHASE5_ARTIFACTS.md#text-interoperability)
for native extents, sources and the unverified MATLAB execution boundary.

Native file identity checks inherit the Phase 4 requirement for Octave `lstat`
or a JVM filesystem exposing file keys and `unix:nlink` for regular files.
If that attribute view is unavailable, read/export rejects even when a JVM is
present. See the [filesystem portability limits](PHASE5_ARTIFACTS.md#filesystem-portability).

An independent Python check reads actual bytes and replays development:

```bash
python3 scripts/verify_phase5_artifacts.py --bundle outputs/my-color
```

Bundle verification is deliberately distinct from full phase acceptance.
It cannot authenticate a simulated random draw or establish camera provenance.

## Bind an existing synthetic source bundle

The source adapter accepts the existing single, dual, spatial, and structured
formats through their original readers. Use a basename for single/dual and
a directory for spatial/structured:

```matlab
source = struct('kind', 'structured', 'path', 'outputs/my-structured');
[color, binding] = alev4.developSyntheticBundle(source, profile);
alev4.exportColorBundle(color, 'outputs/my-bound-color', source);
[restored, manifest] = alev4.readColorBundle('outputs/my-bound-color');
```

This example requires an existing structured bundle, produced as described in
the [Phase 4 guide](PHASE4_USAGE.md). Export copies its original files unchanged
under `source/`, records exact names, lengths, and hashes, and verifies that
developing those files reproduces the retained color result. Source and target
must be separate. An in-memory observation does not claim original-file hashes.

For single/dual source JSON, after bounded inventory and metadata preflight,
the adapter requires the unchanged original reader to succeed, then obtains
the exact binary64 configuration from original
numeric tokens with the Phase 3 reader. This explicit `exact_source_binary64`
policy avoids inheriting a native general-purpose JSON decoder's one-ULP
rounding. It does not rewrite source bytes or relax original validation.

## Render a separate preview

```matlab
preview = alev4.renderColorPreview(color, struct( ...
    'exposure_stops', 0, ...
    'input_domain', 'awg4_linear', ...
    'invalid_rgb', [1 0 1]));
rgb8 = preview.rgb;
```

The default preview applies an explicit power-of-two exposure, AWG4-to-XYZ D65
and XYZ-to-linear-sRGB matrices, hard clipping to `[0,1]`, the sRGB transfer
curve, and nearest uint8 quantization. It records clipping, unusable/invalid
pixels, and unknown reconstruction. Magenta replaces pixels with any unusable or
known-invalid source channel. The counters use these exact populations:

| Preview metadata field | Counted population |
| --- | --- |
| `invalid_pixel_count` | Pixels with any unusable or known-invalid source channel. |
| `unknown_reconstruction_pixel_count` | Only non-invalid pixels with at least one source channel of unknown reconstruction state. |
| `low_clipped_component_count` | All linear display components below zero after exposure/conversion and before clipping, transfer, quantization or invalid-color replacement. |
| `high_clipped_component_count` | All linear display components above one at that same pre-clipping stage. |

The two pixel populations are disjoint. Clipping counts include components of
pixels subsequently replaced by the invalid color. Unknown reconstruction is
never silently classified as known valid.

An unmapped result requires `input_domain='camera_rgb_as_linear_srgb'` for a
preview. That is an explicit display assumption. Exposure is limited to
`[-24,24]` stops, and custom invalid-pixel colors are encoded sRGB values in
`[0,1]`. These visualizations do not implement an ARRI display look, tone mapper,
gamut mapper, denoiser, or calibration. They never replace scientific arrays.

## Demos and acceptance commands

```bash
octave --no-gui --quiet --eval "addpath('matlab'); setup_project(false); phase5_demo('outputs/color-demo');"
python3 scripts/run_phase5_acceptance.py --output-root outputs/phase5-acceptance
```

The demo contains fourteen named color bundles, separate P6 PPM previews and
preview metadata, plus a completion summary. It exercises every Bayer pattern,
dark/flat/ramp/edge/color-patch cases, a dual-gain handoff and rails, cropped
structured single/dual observations, an unmapped result, and unknown physical
diagnostics. It requires new output paths and verifies all native readbacks.
The complete inventory is exactly **59 files**: 58 frame artifacts plus the
summary. `structured_crop_dual` requires `bundle_observation` binding and two
unchanged original structured source files; the other thirteen fixtures use
in-memory binding. Missing, extra, linked, aliased or unrecorded files reject.
Independent verification replays both scientific stages and preview pixels.

The aggregate acceptance runner requires a clean checkout by default. Its
**24 command gates** require **ten Phase 5 suites with 149 named groups** plus
the preserved **400 Phase 1–4 groups** (549 total), including all inherited
numerical/ISET gates; Python tests and five runner-failure checks; every phase's
demo, separate-process repeat and independent artifact verification; and
dependency integrity before and after execution. It records the exact revision,
commands, exits, runtime, and file hashes. These are current required
inventories, not a clean acceptance pass claim. The independent verifier checks
exact Phase 5/4 inventories and uses
[phase5_report_contract.py](../scripts/phase5_report_contract.py) for strict
preserved Phase 3/2/1 identities, counts and ordered inventories; earlier
readers retain their contracts. Release acceptance requires unchanged clean
source and clean initialized dependencies matching their committed pins.
For an edited checkout, add
`--development`; a successful development run leaves `release_accepted=false`.

For a standalone numerical check, call
`run_phase5_tests('outputs/color-core', false)`. This runs the ten Phase 5
suites but reports `core_only` and leaves `phase5_passed=false`. A full numerical
pass is also only one part of complete release acceptance. Fresh-process repeats
must use the same runtime/version and physically distinct artifact files.
Missing or failed gates, incomplete repeats, artifact-only receipts and
artificial runner controls do not establish complete release acceptance.
Native MATLAB has not executed the required gates.

## Supported sizes and numerical limits

Public RGB/matrix/curve helpers bound represented values before dense work;
their individual array limit is ten million values. Demosaic checks both the
mosaic and its three-channel output, so its standalone pixel limit is
`floor(1e7/3)`. Pipeline preflight counts represented input/profile/configuration
values, including sparse extents,
and reserves 128 values per pixel within a 100-million-value budget. The
producer additionally checks that its retained result can pass the validator's
same budget. Metadata containers have bounded node, field, and depth counts.

These are conservative supported-size checks, not measured peak-memory or
full-frame throughput guarantees. Small crops are the intended acceptance
fixtures. Finite inputs can still overflow a transform intermediate; unsupported
results reject. Normalization and white-balance scaling reject nonzero values
erased to zero where the contract requires it. No saturation/clamping fallback
turns failed scientific arithmetic into a reported pass. The design document
records the precise stage-specific behavior.

Controlled camera capture, measured spectral response, fitted camera color,
held-out error/uncertainty estimates, advanced demosaic, and full-frame
performance remain later work. The exported formats are synthetic and are
neither ARRIRAW nor DNG.

# Phase 5 numerical contract

Status: implementation contract, frozen before numerical implementation on
2026-12-01. Execution and release status belong to `PHASE5_COMPLETION.md`;
this document is not an acceptance receipt. The starting source is
`e0deb1cf4979f3dc9f56cef0f83f163cb4a13b47`. Earlier formats and physics remain
unchanged. Primary constants and references are registered in
`PHASE5_SOURCES.md`.

## Profile and domains

`createColorProfile(overrides)` requires an explicit positive finite scalar
`reference_e` (electrons per relative camera-linear unit). No exposure, EI,
image-statistics, ADC or full-well normalization is implicit. Its exact fields
are `schema_version='1.0'`, `reference_e`, `mapping=[]`,
`demosaic_method='bilinear'`,
`boundary_policy='reflect_about_sample_centers'`, and
`parameter_classification='assumed'`. Unknown fields reject.

A nonempty mapping requires exactly `matrix_camera_to_awg4` (finite 3-by-3),
`white_balance_gains` (positive finite 1-by-3 RGB),
`input_domain='camera_rgb_linear'`, `output_domain='awg4_linear'`,
`channel_order='RGB'`, `matrix_convention='column_vector'`,
`illuminant_assumption`, `reference_white_assumption`, `source_ids`, and
`parameter_classification='assumed'`. Text assumptions are nonempty character
rows, at most 1024 characters; source IDs are a nonempty unique cell row of
at most 32 nonempty character rows of at most 128 characters. NULs reject.
No identity mapping, white balance, illuminant or calibration is inferred.
A singular forward matrix is supported. Only inverses require nonsingularity.

Numeric inputs normalize to dense binary64 only after shape/sample checks.
All computed values must remain finite. Division/multiplication which erases
a nonzero input through underflow rejects when the operation is a scalar
normalization or white-balance scale; cancellation in interpolation/matrices
is allowed. Native logical masks have exact image shapes. Public color calls
consume no random samples and preserve caller RNG state. Supported sizes are
bounded before image expansion, not established throughput benchmarks.

## Observed-readout adapter

`normalizeSyntheticRaw(result, profile, configuration)` accepts a recognized
legacy direct observation, spatial envelope, enabled structured exposure or
structured spatial exposure. The third argument is mandatory for direct
observations without retained configuration. A supplied configuration must
match any retained configuration after normal validation. Configuration may
never be guessed from RAW codes. A minimal decoded single observation is
`struct('raw_dn', raw)` with its existing sensor configuration supplied.
The corresponding minimal dual observation has `high_gain.raw_dn` and
`low_gain.raw_dn`. Existing readers validate their own complete file formats.

Envelope adapters select `.readout`; `.spatial_baseline.readout` is never the
selected structured spatial observation. Existing geometry is validated by
`bindSensorGeometry(...,'validate')`, including crop-adjusted CFA parity.
Direct data without geometry retain `geometry=[]`, not an invented ROI.
Configuration/observation/geometry/mask data consumed by this adapter are
validated; ignored simulation expectations, maps and component draws cannot
affect output values. Invalid full-source bundles may still be rejected by
their complete readers before reaching the adapter.

Single electrons are `(double(raw_dn)-black_level_dn)/gain_dn_per_e`.
Dual electrons are recomputed by the unchanged `mergeDualGain` using recorded
channels and configuration. Retained merges or expectations are not input.
`mosaic=electrons/reference_e`. Negative values and finite both-invalid dual
fallbacks are retained. No dark, PRNU, noise-draw or expected-charge correction
occurs. RAW codes are canonical uint16 after range/integrality checks.

Normalized result fields are exactly `schema_version='1.0'`,
`stage='raw_normalized'`, `domain='camera_linear_bayer'`, `units='relative'`,
`electrons`, `mosaic`, `reference_e`, `image_size`, `cfa_pattern`,
`configuration`, `readout_mode`, `geometry`, `source_kind`, `source_stage`,
`observed`, `masks`, `synthetic=true`, and `calibrated_alev4=false`.
`observed` contains just canonical RAW planes in their original path layout.

### Diagnostic knownness

`masks` contains `observed_usable`, `physical_saturation_known`,
`physical_saturated`, `reconstruction_known`, `reconstruction_valid`, and
`paths`. Path keys are exactly `single`, or `high_gain` and `low_gain`.
Each path contains `rail_low`, `rail_high`, `usable`, `adc_clipping_known`,
`adc_low_clipped`, and `adc_high_clipped`. Rail masks are derived from codes.
Actual clipping and physical saturation are retained diagnostics only.
Missing diagnostics are canonical false values with false knownness, never
claims that clipping/saturation did not occur. Supplied diagnostic masks must
be logical and have the exact image shape; partial clipping pairs reject.

For observation replay, optional `physical_saturation_known` accompanies
`full_well_saturated`, and optional per-path `adc_clipping_known` accompanies
both clipping value masks. Knownness without corresponding values rejects,
as do true value bits at unknown sites. If values are supplied without
knownness, all sites are known. A true low/high ADC-clipping diagnostic must
agree with the corresponding recorded rail. These adapter fields do not
change the earlier bundle formats. Source kinds are `direct`, `spatial`,
`structured`, and `structured_spatial`; source stage is `direct` or `readout`.

For observable usability U, physical knownness K and physical saturation S:

```
reconstruction_known = (~U) | K
reconstruction_valid = U & K & ~S
```

Color values remain developable when physical truth is unknown. Do not
confuse usable observations with a demonstrated unsaturated physical signal.

## Bilinear demosaic

`demosaicBayerLinear(mosaic, descriptor)` requires descriptor fields exactly
`cfa_pattern`, `observed_usable`, `reconstruction_known`, and
`reconstruction_valid`. All four existing CFA patterns are supported. Both
image dimensions must be at least two. No automatic CFA choice is permitted.
Output fields are `schema_version='1.0'`, `stage='demosaic'`,
`domain='camera_rgb_linear'`, `units='relative'`, `channel_order='RGB'`,
`method='bilinear'`, `boundary_policy='reflect_about_sample_centers'`,
`support_radius_pixels=1`, `rgb`, and `masks`.

Own-channel samples are preserved exactly. Missing green at red/blue uses
four axial neighbors; opposite red/blue uses four diagonals. At green, missing
red/blue uses the two axial neighbors of that color. Reflection about edge
sample centers maps index 0 to 2 and N+1 to N-1; fixed weights include repeated
reflected contributors. This preserves Bayer parity for odd, nonsquare and
2-by-2 inputs. No invalid contributor is dropped or renormalized.

The three output masks are `observed_usable`, `reconstruction_known`, and
`reconstruction_valid`, each H-by-W-by-3. Usability and validity require all
contributing samples. Knownness is true if any contributing sample is known
invalid, or all contributors have known reconstruction state. Unknown value
bits remain false. This same support logic applies to later linear mappings.

## Linear mapping and published transforms

`cameraToAWG4(camera_rgb, profile, masks)` requires a nonempty explicit mapping
and the three masks above. It returns `schema_version='1.0'`,
`stage='camera_to_awg4'`, `domain='awg4_linear'`, `units='relative'`,
`channel_order='RGB'`, `rgb`, and `masks`. Operation order is
`y=M*diag(white_balance_gains)*x` for column RGB vectors. Array rows therefore
multiply by the transpose of M. Only precisely nonzero coefficients propagate
invalidity; an all-zero output row is a known valid zero. Signed/out-of-gamut
values are not clipped. Camera mapping remains an assumption.

`awg4ToXYZ(rgb)` and `awg4ToACES(rgb)` separately use the full published
ARRI matrices (D65 XYZ and adapted ACES AP0). They accept finite real arrays
with a last dimension of three and preserve that shape. Matrix orientation
is column-vector; AP0's published matrix already contains CAT02 adaptation.
These helpers do not calibrate the synthetic sensor. Inverses, if exposed,
must be labeled derived rather than separately published.

`logC4Encode(linear)` and `logC4Decode(encoded)` operate componentwise on
finite real binary64 arrays, preserving shape and signed range without
clamping, EI adjustment or white balance. The Section 4 constants are
`a=(2^18-16)/117.45`, `b=(1023-95)/1023`, `c=95/1023`,
`s=7*ln(2)*2^(7-14*c/b)/(a*b)`, `t=(2^(6-14*c/b)-64)/a`.
Encode uses `(linear-t)/s` below t and
`(log2(a*linear+64)-6)*b/14+c` at/above t.
Decode uses `encoded*s+t` below zero and
`(2^(14*(encoded-c)/b+6)-64)/a` at/above zero.
Intermediate/output overflow rejects explicitly; no safe-range assertion may
be based only on mutual round trips. Boundary neighbors, independent forward
and inverse anchors and source rounded-table tolerances are required.

## Pipeline and allocation

`developSyntheticRaw(result, profile, configuration)` composes normalization,
demosaic, and optional camera mapping plus LogC4 encoding. Configuration
resolution is exactly the normalizer's. Its result retains profile,
normalization, demosaic and optional mapped/log stages; detailed artifact
fields are frozen in `PHASE5_ARTIFACTS.md` before serialization. Without a
mapping it stops at camera RGB. Curve-only tests on camera components must not
be described as AWG4/LogC4 color. Original sensor results are not modified.

The initial whole-pipeline reservation is at most 100 million represented
input/profile numeric or logical values plus 128 values per active photosite.
Count before sparse-to-dense conversion and before RGB allocation. Standalone
array transforms are limited to 10 million values. This deliberately supports
small research crops and does not claim full Open Gate performance.

Development additionally guarantees that its result fits native replay:
after normalization but before RGB allocation it predicts the retained count
as `count({profile, normalized}) + 12*P + 4` without mapping, or
`count({profile, normalized}) + 36*P + 4` with mapping, where P is photosites.
That count plus `128*P` must also be at most 100 million. Validation applies
the same reservation to the actual retained result before replay. A producer
therefore cannot return a result that fails validation solely because replay
adds this reservation. The normalizer's original-input reservation still
applies independently.

## Separate display preview

`renderColorPreview(result, options)` validates the scientific result and
returns a separate uint8 RGB visualization. Options are `exposure_stops`
(default zero, range [-24,24]), `input_domain` (default `awg4_linear`), and
`invalid_rgb` (default encoded-sRGB magenta [1 0 1]). AWG4 input requires an
explicit camera mapping. The caller may instead explicitly request
`camera_rgb_as_linear_srgb`, which is labeled as a display assumption.

Exposure precedes AWG4-to-XYZ D65 and the S5-06 XYZ-to-linear-sRGB matrix.
Camera-as-sRGB uses its declared identity assumption. Display components then
clip to [0,1], receive the S5-06 piecewise sRGB transfer, and quantize by
`floor(255*x+0.5)`. Unusable or known-invalid source contributors produce the
declared invalid-pixel color. With the selected source's channel masks, the exact
pixel formulas are:

```matlab
known_invalid = reconstruction_known & ~reconstruction_valid;
invalid = ~all(observed_usable & ~known_invalid, 3);
unknown = ~invalid & any(~reconstruction_known, 3);
```

`invalid_pixel_count=sum(invalid(:))` and
`unknown_reconstruction_pixel_count=sum(unknown(:))` count disjoint pixel
populations. A pixel with an unknown channel that is already invalid is not
also counted as unknown. Unknown reconstruction is never relabeled as known
valid. `low_clipped_component_count=sum(linear(:)<0)` and
`high_clipped_component_count=sum(linear(:)>1)` count all linear display
components after exposure/conversion, before clipping, transfer, quantization
or invalid-color replacement. They include components of subsequently replaced
pixels. Metadata records each policy and count. No preview operation changes
the scientific result or contributes sensor statistics or calibration evidence.

## Verification and claims

Tests use independent scalar demosaic/matrix/curve calculations, source basis
vectors and rounded published vectors, adversarial configuration and rehashed
artifact corruptions. Preserve every earlier numerical/ISET, artifact,
failure-reporting and distinct fresh-process repeat gate. Clean-source release
and edited-tree development receipts remain different. Native MATLAB is
unverified until executed. No calibrated ALEV4 response, measured dynamic
range, proprietary REVEAL processing or authentic ARRIRAW encoding is implied.

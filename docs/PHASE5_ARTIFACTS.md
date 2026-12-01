# Phase 5 synthetic color artifact contract

Status: implemented contract, frozen before serialization implementation on
2026-12-01. Complete clean-source Phase 5 acceptance remains pending; the
[development record](development/phase5/README.md) identifies executed checks.
This is a new format; none of the Phase 1–4 formats or file orderings changes.

## Retained pipeline result

`developSyntheticRaw` returns a scalar structure with exactly:

| Field | Value |
| --- | --- |
| `format` | `ALEV4-SYNTHETIC-COLOR` |
| `schema_version` | `1.0` |
| `result_kind` | `sensor_development` |
| `profile` | Complete canonical color profile, including explicit normalization and optional assumed mapping |
| `normalized` | Complete observed-readout projection from `normalizeSyntheticRaw` |
| `demosaic` | Complete deterministic linear camera RGB and channel masks |
| `awg4` | Complete `cameraToAWG4` result, or canonical empty double `[]` |
| `logc4` | Component-encoded stage, or canonical empty double `[]` |
| `operation_order` | Exact cell row described below |
| `parameter_classification` | `assumed` |
| `synthetic` / `calibrated_alev4` / `authentic_arriraw` | Native logical true / false / false |

Unmapped operation order is `observed_raw_reconstruction`,
`explicit_reference_normalization`, `bilinear_demosaic`. Mapped operation
order appends `explicit_white_balance`, `assumed_camera_to_awg4`,
`logc4_encode`. `logc4` has exactly `schema_version='1.0'`,
`stage='logc4_encode'`, `domain='awg4_logc4'`, `units='LogC4'`,
`channel_order='RGB'`, `rgb`, `masks`, and `source_ids={'S5-01','S5-03'}`.
It preserves the mapped masks without changing their knownness.

`colorValidateResult` validates the complete schema and independently replays
the deterministic stage chain from retained observed codes, configuration,
diagnostic masks and profile. It compares actual retained arrays, native
classes, shapes, operation order and labels. It cannot authenticate stochastic
camera provenance. It never treats retained hidden expectations as color input.

## Bundle identity and wire

`exportColorBundle(result, directory)` publishes a new directory containing
exactly `color.json` and `data.bin`. `readColorBundle(directory)` returns the
validated retained result and optionally its manifest. The fixed identity is
`ALEV4-SYNTHETIC-COLOR` version `1.0`, with `typed-tree-v1` wire descriptors,
little-endian payloads and true C row-major order: the last index varies
fastest, including RGB cubes. Numeric leaves are binary64, canonical logical
bytes or uint16 observed codes; all native classes, scalar/empty shapes,
orientations, units and domains remain explicit. Contiguous offsets account
for every byte. The payload SHA-256 binds the actual bytes.

The new format uses the same structural typed-tree conventions as Phase 4,
but has its own identity, field/unit rules and semantic validator. Readers
must not accept a relabeled structured-noise bundle. Metadata is bounded to
2,000,000 bytes, 10,000 tree nodes, 64 container levels and 256 fields per
struct/cell container. Retained numeric/logical values are bounded to
100 million, independently of the stricter pipeline reservation.

The manifest records source Git/dependency observations, runtime and version,
the reviewed specification date and PDF checksum, the canonical source
transcription checksum, and `synthetic=true`, `calibrated_alev4=false`,
`authentic_arriraw=false`. These identities are not evidence of a clean source
tree or camera calibration. Clean-source and dependency checks belong to
aggregate acceptance; camera calibration remains outside scope.

Its exact top-level fields are `format`, `schema_version`, `wire_version`,
`byte_order`, `array_order`, `synthetic`, `calibrated_alev4`,
`authentic_arriraw`, `parameter_classification`, `provenance`, `runtime`,
`transform_source`, `source_binding`, `payload`, and `result`. Provenance
uses the unchanged `sourceProvenance` structure; runtime has `name` and
`version`. `transform_source` has `specification_date='2025-01-23'`,
`pdf_sha256='b8f9f86d12fd756ab1e852be4ad5b027648979b914225bfa63455144cc95baec'`,
and `transcription_sha256='dba5bfc757fd871d5e68133b6fce75002f83c6d5d7c70d1864bda4ccd654f0c4'`.
Payload fields are `name='data.bin'`, `byte_count`, `sample_count`, and
`sha256`. In-memory source binding contains exactly
`kind='in_memory_observation'`. All descriptor and manifest field sets are
strict; numeric/boolean/string JSON wire kinds must agree with their roles.

### Text interoperability

Native profile validation bounds character-row shape, length, emptiness and
NULs; acceptance does not make arbitrary runtime byte strings exportable.
The color manifest requires valid Unicode encoded as UTF-8. Character
descriptor extents retain the recorded runtime's native units: UTF-8 bytes
for GNU Octave, UTF-16 code units for MATLAB. MathWorks documents MATLAB's
[UTF-16 representation](https://www.mathworks.com/help/matlab/matlab_prog/unicode-and-ascii-values.html)
and [numeric `char` conversion](https://www.mathworks.com/help/matlab/ref/char.html).
These requirements do not narrow native profile acceptance or change the wire
format.

The native reader compares the decoded character extent in the **reader's**
native units; it does not adapt that comparison to the producer runtime.
Consequently, non-ASCII cross-Octave/MATLAB readback can reject: an Octave `é`
descriptor has shape `[1 2]`, while MATLAB decodes one UTF-16 code unit.
Cross-runtime native I/O is not promised. The independent Python reader is
producer-runtime-aware and validates the recorded shape using UTF-8 bytes for
Octave or UTF-16 code units for MATLAB. The [static compatibility review](development/phase5/agent-reports/a057.md)
records this limit; it is not native MATLAB execution evidence.

Manifest preflight precedes staging and publication. The
[Octave 9.4.0 probe](development/phase5/agent-reports/a034.md) accepted
`char(233)` during profile construction/development, then rejected its isolated
non-UTF-8 byte before creating a stage or target. Correctly encoded `é` and
`λ😀` exported and read back exactly. Encoding failures can expose runtime
error identifiers, including an empty identifier; no common identifier is
promised. MATLAB `char(233)` instead denotes U+00E9 according to the cited
documentation; native MATLAB export/readback remains unverified.

### Filesystem portability

Color I/O reuses the Phase 4 file-identity checks: Octave `lstat`, or a JVM
filesystem exposing file keys and the Java `unix:nlink` attribute for regular
files. A filesystem lacking that attribute view rejects read/export even
when a JVM is available. This inherited requirement is also recorded in the
[Phase 4 artifact contract](PHASE4_ARTIFACTS.md) and the
[static compatibility review](development/phase5/agent-reports/a057.md).
Native MATLAB acceptance remains unverified until MATLAB itself runs the
required gates; same-runtime intent does not establish cross-runtime native
I/O portability.

## Source binding

An ordinary in-memory development records `source_binding.kind` as
`in_memory_observation`. It claims no original file manifest or file hashes.
Observed codes/configuration/diagnostics retained in the color payload provide
the reproducible mathematical input. The payload hash is not misrepresented
as an original camera-file hash.

`[result,binding] = developSyntheticBundle(source,profile)` validates an
original bundle and develops its selected observed readout. `source` is a
scalar structure with exactly `kind` and `path`. `path` is a character row,
and `kind` selects one of these existing formats:

| `kind` | Input `path` | Original identity | Complete original validator |
| --- | --- | --- | --- |
| `single` | Basename, without the added `.json` / `.raw` suffixes | `ALEV4-SYNTHETIC-RAW` 1.0 | `readSyntheticRaw` |
| `dual` | Basename, without the five added file suffixes | `ALEV4-SYNTHETIC-DUAL-GAIN` 1.0 | `readDualGainBundle` |
| `spatial` | Directory | `ALEV4-SYNTHETIC-SPATIAL` 1.0 | `readSpatialBundle` |
| `structured` | Directory | `ALEV4-SYNTHETIC-STRUCTURED-NOISE` 1.0 | `readStructuredBundle` |

The structured kind supports both ordinary and spatial structured exposures;
their selected observation remains `.readout`. A decoded single RAW pair has
no physical-saturation or actual ADC-clipping diagnostics, so its corresponding
knownness masks remain false. Developing the richer simulation result and
developing its exported RAW pair can therefore have different diagnostic
masks even when their codes agree.

`exportColorBundle(result,directory,source)` copies the original files
unchanged into an owned `source/` directory. The two-argument export retains
its exact in-memory behavior. With a source, the top-level inventory is exactly
`color.json`, `data.bin`, and `source/`. The optional second output of
`developSyntheticBundle` describes the actual bytes it inspected; exporting
still requires the source descriptor and revalidates those bytes.

Bundle-backed `source_binding` has exactly these fields:

| Field | Meaning |
| --- | --- |
| `kind` | `bundle_observation` |
| `source_kind` | `single`, `dual`, `spatial`, or `structured` |
| `format` / `schema_version` | Original identity from the table / `1.0` |
| `configuration_policy` | `exact_source_binary64` |
| `entrypoint` | `source/<original basename>` for single/dual; `source` for spatial/structured |
| `files` | Object with ordered contiguous keys `i000001`, `i000002`, … in lexical original-basename order |

Every file descriptor has exactly `name`, `byte_count`, and `sha256`.
`name` is `source/<original filename>`; the original filename, manifest
contents, and payload ordering are preserved. `byte_count` is a JSON integer
and `sha256` is 64 lowercase hexadecimal characters computed from the actual
file. The flat source inventory has 2–16 files, at most 800,000,000 aggregate
bytes, and at most 2,000,000 bytes for each JSON file. A basename has at most
255 characters and no control characters, colon, slash, backslash, or dot
traversal segment. No nested source directories, unknown files, duplicate
names, symbolic links, or hardlinked files are accepted. For basename formats,
unrelated files in the original parent directory are outside the selected
source; the copied `source/` directory contains only the exact required files.

The configuration policy keeps original numerical declarations explicit.
After bounded inventory and metadata preflight, the complete original reader
must succeed unchanged. For single/dual
sources only, this new adapter then parses the original manifest with the
Phase 3 numeric-token reader and canonicalizes the sensor with the existing
constructor, including the established single-bin QE row-shape rule. This
avoids inheriting native `jsondecode` rounding into the new color projection.
The observed codes and diagnostic masks still come from the original reader;
the dual merge is recomputed from those codes and the exact declared
configuration. Spatial sources use their existing precise metadata reader;
structured sources retain their typed binary64 configuration. An original
reader failure, including a spatial numeric or coverage conflict, remains a
failure. The extension does not change earlier formats or relax their rules.

Both export and readback develop the decoded observation with the retained
profile and compare the complete color result exactly, including binary64
bits, types, shapes, configuration, geometry, masks and output stages. They
also check actual source names, lengths, hashes and unchanged file identities.
A repaired hash cannot conceal a conflicting original observation or
configuration. Original files are never rewritten; source and destination
cannot alias, and a new color destination cannot be nested inside an original
directory bundle. Copies have independent file identities. Failure cleanup
removes only recorded files beneath their recorded directory identities and
preserves unknown or substituted entries. Concurrent adversarial replacement
is unsupported. Neither source hashes nor successful deterministic replay
authenticate stochastic camera origin.

## Publication and failure behavior

Validate result/profile and bounds before creating the target. Require a fresh
destination and existing ordinary parent directory. Create a uniquely owned
sibling stage, write payload then manifest, fully read back and verify the
stage, and publish its directory. Existing destinations reject without any
modification. Cleanup removes only files and directories whose ownership and
identities still match this call. Unknown substituted content is preserved.
Concurrent writers and adversarial filesystem replacement are unsupported;
universal atomic no-clobber publication is not claimed.

## Independent evidence and previews

Python independently decodes types/order/units and recomputes normalization,
the unchanged dual merge policy, bilinear neighborhoods, contributor masks,
white balance, matrix multiplication and LogC4 from actual bytes. Tests
include semantic mutations with repaired digests, malformed fields and
descriptors, incorrect masks, wrong matrix orientation, unknown domains and
unsafe publication. Equal hashes alone do not establish numerical validity.

Native readback compares binary64 bits exactly. Independent Python replay
instead declares a bounded allowance for floating arithmetic, with exact
finite/nonfinite, sign, zero/nonzero and signed-zero associations. For a nonzero
expected result `x`, the absolute difference must not exceed
`min(4*n*ulp(abs(x)), (4*n*epsilon)*abs(x))`, where `epsilon` is binary64 machine
epsilon. There is no absolute tolerance floor; sufficiently small comparisons
become exact. The operation budgets are:

| Replayed stage | `n` |
| --- | ---: |
| Single-gain reconstruction and explicit normalization | 2 |
| Observed dual-gain merge | 12 |
| Bilinear neighborhoods | 16 |
| White balance and matrix mapping | 32 |
| LogC4 encoding | 64 |

Types, shapes, masks, labels and source associations remain exact. This policy
allows some one-ULP numerical changes; it is neither bitwise authenticity nor
a universal portability bound for every ill-conditioned cancellation. The
verifier records its arithmetic policy in its receipt. Separate native
roundtrips, analytical anchors and exact same-runtime repeat bytes supply
different evidence.

Display previews are separate, explicitly assumed visualizations. Their
exposure, output transform, transfer curve, clipping/tone policy and invalid
pixel color must be declared. Preview pixels never replace linear output or
supply sensor statistics. A preview is not an ARRI display look or calibration.

Demo/repeat artifacts come from separate numerical processes with disjoint
file identities; compare every retained deterministic byte. Record exact
source/runtime/dependency identities and preserve all earlier phase gates.

## Frozen demonstration inventory

`phase5_demo` publishes fixture set `ASSUMED-P5-DEMO-v1`, in this order:

1. `single_dark`
2. `single_flat_rggb`
3. `single_flat_bggr`
4. `single_flat_grbg`
5. `single_flat_gbrg`
6. `single_ramp_signed`
7. `single_edge`
8. `color_patches`
9. `dual_handoff`
10. `dual_rails`
11. `structured_crop_single`
12. `structured_crop_dual`
13. `unmapped_camera`
14. `unknown_physical`

Each fixture has a named color directory, a separate `<name>.ppm` display
preview and `<name>-preview.json` metadata. Fixture 12 additionally retains
its original `source/structured.json` and `source/data.bin`, with mandatory
`bundle_observation` / `structured` binding. The other thirteen fixtures use
in-memory binding. The demo develops that original structured source, compares
it exactly with preflight, copies its unchanged files, and removes only the
owned temporary original. It preserves the full original structured spatial
history and selects its observed `.readout` for color development.

The completed demo contains **59 files**: 58 artifacts recorded by the frame
entries plus `phase5-demo-summary.json`. Frame 12 records six files; the other
frames record four. Each frame's records are lexically ordered and contain
exact `path`, integer `byte_count`, and lowercase SHA-256. Extra, missing,
linked, aliased, or unrecorded artifact files reject.

PPM previews use exact P6 bytes: `P6\n<width> <height>\n255\n`, followed by
uint8 R/G/B triples in row-major pixel order, with no trailing payload bytes.
Preview JSON retains every `renderColorPreview` field except `rgb`. Independent
verification recomputes each pixel, clipping/invalid/unknown count and display
declaration from scientific color data; matching recorded hashes alone is not
sufficient.

The preview counters retain distinct populations. `invalid_pixel_count` counts
pixels with any unusable or known-invalid source channel.
`unknown_reconstruction_pixel_count` counts only non-invalid pixels with at
least one unknown reconstruction channel, so those two pixel populations are
disjoint. `low_clipped_component_count` and `high_clipped_component_count`
count every linear display component below zero or above one after exposure
and conversion, before clipping, transfer, quantization or invalid-color
replacement. These component counts include pixels later replaced by the
declared invalid color; they are not counts restricted to the visible output.

The summary records schema `1.0`, phase `5`, the fixture-set identity, ordered
frames and count `14`, runtime/provenance, source stage/readout/domain/image
size associations, per-file hashes, export/readback flags and counters, and
explicit synthetic/assumed classifications. It becomes `status='complete'`
only after every export, exact native readback, preview and hash check succeeds.
Its completion scope is `all_14_color_bundles_previews_and_native_readbacks`;
`release_accepted`, `calibrated_alev4` and `authentic_arriraw` remain false.

The complete Python artifact entrypoint also checks the frozen ten-suite,
149-group Phase 5 numerical inventory and the preserved 400 Phase 4/3/2/1
groups, all five runner-failure receipts, source/runtime consistency, and any
supplied repeat. Phase 4 retains its frozen inventory check;
[phase5_report_contract.py](../scripts/phase5_report_contract.py) adds exact
Phase 3/2/1 suite identities, counts and ordered inventories without changing
earlier readers. These counts are current requirements, not an executed
clean-source acceptance claim.
Only a complete disjoint repeat permits `phase5_artifact_evidence_complete=true`.
It still reports `complete_phase_acceptance=false` and `release_accepted=false`:
the 24-command aggregate runner separately requires process execution, all five
phases' separate-process nonaliased demo/repeat pairs, clean unchanged source
and clean pinned dependencies before and after execution. Core-only results,
successful development runs, incomplete evidence and artificial runner controls
remain nonrelease. Repeatability is confined to the same recorded runtime and
version. Native MATLAB has not executed the required gates.

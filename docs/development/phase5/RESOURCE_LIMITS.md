# Phase 5 resource limits: analytical record

Reviewed on 2026-12-01 against the edited Phase 5 worktree on `main`, based on
`e0deb1cf4979f3dc9f56cef0f83f163cb4a13b47`. This record explains the implemented
guards using source inspection and integer arithmetic. It contains no new
large-array execution, memory measurement, throughput benchmark or release
acceptance claim. The governing contracts are the
[design](../../PHASE5_DESIGN.md#pipeline-and-allocation) and
[usage limits](../../PHASE5_USAGE.md#supported-sizes-and-numerical-limits).

## What is counted

Let `P = H*W` be active observed photosites, and let `count(x)` mean
[`colorNumericSamples(x)`](../../../matlab/+alev4/colorNumericSamples.m).
Every numeric or logical leaf contributes its `numel`, independent of class.
Sparse implicit zeros count: an empty sparse array with a large represented
shape is not a small input for this policy. Repeated fields and aliases count
separately even when a runtime shares their storage. Text contributes no
numeric samples, but its place in the container tree is still visited.

The traversal also rejects more than 10,000 visited nodes, depth greater than
64, or more than 256 fields per struct, with child inventories checked before
descent. These structural bounds are separate from the 100-million-value
budget. Wrapper containers contribute to depth and node counts.

Define `S = count({source, profile, supplied_configuration})`, using `[]` for
an omitted third argument. The entire source counts, including ignored
expectations, maps and `.spatial_baseline` history. Retained configuration and
an explicitly supplied duplicate count separately. Such history does not
correct the observed reconstruction, but can still make its input unsupported.

## Input reservation and producer/replay closure

| Check | Required inequality | Where it occurs |
| --- | --- | --- |
| Complete input | `S + 128*P <= 100000000` | [Normalization](../../../matlab/+alev4/normalizeSyntheticRaw.m), before constructors can densify arrays or reconstruct image values. |
| Unmapped retained result | `N + 12*P + 4 + 128*P <= 100000000` | [Development](../../../matlab/+alev4/developSyntheticRaw.m), after normalization and before RGB allocation. |
| Mapped retained result | `N + 36*P + 4 + 128*P <= 100000000` | The same development check, with an explicit mapping. |
| Native replay | `R + 128*P <= 100000000` | [Validation](../../../matlab/+alev4/colorValidateResult.m), before replay, with `R = count(actual_retained_result)`. |

Here `N = count({canonical_profile, normalized})`. The producer's retained
prediction equals the canonical result's numeric/logical inventory. Thus a
successful producer cannot fail the validator solely because the latter adds
its replay reservation. This does not excuse malformed or changed results
from semantic validation, and it does not replace the independent input
check. A source can pass the input reservation and fail the retained-result
reservation.

The stage arithmetic is explicit:

| Retained image content | Represented values |
| --- | --- |
| Normalized single readout | `14*P`: electrons, mosaic, one RAW plane, five common masks and six path masks. |
| Normalized dual readout | `21*P`: electrons, mosaic, two RAW planes, five common masks and twelve path masks. |
| Demosaic | `12*P`: three RGB channels plus three RGB masks. |
| AWG4 mapping, when present | Another `12*P`. |
| LogC4 encoding, when present | Another `12*P`, including its retained masks even when shared with AWG4 in memory. |

`N` also includes profile, configuration, geometry and normalized scalar
metadata; the first two rows alone are not `N`. The developer's additional
`+4` is one demosaic support-radius scalar and three top-level logical flags.
Unmapped development retains camera RGB and empty AWG4/LogC4 stages. Mapped
development additionally works through white-balanced components, matrix
products and the LogC4 curve. Temporary interpolation, mask and transform
arrays are not an exact byte inventory supplied by these formulas.

## Standalone helper leaves

The [demosaic](../../../matlab/+alev4/demosaicBayerLinear.m),
[mapping](../../../matlab/+alev4/cameraToAWG4.m),
[XYZ](../../../matlab/+alev4/awg4ToXYZ.m),
[ACES](../../../matlab/+alev4/awg4ToACES.m), and
[LogC4 encode/decode](../../../matlab/+alev4/logC4Encode.m) helpers check
represented sizes before dense conversion. Their individual image-array
limit is 10,000,000 values, not ten million photosites or a ten-million-value
combined working set. RGB contains `3*P` values. Standalone demosaic therefore
requires `P <= floor(10000000/3)` and both dimensions at least two. Mapping
also checks each exact-shape logical mask. Other shape, domain, finite-value
and arithmetic-range checks still apply.

## Why full Open Gate rejects

The [geometry profile](../../../matlab/+alev4/alexa35Geometry.m) describes
4608 columns by 3164 rows, giving `P = 14,579,712`.

- Its reservation alone is `128*P = 1,866,203,136` values, already greater
  than 100,000,000 even before any source or profile is counted.
- One RGB array has `3*P = 43,739,136` values, also beyond the standalone
  10,000,000-value helper limit.

Full-frame color development therefore rejects analytically; no full-frame
allocation or timing run is needed to establish this. Supporting those
geometry coordinates does not promise support for processing the entire grid.

## Practical crop use and interpretation

Start with the supplied [fixtures](../../../matlab/+alev4/phase5Fixtures.m):
most observations are 6-by-8, and structured crops are 4-by-5. For subsequent
research, modest crops such as 64-by-64 or 128-by-128 leave much more room for
source history than large images. The following are arithmetic contributions,
not measured or universally accepted configurations:

| Active crop, rows by columns | `P` | `128*P` reservation | One RGB array, `3*P` |
| --- | ---: | ---: | ---: |
| 6 by 8 | 48 | 6,144 | 144 |
| 64 by 64 | 4,096 | 524,288 | 12,288 |
| 128 by 128 | 16,384 | 2,097,152 | 49,152 |

Build a valid crop through the existing geometry/simulation interfaces so
one-based full-grid coordinates, crop-adjusted CFA parity and diagnostics stay
consistent. Account for upstream grid/PSF support and retained full-grid maps:
a small active crop can still carry a large `S`. Minimal decoded observations
are supported with complete configuration, but source-backed exports must
preserve their original bundles unchanged. Do not erase required provenance
or diagnostic evidence to force an oversized source through a guard.

There is no single exact maximum image dimension independent of input history,
single/dual mode, profile and configuration size, geometry, and mapping choice.
Apply both inventory inequalities to the actual call. Passing them is a
supported-size condition, not a guarantee of available RAM or speed. Numeric
classes have different byte widths; runtime copy-on-write, dense conversion,
temporary arrays, allocator overhead and already-live caller data affect peak
memory. [Preview](../../../matlab/+alev4/renderColorPreview.m),
[export](../../../matlab/+alev4/exportColorBundle.m) and
[readback](../../../matlab/+alev4/readColorBundle.m) also replay validation and
perform additional work. The reservation is not an allocation of 128 doubles
per photosite, and multiplying the value budget by eight does not predict
process peak memory.

## Evidence boundary and Phase 7 measurement questions

Existing test sources cover sparse represented extents, repeated aliases,
container boundaries, ignored history, adjacent input-budget failures,
producer/replay count equality and conversion/scan sentinels; see
[numerical edges](../../../matlab/tests/test_phase5_numerical_edges.m),
[normalization](../../../matlab/tests/test_phase5_normalization.m),
[pipeline](../../../matlab/tests/test_phase5_pipeline.m),
[demosaic](../../../matlab/tests/test_phase5_demosaic.m) and
[LogC4](../../../matlab/tests/test_phase5_logc4.m). These are evidence of the
intended size/error contracts when executed at an identified revision. Sparse
boundary controls deliberately avoid large dense arrays; they are not speed
tests or proof of successful processing at every inclusive size limit.
This review inspected those assertions and did not rerun them.

Phase 7 must answer explicit measurement questions before performance claims:

1. What peak process memory and allocation headroom occur for each source
   kind, single/dual path and mapped/unmapped pipeline, with input/history
   retained? Record hardware, runtime/version, configuration and spectral
   sizes, array classes, crop shape and measurement method.
2. How much time and memory belong to normalization, demosaic, mapping,
   encoding, replay, preview, export and readback? Separate cold/warm runs,
   compute from I/O, and report repeat distributions and artifact sizes.
3. How do size, retained maps/history and concurrently live frames affect
   practical limits? Which operation sets the peak, and does repeated use
   retain memory after results are released?
4. If full-frame processing is proposed, what guard or implementation change
   is required, and what measured evidence justifies it? Any tiling/streaming
   design must preserve CFA phase, contributor masks, signed arithmetic and
   true-image-edge reflection; interior tile seams need explicit treatment
   and equivalence checks before changing the present limits.

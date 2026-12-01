# Phase 5 requirements-to-evidence matrix

**Local exact-source Octave 9.4 acceptance: PASSED. Overall release acceptance:
OPEN pending hosted CI.** Candidate `f58da7608961410763f1d3dcc2f1302aba7a4968`
passed all 24 command gates, 527 Python tests and 549 numerical groups with
clean source/dependency boundaries. Its [original receipt](../../evidence/phase5/local/acceptance.json)
and [retained archive and rechecks](../../evidence/phase5/README.md) establish
that local execution. All six candidate workflows remain queued; a separate
local Octave 8.4 aggregate was interrupted after gates 1–7; gate 8 and the
remaining aggregate are incomplete. This index maps the implemented
[plan](../../PHASE5_PLAN.md), [design](../../PHASE5_DESIGN.md) and
[artifact contract](../../PHASE5_ARTIFACTS.md) to executable requirements.
Later documentation revisions do not inherit the candidate's source identity.
The [entry record](../../evidence/phase5/entry/record.json) certifies the earlier
Phase 4 baseline at `e0deb1c`; it does not substitute for Phase 5 execution.
The [first failed run and executor replacement](INTERRUPTION_AND_RECOVERY.md)
remain separately recorded observations; their lost outputs are not recreated
as acceptance evidence.

## Required numerical inventory

[run_phase5_tests](../../../matlab/run_phase5_tests.m) requires these ten suites.
The independent verifier's [`NUMERICAL_SUITES`][verifier] freezes their exact
identities and ordered group names, not just their totals.

| Required suite | Distinct groups | Principal evidence |
| --- | ---: | --- |
| [Profile](../../../matlab/tests/test_phase5_profile.m) | 12 | Explicit electron reference, complete assumed mapping, strict domains/schema, canonical types, bounds and input/RNG preservation. |
| [Normalization](../../../matlab/tests/test_phase5_normalization.m) | 19 | Signed single/dual scalar references, hidden-truth independence, source selection, geometry/CFA identity and diagnostic knownness. |
| [Demosaic](../../../matlab/tests/test_phase5_demosaic.m) | 16 | Independent scalar neighborhoods, all Bayer patterns, own-sample bits, reflected support, exhaustive contributor-mask cases and wrong-model controls. |
| [Mapping](../../../matlab/tests/test_phase5_mapping.m) | 14 | White-balance/matrix order, exact nonzero support, published basis/neutral vectors and independently primary-derived XYZ. |
| [LogC4](../../../matlab/tests/test_phase5_logc4.m) | 14 | Separate forward/inverse anchors, branch neighbors, slopes, signed extremes, round trips and wrong-curve controls. |
| [Pipeline](../../../matlab/tests/test_phase5_pipeline.m) | 21 | Independent scalar chain, mapped/unmapped domains, complete replay, source selection and retained-value/schema/mask mutations. |
| [Preview](../../../matlab/tests/test_phase5_preview.m) | 13 | Independent display conversion, exposure/clipping, explicit unmapped assumption, invalid/unknown handling and scientific-state preservation. |
| [Artifact I/O](../../../matlab/tests/test_phase5_artifacts.m) | 21 | Exact native roundtrips, independent wire bytes, original-source binding, repaired-hash corruptions, path/identity bounds and owned cleanup. |
| [Demo contract](../../../matlab/tests/test_phase5_demo.m) | 9 | Frozen fixtures, 14 real native readbacks, previews/hashes, source selection and separate orchestration fault controls. |
| [Numerical edges](../../../matlab/tests/test_phase5_numerical_edges.m) | 10 | Cross-stage subnormals/overflow, contributor knowledge and represented-size preflight before allocation/scanning. |
| **Phase 5 total** | **149** | All ten are required by aggregate gate 3. |

The same numerical invocation must execute **111 Phase 4 + 135 Phase 3 +
62 Phase 2 + 92 Phase 1 = 400 preserved groups**, including required real ISET
checks: **549 distinct groups in total**. The unchanged Phase 4 checker and
[Phase 5 preserved-report contract](../../../scripts/phase5_report_contract.py)
enforce earlier evidence. A group can contain many assertions or corruption
cases; reruns and internal case counts do not increase this inventory.

## Requirements and concrete coverage

| Requirement | Implementation | Specific checks and aggregate gate |
| --- | --- | --- |
| Explicit units, assumptions and signed observed reconstruction | `createColorProfile`, `normalizeSyntheticRaw`, unchanged `mergeDualGain` | `testSingleKnownAndSchema`, `testDualOracle`, `testSingleTruthIndependence`, `testDualTruthIndependence`; profile reference/domain controls. Single black/gain applies once; dual reconstruction uses observed channels. Gate 3. |
| Preserve selected source and complete crop identity | `normalizeSyntheticRaw`, `developSyntheticRaw` | Normalization `testGeometryConflicts` rejects every missing/extra geometry field across four source kinds and both gain modes, retaining complete nonzero-origin crops; `testStructuredSpatialSelection` and pipeline source-selection groups exclude the retained baseline. Gate 3. |
| Keep rail usability, clipping, physical knownness and validity distinct | Normalizer, `demosaicBayerLinear`, `cameraToAWG4` | Partial/unknown diagnostic replay, rail consistency, demosaic `knownnessTruthTable`/`unusableSupport`, mapping `supportMasks`/`tinySupport`, pipeline mask mutations and edge-suite `dualKnowledge`. Gates 3 and 23. |
| Fixed bilinear support with honest invalid propagation | `demosaicBayerLinear` | `ownSamples`, `impulses`, `boundaryWeights`, `cropParity`, `unusableSupport`; all four CFAs, odd/nonsquare and 2×2 shapes, singleton rejection and no invalid-sample renormalization. Gate 3; independent byte replay at gate 23. |
| Declared camera mapping and published transforms | `cameraToAWG4`, `awg4ToXYZ`, `awg4ToACES`, `logC4Encode`, `logC4Decode` | Mapping scalar/basis/primary-derived references and orientation controls; LogC4 `forwardAnchors`, `inverseAnchors`, `branchNeighbors`, `wrongModels`. [Python oracle][oracle], [reference tests][reference-tests] and frozen [vectors](../../../fixtures/phase5/reference-vectors.json) supply separate equation evidence. Gates 2, 3 and 23. |
| Composite stages replay exactly; previews stay separate | `developSyntheticRaw`, `colorValidateResult`, `renderColorPreview` | Pipeline `testUnmapped`, `testMappedOracle`, `testStageMutations`, `testHiddenTruth`; preview `testIndependentColor`, `testSigned`, `testUnmapped`, `testState`, `testMetadata`. Independent P6 pixels and counter populations are recomputed by `preview_bytes`/`verify_demo`. Gates 2, 3 and 23. |
| Typed artifacts and unchanged original source binding | `exportColorBundle`, `readColorBundle`, `developSyntheticBundle`, `colorSourceBinding` | Artifact `testBytes`, `testSourceCorruption`, `testDescriptors`, `testPaths`, `testMidwrite`, `testOwnedSources`; [Python corruption](../../../scripts/tests/test_verify_phase5_artifacts.py) and [source-binding](../../../scripts/tests/test_phase5_source_binding.py) controls. Actual bytes, types/shapes/units, inventories, original formats and observed projections are checked after repaired hashes. Gates 2, 3 and 23. |
| Reject unsupported size/arithmetic before expansion | `colorNumericSamples`, public color stages and validators | Normalization `testSizeReservation`; mapping/demosaic/LogC4 allocation controls; numerical-edge `inventoryBounds`, `nestedSources`, `sourceBudget`, `allocationPreflight`; artifact `testBounds`. [Resource analysis](RESOURCE_LIMITS.md) separates sample bounds from memory/throughput measurements. Gates 2 and 3. |
| Preserve state, report real failures and prevent false completion | Native runner, [aggregate runner][runner], [artifact verifier][verifier] | Native success/failure RNG/input checks; all five runner-failure harnesses; [aggregate controls](../../../scripts/tests/test_phase5_acceptance_runner.py), [numerical report controls](../../../scripts/tests/test_phase5_numerical_report.py), [preserved inventories](../../../scripts/tests/test_phase5_preserved_reports.py), [report JSON boundaries](../../../scripts/tests/test_phase5_report_json.py) and [demo binding policy](../../../scripts/tests/test_phase5_demo_binding_policy.py). Gates 1–24. |

Function names above refer to the linked suite files or the corresponding
`matlab/+alev4/` implementation. Exact binary64 native readback, the independent
Python arithmetic allowance, analytical anchors and same-runtime repeat bytes
are separate evidence; none authenticates stochastic camera provenance.

## Complete 24-command acceptance

| Commands | Required execution and retained evidence |
| --- | --- |
| **1** | Clean initialized dependencies at their frozen gitlinks, recorded by `verify_submodules.py --require-checkout`. |
| **2** | Complete Python `unittest` discovery/execution. Record the actual executed method count and full log; discovery-only counts and fabricated fixtures are not native numerical execution. |
| **3** | All ten Phase 5 suites and the full Phase 4/3/2/1 numerical/ISET chain, with complete nested reports and 549 required groups. |
| **4–8** | Phase 1–5 failure harnesses, with required inventories **1 / 5 / 43 / 163 / 219**. Phase 5's 219 listed scenarios include 218 expected nonzero child exits and one exit-zero, explicitly nonrelease core-only case; one complete positive fixture control is separate. These use artificial suites, not scientific/ISET computation. |
| **9–20** | Each earlier phase's new demo, separate-process repeat and independent artifact verification. Required primary/repeat file counts are **31 / 31 / 66 / 49** for Phases 1–4 respectively. |
| **21–23** | New Phase 5 demo, separate-process repeat and independent verification: **14 frames and 59 files per tree**. Exactly fixture 12 binds its two original structured files; the other thirteen use in-memory binding. |
| **24 and finalization** | Repeat clean-pin checks; require unchanged source SHA and clean worktree/index state; retain exact commands/exits, all five nonaliasing checks and the complete file-hash inventory. Only the successful nondevelopment aggregate can set `release_accepted=true`. |

Every repeat requires a separate recorded numerical process, disjoint directory
and file identities, and byte-identical corresponding artifacts in the same
recorded runtime/version. Copying a demo or comparing it with itself is not
repeat evidence. `--bundle`, core-only runs, development runs, and the artifact
verifier's success alone remain explicitly nonrelease.

## Final evidence slots and closure

The [local receipt](../../evidence/phase5/local/acceptance.json) and
[retention record](../../evidence/phase5/local/record.json) are present and passed:
24 zero-exit commands, 529 inventory entries and all 530 original output files.
The [independent archive replay](../../evidence/phase5/independent/a094-semantic-replay/result.json)
ran all five exact-candidate artifact verifiers successfully and reproduced
all five original stdout receipts byte-for-byte. The separate four-bundle
[Octave 8.4 reader probe](../../evidence/phase5/independent/a095-cross-runtime/octave84_reads_octave94/execution.json)
establishes limited format compatibility only.

No completed hosted receipt or CI archive exists. Overall release closure
still requires observed candidate CI execution, its complete original output
archive, and independent verification of those downloaded bytes. Follow the
[retention guide](EVIDENCE_RETENTION.md) and
[evidence index](../../evidence/phase5/README.md):

1. Preserve the actual tested commit/tree, runtime versions, dependency pins
   and all 24 zero-exit gates in each complete execution receipt. The local
   Octave 9.4 execution has met this condition; hosted CI has not.
2. Retain complete original outputs, inventories/digests, Python logs and
   workflow/job/artifact identities for the corresponding execution.
3. Replay downloaded CI bytes and all repeats using the exact candidate's
   verifiers, imported helpers and frozen fixtures in their repository layout.
   The completed local-archive replay does not substitute for this future check.
4. Identify later documentation/evidence commits separately; publication cannot
   relabel an earlier receipt's source SHA or establish a new execution.

All data remain synthetic, with assumed normalization and camera mapping.
Acceptance does not establish measured ALEV4 color, a 17-stop result, authentic
ARRIRAW, proprietary REVEAL behavior, full-frame performance, cross-runtime
random-stream identity or native MATLAB execution. Controlled measurements and
held-out calibration belong to the unimplemented [Phase 6 plan](../../PHASE6_PLAN.md).

[runner]: ../../../scripts/run_phase5_acceptance.py
[verifier]: ../../../scripts/verify_phase5_artifacts.py
[oracle]: ../../../scripts/phase5_reference.py
[reference-tests]: ../../../scripts/tests/test_phase5_reference.py

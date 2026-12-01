# Phase 5 implementation and acceptance record

**Implementation is available; complete acceptance remains IN PROGRESS.**
The published candidate is
[`f58da7608961410763f1d3dcc2f1302aba7a4968`](https://github.com/baabi-boo/ALEV4-Sensor-Emulator/commit/f58da7608961410763f1d3dcc2f1302aba7a4968).
Its fresh clean local run has passed **527 Python tests** and entered the
numerical gate. The complete local aggregate has not yet passed. All six
candidate GitHub workflows were still **QUEUED** at the last recorded job
observation, **2026-12-01 20:03:12 UTC**; no CI runtime or acceptance is claimed.
This document must not be read as a completed release certificate.
[CI observation](development/phase5/candidate-ci.json),
[requirements-to-evidence matrix](development/phase5/ACCEPTANCE_MATRIX.md)

## Exact candidate and current execution

| Item | Recorded identity or status |
| --- | --- |
| Published implementation candidate | `f58da7608961410763f1d3dcc2f1302aba7a4968`, canonical branch `main` |
| Candidate tree | `bf69b3a8f014af3e61e3fa5dc0c80d67f620be7a` |
| Local aggregate | **IN PROGRESS**; `status="running"`, `release_accepted=false`, `development=false` at this snapshot |
| Local start | `2026-12-01T19:58:45.517862+00:00`; source clean at start |
| Local Python gate | **Passed**, exit 0: **527 tests in 66.239 seconds**, no skipped tests reported |
| Local numerical runtime | GNU Octave **9.4.0**; complete numerical gate still running at this snapshot |
| Provisioned packages | image **2.16.0**, statistics **1.7.3**; provisioning is separate from scientific acceptance |
| ISETCam pin | `3e0253421752eb72f2d1353327dffd0d433abdaf` |
| ISETHdrsensor pin | `ee2dacceb456516de3ecefadd72955154cf3cabe` |
| Phase 5 CI | [Run 46732193713](https://github.com/baabi-boo/ALEV4-Sensor-Emulator/actions/runs/46732193713), job `142946296228`: **QUEUED** at the recorded observation |
| CI runtime, completed receipts and archive rechecks | **Pending; not observed** |
| Later documentation/evidence revision | To be identified separately when published; it cannot change the source identity of these candidate executions |

The local execution uses a separate checkout and
`outputs/phase5-acceptance-f58da76/`. Its first two commands, dependency integrity
and full Python discovery/execution, have exited zero. Final source cleanliness,
dependency recheck, all remaining command exits and the final file inventory
are still required. The coordinating worktree's uncommitted documentation does
not belong to that clean candidate execution.

The [retained entry acceptance](evidence/phase5/entry/record.json) passed the
complete Phase 4 gate at `e0deb1c` before Phase 5 implementation. That evidence
and the [historical Phase 4 completion](PHASE4_COMPLETION.md) keep their original
source associations. Neither substitutes for the new Phase 5 aggregate.

## Implemented outcome: units 5A–5E

The [plan](PHASE5_PLAN.md), [numerical design](PHASE5_DESIGN.md),
[usage guide](PHASE5_USAGE.md), [source register](PHASE5_SOURCES.md) and
[artifact contract](PHASE5_ARTIFACTS.md) define the implemented interfaces.

| Unit | Implemented behavior |
| --- | --- |
| **5A — interfaces, units and provenance** | Explicit positive electron reference; strict profile, domain and assumed-mapping declarations; frozen published-source vectors; represented-value bounds before array expansion. No camera calibration is inferred. |
| **5B — observed RAW and demosaic** | Signed single/dual reconstruction from recorded codes and complete configuration, selected structured `.readout`, complete crop geometry and CFA identity. Fixed bilinear support preserves measured own-channel values and propagates contributor masks without invalid-sample renormalization. |
| **5C — camera RGB and published matrices** | Optional assumed white balance followed by an explicit column-vector camera-to-AWG4 matrix. Separate published AWG4-to-XYZ D65 and AWG4-to-ACES AP0 helpers retain signed values; the AP0 matrix already contains its chromatic adaptation. Unmapped development ends at camera RGB. |
| **5D — signed LogC4** | Published piecewise encode/decode helpers with independent forward/inverse anchors, boundary-neighbor checks and explicit overflow rejection. They apply no implicit EI, clipping, exposure adjustment or white balance. |
| **5E — artifacts, previews and acceptance** | Distinct versioned `ALEV4-SYNTHETIC-COLOR` typed bundles, exact native readback, independent deterministic replay and optional unchanged original-source binding. Separate declared previews, fourteen fixtures, strict report/failure controls and a 24-command aggregate preserve earlier phase gates. Complete acceptance remains pending. |

Observed codes, configuration and declared diagnostics determine development.
Hidden noiseless expectations, fixed maps and component draws never improve the
reconstruction. ADC rails, actual clipping, physical saturation and knownness
remain separate. Preview clipping and invalid-pixel replacement do not alter
scientific arrays or establish a camera look.

## Required inventory and acceptance gates

The following is the **required frozen inventory**, not a claim that the fresh
aggregate or CI has completed it. The [matrix](development/phase5/ACCEPTANCE_MATRIX.md)
maps concrete test functions and negative controls to each requirement.

| Required Phase 5 suite | Distinct numerical groups |
| --- | ---: |
| Explicit profile | 12 |
| Observed normalization | 19 |
| Bayer demosaic | 16 |
| Linear mapping | 14 |
| LogC4 | 14 |
| Composite pipeline | 21 |
| Display preview | 13 |
| Native artifact I/O | 21 |
| Demo contract | 9 |
| Numerical edges and allocation | 10 |
| **Phase 5 total** | **149** |

The same invocation also requires **111 Phase 4 + 135 Phase 3 + 62 Phase 2 +
92 Phase 1 = 400 preserved groups**, including the real ISET prerequisites:
**549 distinct groups total**. Assertions and corruption cases within groups,
Python test methods and repeated executions are different counts.

| Aggregate commands | Required result and current boundary |
| --- | --- |
| **1–2** | Clean pinned dependencies, then complete Python execution. Both passed locally; Python executed 527 tests. |
| **3** | All ten Phase 5 suites and the full earlier numerical/ISET chain. **In progress** in the fresh local aggregate. |
| **4–8** | Five runner-failure harnesses with inventories **1 / 5 / 43 / 163 / 219**. Required; fresh aggregate execution not yet established here. |
| **9–20** | Each Phase 1–4 demo, separate-process repeat and independent artifact verifier. Required; fresh aggregate execution pending. |
| **21–23** | Phase 5 demo, separate-process repeat and independent color/preview/source verification. Required; fresh aggregate execution pending. |
| **24 and finalization** | Clean pinned dependencies again, unchanged clean source, every zero-exit command, complete inventory and accepted receipt. **Pending**. |

Failure harnesses use artificial suites to test orchestration. Phase 5's 219
listed scenarios comprise 218 intended nonzero child exits and one exit-zero
core-only case that remains nonrelease; a complete positive fixture control is
separate. These counts do not establish scientific or ISET execution.

The frozen Phase 5 demonstration requires **14 frames and 59 files per primary
or repeat tree**. Exactly fixture 12 binds its two original structured files;
the other thirteen use in-memory observations. Earlier phases require
**31 / 31 / 66 / 49 files** per corresponding tree. All five repeats must come
from separate processes, have disjoint directory/file identities and match
byte-for-byte within their recorded runtime. These are requirements until the
fresh completed receipts and actual artifacts establish execution.

## Defects corrected during integration

| Reproduced or reviewed issue | Candidate correction and evidence boundary |
| --- | --- |
| Missing retained geometry fields could acquire constructor defaults, losing a nonzero origin. | Require the complete seven-field schema before canonicalization. The existing normalization group adds 56 omission and 8 unknown-field rejection controls across four source kinds and both gain modes. [a068](development/phase5/agent-reports/a068.md) distinguishes its pre-reset focused pass from the fresh aggregate. |
| A 64-character numerical diagnostic hit the artifact parser's 63-character field limit. | Separate bounded numerical-evidence parsing from unchanged typed/source parsing; shorten the producer diagnostic to 58 characters. Ten new regression methods and 46 combined report tests passed after restoration. [a069](development/phase5/agent-reports/a069.md), [a071](development/phase5/agent-reports/a071.md) |
| Source-copy cleanup warnings could replace the original error; source JSON/QE shape acceptance differed between readers. | Preserve the original failure through cleanup and align the new Python source boundary with native grammar/canonicalization without rewriting original bytes or older readers. [Review register](development/phase5/REVIEW_FINDINGS.md) |
| Repaired prior-phase report truncations or an extra source-bound demo fixture could escape the new gate. | Freeze preserved inventories and require the exact fourteen-fixture source policy and 59-file demo. Independent negative controls cover these cases; earlier verifiers remain unchanged. [Review register](development/phase5/REVIEW_FINDINGS.md) |

The first complete candidate, `e539c0f`, failed at command 23 after its numerical
and demo commands passed. A later diagnostic replay did not convert that
failure into acceptance. An unexpected executor replacement then removed its
temporary receipt and outputs. Saved GitHub commits preserved the implementation
and entry archive; the source, newer fixes and local runtime were restored.
The [recovery record](development/phase5/INTERRUPTION_AND_RECOVERY.md) records
observations and losses explicitly. Lost machine evidence was not recreated.

## Evidence closure and publication boundary

Final local and CI receipts are intended for
`docs/evidence/phase5/local/acceptance.json` and
`docs/evidence/phase5/ci/acceptance.json`; this draft does not assert that either
exists or is accepted. Before closing this record, retain complete original
output archives, their SHA-256/inventories, Python and numerical logs, all
repeat evidence, final source/dependency checks and observed workflow identities.
Independently recheck downloaded CI bytes using the exact candidate's scripts,
imported helpers and frozen fixtures. Follow the
[retention guide](development/phase5/EVIDENCE_RETENTION.md).

Any later documentation/evidence commit must have its own published SHA and
observed CI status. Copies of candidate receipts certify only their recorded
candidate. Historical successes and focused checks cannot fill unexecuted gates.
The [agent ledger](development/phase5/AGENT_LEDGER.md) records actual delegated
work separately from scientific acceptance and remains an in-progress campaign
until its requested count is genuinely completed.

## Remaining limits and next milestone

This remains an independent, uncalibrated research model. Electron normalization,
white balance and camera mapping are assumptions; published transform equations
do not measure the synthetic camera's response. No measured ALEV4 color, 17-stop
result, proprietary REVEAL reconstruction or authentic ARRIRAW encoding is
established. Native MATLAB has not run these gates. Neither exact wire readback
nor same-runtime repeats establish cross-runtime random-stream identity.
Allocation guards support small crops; full Open Gate color development exceeds
the current bounds and has no memory/throughput benchmark.

After acceptance, the [unimplemented Phase 6 plan](PHASE6_PLAN.md) begins with a
**256-frame feasibility pilot**: two blocks, four supported exposure times,
dark and flat conditions, and sixteen frames per condition. Preserve complete
original captures while analyzing a declared 256×256 crop; record monitored
illumination, temperature, settings, extraction and coordinates. Establish the
observable domain and applicable noise assumptions before physical estimates.
The first deliverable is a reproducible acquisition/extraction record and
go/no-go report, followed by independently replicated training, selection and
held-out measurement sets. No camera measurements have yet been acquired.

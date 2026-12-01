# Phase 5 implementation and acceptance record

**Complete local acceptance PASSED in GNU Octave 9.4.0; overall Phase 5 release
acceptance remains OPEN pending hosted CI.** The published implementation
candidate is
[`f58da7608961410763f1d3dcc2f1302aba7a4968`](https://github.com/baabi-boo/ALEV4-Sensor-Emulator/commit/f58da7608961410763f1d3dcc2f1302aba7a4968).
Its clean local execution passed **24 command gates, 527 Python tests and
549 numerical groups**, all five failure harnesses and all five fresh-process
demo/repeat pairs. The full original outputs are retained; their artifact
semantics passed an independent replay. All six hosted candidate workflows were still **QUEUED** at the
latest recorded observation, **2026-12-01 20:55:03 UTC**. The queried Phase 5
job had no assigned runner or steps; no hosted runtime or CI acceptance is claimed.
[Latest CI observation](development/phase5/candidate-ci-latest.json),
[retained evidence](evidence/phase5/README.md),
[requirements-to-evidence matrix](development/phase5/ACCEPTANCE_MATRIX.md).

## Exact candidate and current execution

| Item | Recorded identity or status |
| --- | --- |
| Published implementation candidate | `f58da7608961410763f1d3dcc2f1302aba7a4968`, canonical branch `main` |
| Candidate tree | `bf69b3a8f014af3e61e3fa5dc0c80d67f620be7a` |
| Complete local aggregate | **PASSED**; original receipt has `status="passed"`, `release_accepted=true`, `development=false` |
| Local boundaries | `2026-12-01T19:58:45.517862+00:00` to `2026-12-01T20:32:09.692341+00:00`: **33 min 24 sec**; source clean at start and end |
| Local Python gate | **Passed**, exit 0: **527 tests in 66.239 seconds**, no skipped tests reported |
| Local numerical runtime | GNU Octave **9.4.0**, image **2.16.0**, statistics **1.7.3**; **549 numerical groups passed** |
| Python runtime observation | Replacement workspace **3.12.16**; the original pre-reset entry execution used **3.12.14** |
| ISETCam pin | `3e0253421752eb72f2d1353327dffd0d433abdaf` |
| ISETHdrsensor pin | `ee2dacceb456516de3ecefadd72955154cf3cabe` |
| Retained local outputs | **530 files**, including the receipt; **529** receipt inventory entries; complete ZIP **1,623,799 bytes** |
| Separate local Octave 8.4 aggregate | **Interrupted after gates 1–7**; 527 Python tests and 549 numerical groups passed; gate 8 and the remaining aggregate are incomplete. [Original partial outputs and observation](evidence/phase5/local84/record.json) |
| Phase 5 hosted CI | [Run 46732193713](https://github.com/baabi-boo/ALEV4-Sensor-Emulator/actions/runs/46732193713), job `142946296228`: **QUEUED** |
| Hosted runtime, completed receipt and CI archive recheck | **Pending; not observed** |
| Later documentation/evidence revisions | Separate source revisions; publication does not change the source identity of this candidate execution |

The [original local receipt](evidence/phase5/local/acceptance.json) records
24 zero-exit commands and final clean source/dependency checks from the separate
candidate checkout. The complete file inventory and both members of every
demo/repeat pair survive in the [retained archive](evidence/phase5/local/record.json).
The receipt's `release_accepted=true` applies to that completed local aggregate;
the project's overall release remains open until the required hosted evidence
is available. Later documentation is not part of the executed candidate.
The [runtime observation](development/phase5/runtime-observation.json) records
Python 3.12.16 separately because the aggregate records its executable path,
not a Python version field.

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
| **5E — artifacts, previews and acceptance** | Distinct versioned `ALEV4-SYNTHETIC-COLOR` typed bundles, exact native readback, independent deterministic replay and optional unchanged original-source binding. Separate declared previews, fourteen fixtures, strict report/failure controls and a 24-command aggregate preserve earlier phase gates. Complete local acceptance passed; hosted-CI release evidence remains pending. |

Observed codes, configuration and declared diagnostics determine development.
Hidden noiseless expectations, fixed maps and component draws never improve the
reconstruction. ADC rails, actual clipping, physical saturation and knownness
remain separate. Preview clipping and invalid-pixel replacement do not alter
scientific arrays or establish a camera look.

## Executed local inventory and acceptance gates

The complete local Octave 9.4 execution passed the following **frozen inventory**.
Hosted CI has not executed it. The
[matrix](development/phase5/ACCEPTANCE_MATRIX.md) maps concrete test functions
and negative controls to each requirement.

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

The same invocation passed **111 Phase 4 + 135 Phase 3 + 62 Phase 2 +
92 Phase 1 = 400 preserved groups**, including the real ISET prerequisites:
**549 distinct groups total**. Assertions and corruption cases within groups,
Python test methods and repeated executions are different counts.

| Aggregate commands | Observed local result |
| --- | --- |
| **1–2** | **Passed:** clean pinned dependencies; all 527 Python tests. |
| **3** | **Passed:** 149 Phase 5 groups and all 400 preserved numerical/ISET groups. |
| **4–8** | **Passed:** five runner-failure harnesses with inventories **1 / 5 / 43 / 163 / 219**. |
| **9–20** | **Passed:** each Phase 1–4 demo, separate-process repeat and independent artifact verifier. |
| **21–23** | **Passed:** Phase 5 demo, separate-process repeat and independent color/preview/source verification. |
| **24 and finalization** | **Passed:** clean pinned dependencies again, unchanged clean source, all zero exits, complete inventory and accepted local receipt. |

Failure harnesses use artificial suites to test orchestration. Phase 5's 219
listed scenarios comprise 218 intended nonzero child exits and one exit-zero
core-only case that remains nonrelease; a complete positive fixture control is
separate. These counts do not establish scientific or ISET execution.

The executed Phase 5 demonstration contains **14 frames and 59 files per primary
or repeat tree**. Exactly fixture 12 binds its two original structured files;
the other thirteen use in-memory observations. Earlier phases contain
**31 / 31 / 66 / 49 files** per corresponding tree. All five repeats came from
separate processes, have disjoint directory/file identities and match
byte-for-byte within this recorded runtime. The original receipts and retained
artifacts establish these local results. The
[demo figure](assets/phase5-color-demo.png) is an explanatory rendering of the
accepted synthetic fixtures, not a calibration measurement.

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

The [evidence index](evidence/phase5/README.md) distinguishes entry, local,
independent and failed-development evidence and explains exact-source replay.
The complete local ZIP contains **530 files** and has SHA-256
`eaf056517727560ea1d697f0b4576ec80f33ff0fbd8e136beac6a398d5fe7fd8`.
The [retention record](evidence/phase5/local/record.json) and
[archive audit](evidence/phase5/local/archive-audit.json) verify its bytes and
inventory; selected readable copies supplement the complete archive.

An [independent fresh extraction and semantic replay](evidence/phase5/independent/a094-semantic-replay/result.json)
ran all five artifact verifiers with the exact candidate's code, helpers and
frozen fixtures. Every process exited zero with empty stderr; all five stdout
receipts were byte-identical to the originals. This rechecks artifact semantics
and repeat evidence; it is not a new numerical execution or hosted CI.

A separate [Octave 8.4 native reader probe](evidence/phase5/independent/a095-cross-runtime/octave84_reads_octave94/execution.json)
read four actual Octave 9.4 color bundles, including the bound structured crop,
without changing scientific or source bytes. This establishes limited reader
compatibility. The full local Octave 8.4 compatibility aggregate was interrupted after
gates 1–7 passed, including 527 Python tests and 549 numerical groups. Gate 8
and the remaining aggregate are incomplete; the reader probe cannot replace
them. The [interrupted archive](evidence/phase5/local84/record.json) retains all
22 original files and the unchanged running, unaccepted receipt. There is no
original final inventory or ending source/dependency gate. Its authenticated
Ubuntu noble packages run on the existing Debian 13 host; it is not an Ubuntu
hosted-CI run.

All six hosted workflows remain queued. The queried Phase 5 job has no assigned
runner or steps, and the observations supply no actionable explanation.
There is no completed CI receipt or archive
to retain. Release closure requires actual hosted execution, retained original
outputs and independent exact-candidate replay of the downloaded CI archive.
The [queue diagnostic](development/phase5/ci-queue-diagnostic.json) and
[latest observation](development/phase5/candidate-ci-latest.json) preserve the
observations without attributing an unreported cause. Follow the
[retention guide](development/phase5/EVIDENCE_RETENTION.md) when those outputs exist.

Any later documentation/evidence commit must have its own published SHA and
observed CI status. Copies of candidate receipts certify only their recorded
candidate. Historical successes and focused checks cannot fill unexecuted gates.
The [agent ledger](development/phase5/AGENT_LEDGER.md) records **100 actual
distinct delegated workers and 100 numbered contribution reports**. The
requested delegation campaign is complete; its worker count does not close
the outstanding hosted-CI release gate or establish camera calibration.

## Remaining limits and next milestone

This remains an independent, uncalibrated research model. Electron normalization,
white balance and camera mapping are assumptions; published transform equations
do not measure the synthetic camera's response. No measured ALEV4 color, 17-stop
result, proprietary REVEAL reconstruction or authentic ARRIRAW encoding is
established. Native MATLAB has not run these gates. Neither exact wire readback
nor same-runtime repeats establish cross-runtime random-stream identity.
Allocation guards support small crops; full Open Gate color development exceeds
the current bounds and has no memory/throughput benchmark.

The [blank acquisition worksheet](PHASE6_PILOT_WORKSHEET.md) supplies fields for
the next contributor's measurements; it contains no acquired camera data.
After acceptance, the [unimplemented Phase 6 plan](PHASE6_PLAN.md) begins with a
**256-frame feasibility pilot**: two blocks, four supported exposure times,
dark and flat conditions, and sixteen frames per condition. Preserve complete
original captures while analyzing a declared 256×256 crop; record monitored
illumination, temperature, settings, extraction and coordinates. Establish the
observable domain and applicable noise assumptions before physical estimates.
The first deliverable is a reproducible acquisition/extraction record and
go/no-go report, followed by independently replicated training, selection and
held-out measurement sets. No camera measurements have yet been acquired.

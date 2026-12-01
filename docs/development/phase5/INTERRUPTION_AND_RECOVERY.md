# Phase 5 interrupted execution and recovery

This is a retrospective development record based on the coordinator's and
delegates' observations. It is **not an original execution receipt**, a
reconstructed log, or complete Phase 5 acceptance evidence. Around
**2026-12-01 19:49 UTC**, the execution environment was unexpectedly replaced.
The temporary checkout, numerical runtime, worktrees and unretained outputs
became unavailable before a complete Phase 5 acceptance run had succeeded.

## Observed first candidate failure

| Item | Observed identity or result |
| --- | --- |
| Candidate | [`e539c0f5245d3a497230c691d0930a205c08a1f9`](https://github.com/baabi-boo/ALEV4-Sensor-Emulator/commit/e539c0f5245d3a497230c691d0930a205c08a1f9) |
| Tree | `82e329131266fafb1f609c24869a14967dabd91c` |
| Execution start | `2026-12-01T19:08:04.464019+00:00` |
| Execution finish | `2026-12-01T19:42:34.669712+00:00` |
| Aggregate outcome | Failed; `release_accepted=false` |
| Commands 1–22 | Exit zero, including initial dependencies, Python, numerical gates, failure controls and demos/repeats |
| Command 23 | `phase5-artifact-verification`, exit one |
| Command 24 | Final dependency check not executed |

The first 22 commands included **494 Python tests**, **149 Phase 5 plus 400
preserved numerical groups**, all five runner-failure harnesses, and the
Phase 1–4 artifact verifiers. All five phases generated primary and
separate-process repeat demos. The observed repeat checks reported disjoint
file identities and equal corresponding bytes, with **31, 31, 66, 49 and 59
files** per tree for Phases 1–5 respectively. These counts describe that
candidate's observed execution; they do not substitute for a later source's
test count or retained acceptance receipt.

Command 23 reported `JSON keys must retain their exact portable field
spelling`. The numerical report contained the diagnostic field
`repaired_hashes_still_require_original_and_projection_validation`, whose
name has 64 characters. The verifier had applied the portable artifact
parser's 63-character field-name limit to numerical evidence.
[Delegate 069](agent-reports/a069.md) isolated this boundary: a temporary
in-process replacement of only the numerical-report loader successfully
replayed the actual artifacts before the environment replacement. The
original failed aggregate was not changed, and that diagnostic replay was
not complete release acceptance.

The failed receipt had no final file inventory or ending source-cleanliness
result. No result may be inferred for the unexecuted final dependency gate.
The original failed receipt, logs and raw output tree were lost with the
temporary environment. They are **not available for byte-level rechecking**.
No original receipt, archive digest or machine log is recreated here. The
[retention guide](EVIDENCE_RETENTION.md) records the same limitation.

## Source recovery and subsequent corrections

Two exact GitHub commit objects survived: the first candidate above and the
reviewed candidate
[`f7b88ee539b542fbd2fd2a890b5c906a6b6ccda3`](https://github.com/baabi-boo/ALEV4-Sensor-Emulator/commit/f7b88ee539b542fbd2fd2a890b5c906a6b6ccda3).
The latter preserved the implementation, review fixes and reports through
delegate 061, together with the complete
[Phase 4 entry evidence](../../evidence/phase5/entry/record.json). That entry
archive retains its own tested source; it does not certify Phase 5.

The coordinator restored the checkout from `f7b88ee` and anchored it on
[`work/phase5-100-agent-review`](https://github.com/baabi-boo/ALEV4-Sensor-Emulator/tree/work/phase5-100-agent-review).
Recovery work was separated by ownership:

- [Delegate 068](agent-reports/a068.md) restored the geometry-completeness
  fix and its regression patch from the author's retained task history. Its
  earlier 19-group/64-control Octave pass remains an observed pre-replacement
  result; the original scratch outputs are unavailable.
- [Delegate 069](agent-reports/a069.md) implemented a dedicated bounded
  numerical-report reader and executed new Python regression checks after
  restoration. Portable artifact and source-manifest rules remain unchanged.
- [Delegate 071](agent-reports/a071.md) shortened the diagnostic field to
  58 characters without changing assertions or frozen group identities.
- Delegate 073 was assigned to restore the lost documentation corrections
  and reports 062–067 from communicated outcomes, explicitly identifying
  those reports as task-history reconstructions rather than recovered originals.
- Delegate 072 was assigned to restore the task-local numerical runtime;
  the coordinator separately restored the pinned submodules. Their completion
  and checks require their own subsequent records.

Restoring source files does not restore lost execution evidence. Full Phase 5
acceptance still requires a **fresh output root**, the corrected exact source,
all 24 gates, ending source/dependency checks, and complete retained local and
CI evidence. Subsequent successful receipts must identify their own tested
commit and runtime. This historical failure record remains unchanged in
meaning even after a later candidate succeeds. No native MATLAB execution,
real-camera calibration or authentic ARRIRAW support was established here.

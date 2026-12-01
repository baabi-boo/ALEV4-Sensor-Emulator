# Phase 5 retained evidence

**The complete local Octave 9.4 acceptance passed at candidate `f58da76`.
Overall release acceptance remains OPEN pending hosted GitHub CI.** This index
keeps the executed source, original output bytes and independent checks
separate from historical entry evidence and interrupted development runs.
The [acceptance record](../../PHASE5_COMPLETION.md) explains the implementation,
executed gates, remaining release requirements and scientific limits.

## Evidence scopes

| Evidence | Source and observed result | Retained record |
| --- | --- | --- |
| Phase 4 entry baseline | `e0deb1cf4979f3dc9f56cef0f83f163cb4a13b47`: complete 20-gate Phase 4 local acceptance before Phase 5 implementation | [Entry record](entry/record.json), [original receipt](entry/acceptance.json), [complete archive](entry/entry-e0deb1c-octave-9.4.0.zip) |
| Complete Phase 5 local acceptance | `f58da7608961410763f1d3dcc2f1302aba7a4968`: all 24 gates, 527 Python tests and 549 numerical groups in Octave 9.4.0 | [Local record](local/record.json), [original receipt](local/acceptance.json), [complete archive](local/phase5-local-f58da76.zip), [archive audit](local/archive-audit.json) |
| Independent archive semantic replay | Fresh extraction; all five exact-candidate artifact verifiers exited zero with empty stderr and byte-identical original stdout receipts | [Replay result and log references](independent/a094-semantic-replay/result.json) |
| Limited native reader compatibility | Exact-candidate Octave 8.4 reader read four actual Octave 9.4 bundles, including the original-source-bound structured crop | [Scope and preserved attempts](independent/a095-cross-runtime/README.md), [successful execution](independent/a095-cross-runtime/octave84_reads_octave94/execution.json) |
| Separate full local Octave 8.4 attempt | Interrupted after gates 1–7 passed: 527 Python tests and all 549 numerical groups; gate 8 and the remaining aggregate are incomplete | [Interruption and retention record](local84/record.json), [unchanged original receipt](local84/acceptance.json), [all partial output bytes](local84/phase5-local84-interrupted-f58da76.zip), [retention inventory](local84/inventory.json); no completed acceptance is claimed |
| Failed candidate setup preflight | Separate `f58da76` attempt stopped at the dependency-origin check before Python unit or native suites | [Original failed files and explanation](development/failed-local-preflight/README.md) |
| Hosted GitHub CI | All six exact-candidate workflows still queued at 2026-12-01 20:55:03 UTC; the queried Phase 5 job has no assigned runner or steps. No completed CI receipt or archive | [Latest observation](../../development/phase5/candidate-ci-latest.json), [queue diagnostic](../../development/phase5/ci-queue-diagnostic.json) |

The earlier `e539c0f` candidate failed its final artifact-verifier gate before
an unexpected executor replacement removed its temporary outputs. The
[interruption and recovery account](../../development/phase5/INTERRUPTION_AND_RECOVERY.md)
records what was observed and lost. Those missing files were not reconstructed
as original evidence. Historical Phase 1–4 receipts retain their own source
identities and do not substitute for the new Phase 5 gates.

## Complete local archive

The accepted source tree is `bf69b3a8f014af3e61e3fa5dc0c80d67f620be7a`.
The run began at `2026-12-01T19:58:45.517862+00:00` and finished at
`2026-12-01T20:32:09.692341+00:00`, lasting **33 minutes 24 seconds**. Source and
pinned dependencies remained clean at both boundaries. Octave 9.4.0 used image
2.16.0 and statistics 1.7.3. The replacement workspace's separately observed
Python version was 3.12.16; the pre-reset entry execution's 3.12.14 remains
historical. See the [runtime observation](../../development/phase5/runtime-observation.json).

| Archive property | Value |
| --- | --- |
| File | `local/phase5-local-f58da76.zip` |
| Compressed bytes | **1,623,799** |
| Original output files / ZIP file members | **530** |
| Receipt inventory entries | **529**; the receipt does not inventory itself |
| Uncompressed file bytes | **20,399,175** |
| SHA-256 | `eaf056517727560ea1d697f0b4576ec80f33ff0fbd8e136beac6a398d5fe7fd8` |

The ZIP retains every original output file, including command stdout/stderr,
all numerical and failure reports, five primary/repeat artifact sets and the
aggregate receipt. Empty directories are not archived. The eleven readable
copies listed in [record.json](local/record.json) are a partial convenience
selection; the ZIP is the complete output collection. Original JSON, path
strings and timestamps are preserved, including temporary execution paths.

The five phases produced respectively **10 / 6 / 8 / 24 / 14 frames** and
**31 / 31 / 66 / 49 / 59 files** in each primary/repeat tree. Every pair was
created by separate processes, had distinct filesystem identities and matched
byte-for-byte within the recorded runtime. Exactly Phase 5 fixture 12 binds
its two unchanged structured source files. The scientific data remain
synthetic and uncalibrated; the [demo figure](../../assets/phase5-color-demo.png)
is a display illustration rather than additional validation evidence.

## Recheck the retained bytes using the exact source

Run the following from a checkout containing this evidence directory. It
creates fresh temporary directories, checks the archive before extraction and
uses a detached worktree at the original candidate. The audit helper belongs
to the later evidence-maintenance tooling; the five semantic verifiers and
their imports come from the executed candidate.

```bash
set -e
evidence_repo="$PWD"
candidate_commit=f58da7608961410763f1d3dcc2f1302aba7a4968
candidate_tree=bf69b3a8f014af3e61e3fa5dc0c80d67f620be7a
archive_path="$evidence_repo/docs/evidence/phase5/local/phase5-local-f58da76.zip"
candidate_repo=$(mktemp -d "${TMPDIR:-/tmp}/phase5-candidate.XXXXXX")
replay_root=$(mktemp -d "${TMPDIR:-/tmp}/phase5-evidence.XXXXXX")
git worktree add --detach "$candidate_repo" "$candidate_commit"
python3 "$evidence_repo/docs/development/phase5/audit_archive.py" \
  "$archive_path" --expected-commit "$candidate_commit" \
  --expected-tree "$candidate_tree"
python3 -m zipfile -e "$archive_path" "$replay_root"
for phase in 1 2 3 4 5; do
  python3 "$candidate_repo/scripts/verify_phase${phase}_artifacts.py" \
    "$replay_root/phase${phase}" --expected-commit "$candidate_commit" \
    --compare-dir "$replay_root/phase${phase}/demo-repeat"
done
```

Keep the repository layout: the five `scripts/verify_phaseN_artifacts.py`
files depend on candidate helpers including `scripts/phase5_reference.py`,
`scripts/phase5_report_contract.py`, and the frozen
`fixtures/phase5/reference-vectors.json` and `fixtures/phase5/sources.json`.
Copying only the verifier entrypoints is insufficient. Artifact replay uses
Python and retained outputs; rerunning numerical acceptance additionally
requires the pinned native dependencies and the
[documented complete command](../../PHASE5_USAGE.md#demos-and-acceptance-commands).

The retained [independent replay](independent/a094-semantic-replay/result.json)
performed this kind of fresh extraction using all 530 files. It checked exact
candidate code/fixture bytes, preserved inputs and extracted file identities,
and obtained all five original stdout receipts byte-for-byte. ZIP integrity
and deterministic replay do not cryptographically authenticate the original
process execution, camera capture or stochastic draws. The native reader
probe establishes four-bundle format compatibility, not reciprocal runtime
acceptance or cross-runtime random-stream identity.

## Remaining release boundary

The separate Octave 8.4 aggregate used authenticated Ubuntu noble packages on
the existing Debian 13 host. It was interrupted after gates 1–7, with gate 8
and the remaining aggregate incomplete. It is neither a full local pass nor a
hosted Ubuntu execution. Its original running, unaccepted receipt is preserved
unchanged in the [interrupted output archive](local84/record.json), together
with all **22 original files**. That ZIP is **328,384 bytes** with SHA-256
`fa0e5bab353d20235baef8f3df876132d6c3c3c03713ec2c23e6f4ad5d5b33d7`.
The separate retention inventory describes the saved snapshot; it does not
supply the missing aggregate finalization or ending source/dependency gate.
Twenty-one files also have readable copies. The complete numerical stderr,
including repeated upstream short-circuit and load-path warnings, remains
inside the ZIP without a redundant 12 MB loose copy. Its original numerical
command exited zero; an empty-stderr result is not claimed.

Hosted CI has not supplied an execution, receipt or archive. The recorded
queue state has no actionable explanation; it does not justify inferring a
billing, permission or concurrency cause. When hosted output becomes available,
retain its original bytes, source/runtime/job identities and independent
exact-candidate rechecks under a separate scope, following the
[retention guide](../../development/phase5/EVIDENCE_RETENTION.md).

Later documentation/evidence commits have their own identities and CI state.
They do not change the candidate SHA in an accepted receipt. Native MATLAB,
measured ALEV4 calibration, genuine ARRIRAW, proprietary REVEAL, demonstrated
17-stop performance and full Open Gate color throughput remain unverified.
The [blank Phase 6 pilot worksheet](../../PHASE6_PILOT_WORKSHEET.md) is ready for
future measurements; it contains no acquired camera data.

# Phase 5 development campaign

This campaign began on 2026-12-01 from canonical `main` at
`e0deb1cf4979f3dc9f56cef0f83f163cb4a13b47`, following the repository's
Phase 5 plan. **The requested 100 distinct delegated workers have completed
their recorded contributions, with 100 numbered reports in the
[actual delegation ledger](AGENT_LEDGER.md).** They worked in successive waves
because this environment permits three workers alongside the coordinator.
The coordinator, failed spawn attempts and follow-ups to existing workers
do not add to that count. Reports 062–067 are transparently reconstructed
history, as explained in the ledger and [recovery record](INTERRUPTION_AND_RECOVERY.md).

**Complete local Phase 5 acceptance passed in GNU Octave 9.4.0 at
`f58da7608961410763f1d3dcc2f1302aba7a4968`. Overall release acceptance remains
open pending hosted CI.** The [implementation and acceptance record](../../PHASE5_COMPLETION.md)
and [retained evidence index](../../evidence/phase5/README.md) separate this
executed result from the interrupted compatibility attempt and historical
entry evidence. Completing the delegated campaign does not close missing
scientific or hosted release gates.

## Entry and implementation boundaries

The five latest workflows for starting source `e0deb1c` were observed passing
through the connected GitHub account before implementation. The historical
Phase 4 candidate remains `ad036ef`; its receipts were not relabeled.
The first baseline Python execution passed all 316 tests. A separate clean
worktree at `e0deb1c` passed the complete Phase 4 acceptance entry command with
the unchanged pinned ISET dependencies: all 20 command gates, including
fresh-process repeats and independent artifact checks. The
[entry record](../../evidence/phase5/entry/record.json) identifies the exact
source, clean checks and SHA-256 of the complete retained evidence archive.
This satisfies the entry requirement; it is not Phase 5 acceptance.

GNU Octave 9.4.0, image 2.16.0 and statistics 1.7.3 were provisioned in this
chat's temporary workspace from signed Debian packages. No system installation,
dependency pin update, upstream source edit or native MATLAB pass is claimed.
The initial workspace used Python 3.12.14. After executor replacement, the
[interpreter observation](runtime-observation.json) and retention record identify
Python 3.12.16. Earlier entry results keep their original runtime association.
Runtime provisioning is distinct from test execution.

The implementation contract is [PHASE5_DESIGN.md](../../PHASE5_DESIGN.md),
the independently reviewed source register is
[PHASE5_SOURCES.md](../../PHASE5_SOURCES.md), and the separately versioned
wire contract is [PHASE5_ARTIFACTS.md](../../PHASE5_ARTIFACTS.md).
The camera mapping and electrons-per-unit reference remain explicit
assumptions. Existing sensor APIs, random streams and artifact identities are
preserved; color development uses recorded RAW observations and configuration.

## Executed outcome and retained evidence

The implementation adds deterministic development from observed synthetic RAW,
fixed bilinear Bayer interpolation, explicit assumed camera mapping, published
AWG4/XYZ/AP0 and signed LogC4 transforms, typed source-bound color artifacts,
and separate display previews. The [usage guide](../../PHASE5_USAGE.md) and
[requirements matrix](ACCEPTANCE_MATRIX.md) connect these interfaces to their
numerical, error-path and artifact checks.

| Evidence scope | Observed result and retained record |
| --- | --- |
| Complete local Octave 9.4 aggregate | All **24 commands**, **527 Python tests** and **549 numerical groups** passed, including all earlier phase/ISET requirements, five failure harnesses and five separate-process demo/repeat pairs. Source and pinned dependencies were clean at both boundaries. [Original receipt](../../evidence/phase5/local/acceptance.json), [retention record](../../evidence/phase5/local/record.json). |
| Original complete outputs | The full archive retains **530 original files**, including the receipt and its **529 inventory entries**. Eleven readable copies supplement the ZIP. Phase 5 has **14 fixtures and 59 files** in each primary/repeat tree. [Complete archive and inventory guide](../../evidence/phase5/README.md). |
| Independent artifact-semantic replay | Five exact-candidate verifiers read a fresh extraction; every process exited zero with empty stderr, and each stdout matched its original archived receipt byte-for-byte. This was artifact replay, not a new native aggregate. [Executed replay](../../evidence/phase5/independent/a094-semantic-replay/result.json). |
| Limited native reader compatibility | The Octave 8.4 candidate reader read four actual Octave 9.4 bundles, including the bound structured crop. This supplies limited reader evidence, not cross-runtime generation identity or complete acceptance. [Probe scope and retained attempts](../../evidence/phase5/independent/a095-cross-runtime/README.md). |
| Interrupted local Octave 8.4 aggregate | Gates **1–7** passed, including **527 Python tests and 549 numerical groups**. Gate 8 was interrupted; gates 9–24 and finalization did not run. All **22 original partial files** survive with their unchanged running, unaccepted receipt. [Interrupted output record](../../evidence/phase5/local84/record.json), [interpretation guide](../../evidence/phase5/local84/README.md). |
| Hosted candidate CI | All six workflows were **queued** at the retained **2026-12-01 20:55:03 UTC** observation. The queried Phase 5 job had no assigned runner or steps. No actionable cause or completed CI archive was reported. [Status observation](candidate-ci-latest.json), [queue diagnosis](ci-queue-diagnostic.json). |

The complete local run lasted **33 minutes 24 seconds**, from
`2026-12-01T19:58:45.517862+00:00` to
`2026-12-01T20:32:09.692341+00:00`. The local 8.4 compatibility packages were
authenticated Ubuntu noble packages running on the existing Debian 13 host;
that environment was not hosted Ubuntu CI. Its incomplete aggregate is never
merged into the accepted 9.4 receipt.

The [synthetic demo figure](../../assets/phase5-color-demo.png) displays the
actual fourteen preview fixtures with unchanged RGB values, masks/count
guidance and explicit display assumptions. Its [visual QA record](demo-figure.json)
does not supply calibration or additional scientific acceptance.

## Review and publication boundaries

The [source-preservation audit](source-preservation.json) confirms that the
implementation candidate preserved all 98 earlier MATLAB files, 23 earlier
Python files, five earlier workflows and the dependency pins. The final
[publication inventory](agent-reports/a098.md) checked 177 protected Git leaves,
file/archive scope and local links at its recorded snapshot. The
[acceptance-claim review](agent-reports/a099.md) matched the public status to
complete and interrupted original evidence. Their scopes, counts and exclusions
are explicit; they do not authenticate arbitrary executable state or future
publications. [Review findings](REVIEW_FINDINGS.md) record the concrete defects
and corrections from the campaign.

The tested candidate remains `f58da76`. Later documentation and evidence
commits have separate Git identities and CI observations; unchanged simulator
and acceptance-source bytes do not relabel an earlier execution as a later
commit's full acceptance. The coordinator owns final publication and its
observed workflow status.

## Evidence discipline and next milestone

Each report states its scope and actual edits/checks. A focused test does not
establish full release acceptance. The complete Phase 5 command preserves the
full Phase 1–4 numerical/ISET, failure, artifact and separate-process repeat
gates. Development receipts retain `release_accepted=false`. Any final source
or CI claim must identify the exact revision that executed it.

No camera captures were obtained and no measured calibration, 17-stop result,
proprietary REVEAL reconstruction or authentic ARRIRAW encoding is claimed.
Native MATLAB and full Open Gate color memory/throughput remain unverified.

Hosted release closure still requires actual workflow execution, retained
original outputs and exact-candidate independent rechecks of the downloaded
CI archive, following the [retention guide](EVIDENCE_RETENTION.md). The next
planned research milestone is the [Phase 6 controlled-measurement plan](../../PHASE6_PLAN.md)
and [blank 256-frame pilot worksheet](../../PHASE6_PILOT_WORKSHEET.md): two
blocks, four supported exposures, dark/flat conditions and sixteen frames per
cell, with lawful original capture preservation and verified extraction.
The worksheet is ready for future measurements; acquisition, parameter fitting
and calibrated profile release have not been implemented.

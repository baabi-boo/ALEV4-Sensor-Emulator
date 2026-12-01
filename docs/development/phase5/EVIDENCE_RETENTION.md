# Phase 5 evidence retention checklist

**Status: implementation aid; final local/CI acceptance and retention are pending.**
This is not an execution receipt. It supplements the
[24-command runner](../../../scripts/run_phase5_acceptance.py) and follows the
[Phase 4 retention convention](../../evidence/phase4/README.md), while retaining
complete local **and** CI output archives for Phase 5. The coordinator must
populate the final evidence index from observed files and GitHub results.

## Separate the evidence scopes

| Scope | Required source association and interpretation |
| --- | --- |
| Entry | Existing `entry/` identifies clean Phase 4 execution at `e0deb1cf4979f3dc9f56cef0f83f163cb4a13b47`; it is not Phase 5 acceptance. |
| Failed first candidate | `e539c0f5245d3a497230c691d0930a205c08a1f9`, tree `82e329131266fafb1f609c24869a14967dabd91c`; failure was observed, but the original output files became unavailable after executor replacement. Do not claim a retained original receipt or archive. |
| Accepted local candidate | Exact commit/tree, original aggregate receipt, numerical runtime, complete output archive and independent retention audit. Populate only after the complete run passes. |
| Accepted CI candidate | Exact commit/tree, original aggregate receipt, observed workflow/job/artifact metadata, original downloaded archive and independent replay audit. Record separately even when its source equals the local candidate. |
| Later publication | Commit that adds evidence, documentation or further fixes. Earlier receipts continue to certify their original source. Give the later commit its own observed CI status; do not relabel earlier receipts. |

Use revision-qualified archive filenames. Preserve original output-relative
paths beneath separate `local/`, `ci/` and `failed/` scopes. Readable selections
may supplement archives, but must be byte-identical copies with an explicit
statement that they are partial. Keep original command paths and timestamps;
do not rewrite them to match the retention location.

## What to retain and independently check

1. **Archive the complete output root**, including `acceptance.json`, every
   command's stdout/stderr (including empty files), all numerical reports and
   nested prerequisite reports, five runner-control reports, five phases'
   demo/repeat trees and verifier outputs. Do not add source checkouts,
   dependencies, downloaded publications or external camera datasets. Preserve
   the original CI download without recompression. Record each archive's byte
   size, SHA-256, member count and total expanded bytes.
2. **Check archive and receipt coverage.** Inspect members before extraction:
   reject duplicate or unsafe paths, absolute paths, traversal, symlinks and
   unsupported entries. Extract regular files into a new directory without
   replacing existing evidence. A successful aggregate's `files` inventory
   must cover every retained output file except its own `acceptance.json`,
   with exact sizes and SHA-256 values. Also hash the original receipt in the
   retention manifest. Confirm no missing or extra output members. For failed
   runs lacking a final inventory, generate a separate retention-time inventory
   and label its scope; do not insert it into the original receipt.
3. **Validate the aggregate, not just the artifact verifier.** Require phase 5,
   `status="passed"`, `release_accepted=true`, `development=false`, clean
   source at both boundaries, the intended source commit/tree, and all 24
   expected ordered commands with exit zero. Retain both dependency logs and
   compare their pins with that candidate's gitlinks. Merely observing Git
   HEADs in numerical provenance does not prove cleanliness or matching pins.
4. **Read the actual inventories.** Retain the full Python test log and report
   the executed test count for each source/runtime; never substitute discovery
   counts or a previous candidate's total. The frozen numerical inventory is
   149 Phase 5 + 111 Phase 4 + 135 Phase 3 + 62 Phase 2 + 92 Phase 1 = **549
   distinct groups**. Check required suite identities, ordered group names and
   ISET prerequisites. Internal assertions, repeated runs and artificial
   runner controls do not increase this group count. Record each control
   report separately; Phase 5 has 219 listed scenarios, 218 expected nonzero
   child exits and a separately counted positive fixture control.
5. **Preserve repeat evidence.** Require all five original
   `repeat_identity_checks` to pass, nonaliased, with file counts matching the
   actual primary/repeat trees: 31, 31, 66, 49 and 59 for Phases 1–5. Inspect
   the ten separate demo commands and the five verifier receipts. Phase 5's
   14 frames include the frozen source-bound structured crop and exact preview
   bytes. Extracted file identities cannot retrospectively prove original
   process independence; the original aggregate records those checks.
6. **Recheck downloaded bytes using the tested verifier source.** Obtain code
   from the accepted commit, not the current mutable checkout. Preserve its
   `scripts/` and `fixtures/phase5/` layout: Phase 5 additionally imports
   `phase5_reference.py` and `phase5_report_contract.py`, and the reference
   reader needs `sources.json` and `reference-vectors.json`. Include the
   inherited verifier modules. Hash the extracted code/data against that Git
   object, then run all five artifact verifiers with the full candidate SHA
   and each extracted `demo-repeat`. Retain exact argv, Python version,
   timestamps, exit statuses, stdout/stderr and before/after evidence hashes.
   This replay does not rerun Octave or Python unit tests. Phase 5 verifier
   success intentionally retains `complete_phase_acceptance=false` and
   `release_accepted=false`; only the complete aggregate establishes acceptance.
7. **Retain observed CI metadata before expiry.** Save the run's `head_sha`,
   event, attempt, status/conclusion and timestamps; job/step results; artifact
   ID/name, creation/expiry, GitHub digest if supplied; and public run/job URLs.
   Compare the downloaded digest with GitHub's value when present. Record the
   six relevant workflow outcomes separately: repository integrity and Phases
   1–5. The Phase 5 artifact retention is 14 days. `if: always()` is not proof
   that an upload completed after cancellation or timeout; inspect the result.

## Proposed final index fields

The final `docs/evidence/phase5/manifest.json` should record these fields; this
table proposes a retention schema and does not alter the runner's schema.

| Section | Minimum contents |
| --- | --- |
| `candidate` | Full commit, tree, observed branch, commit URL, both dependency gitlinks. |
| `executions.local` / `executions.ci` | Receipt path/hash, original output root, source association, start/finish, runtime/version, Python runtime, gate and group counts, Python tests actually executed, source/dependency boundary checks. |
| `archives` | Scope, path, original download/source identity, size, SHA-256, member/expanded-byte totals, complete-coverage result, whether recompressed (false for CI). |
| `ci` | Observation time, run/job/artifact IDs and URLs, attempt, head SHA, workflow conclusions, artifact expiry/digest, metadata file paths. |
| `independent_rechecks` | Exact candidate code/data hashes, execution receipts, verifier outcomes, unchanged input checks and precise scope limits. |
| `failed_candidates` | Original source/tree, observed executed and unexecuted gates, available receipt/error/log/archive paths and hashes, separate retention inventory if needed. Explicitly mark unavailable originals; never manufacture their hashes or reconstruct them as original evidence. |
| `publication` | Later commit and separately observed CI status; unknown values remain null with an explicit pending explanation. |
| `files` | Every retained relative file path, byte size, SHA-256, evidence scope and original source/member. Exclude the manifest itself from its hash inventory. |
| `limits` | Synthetic/uncalibrated assumptions; no native MATLAB execution, real-camera calibration, authentic ARRIRAW or full-frame benchmark claim. |

## Observed first failure; original outputs unavailable

Before executor replacement, delegate 070 directly inspected the original
`e539c0f` aggregate. It ran from
`2026-12-01T19:08:04.464019+00:00` to
`2026-12-01T19:42:34.669712+00:00`. Its first 22 commands exited zero;
command 23, `phase5-artifact-verification`, exited one with
`JSON keys must retain their exact portable field spelling`. It recorded 494
Python tests and successful numerical/demo execution, but aggregate
`status="failed"` and `release_accepted=false` remain authoritative.

Command 24 was not executed. The observed receipt consequently had no final
`files` inventory or `source_clean_at_end` field. Do not infer either result
from later inspection. The executor was subsequently replaced and the original
output tree was no longer available. This paragraph is an account of observed
results, not a retained byte-verifiable receipt, archive or reproduction of the
original logs. Do not recreate those files and label them original evidence.

If original outputs are later recovered, retain them without mutation and
record their recovery source. A corrected verifier's later replay would be a
separate execution with its own code identity; it could not convert the failed
historical aggregate into a successful run. Complete acceptance requires a
fresh output root and the fully corrected candidate.

# Failed local dependency preflight

This directory retains a **failed setup attempt**, not Phase 5 acceptance.
The three files under [`original/`](original/acceptance.json) are unchanged
copies of the complete small output tree produced at candidate
`f58da7608961410763f1d3dcc2f1302aba7a4968`, tree
`bf69b3a8f014af3e61e3fa5dc0c80d67f620be7a`.
The separate [retention record](record.json) supplies retention-time hashes,
byte counts and observations; it is not an original execution receipt.

The attempt ran from `2026-12-01T19:58:26.744984+00:00` to
`2026-12-01T19:58:26.816546+00:00`. Its sole command,
`dependencies-before`, exited **1**. The
[original error output](original/logs/01-dependencies-before.stderr.txt) says:

```text
FAIL: Checkout origin differs from the declared dependency: third_party/isetcam.
```

The clean checkout's dependencies had been cloned from local object stores,
so their origin URLs did not yet match the canonical URLs declared by the
project. The coordinator corrected those URLs without changing either pinned
commit, checked the dependencies, and started a new attempt in the distinct
`outputs/phase5-acceptance-f58da76` directory. This retention task subsequently
read the corrected URLs and exact pinned HEADs; those observations are recorded
separately and do not rewrite the failed preflight.

The original receipt records `status="failed"` and
`release_accepted=false`. Its `development=false` flag indicates the strict
invocation mode, not successful acceptance. It records source cleanliness at
the start, but no ending source-cleanliness result or final execution file
inventory. The final dependency check was never reached.

Only the Python dependency-verification script ran. **The Python unit-test
suite, native numerical suites, failure harnesses, demos, repeats and artifact
verifiers did not run in this attempt.** The receipt's repeat list is empty.

| Unchanged original file | Bytes |
| --- | ---: |
| `original/acceptance.json` | 1,195 |
| `original/logs/01-dependencies-before.stderr.txt` | 81 |
| `original/logs/01-dependencies-before.stdout.txt` | 0 |
| **Total** | **1,276** |

All three copies were compared byte for byte with the source tree before and
after copying. Their SHA-256 values are in `record.json`. No lost file from
the earlier `e539c0f` attempt was recreated; that separate failure and executor
replacement are described in the
[retrospective recovery narrative](../../../../development/phase5/INTERRUPTION_AND_RECOVERY.md).

# Interrupted local Octave 8.4 execution

**This is an interrupted, unaccepted aggregate.** Its original
[receipt](acceptance.json) remains unchanged with `status="running"` and
`release_accepted=false`. Seven commands completed with exit zero; command 8,
the Phase 5 runner-failure harness, has no recorded completed exit. Commands
9–24, aggregate demo/repeat checks, final dependency/source checks and the
aggregate's final file inventory did not execute. No complete Octave 8.4 or
GitHub-hosted CI acceptance is claimed.

The [separate retention record](record.json) and
[retention-time inventory](inventory.json) describe the preserved bytes. They
are not rewritten execution receipts or a completed aggregate inventory.
The archive [phase5-local84-interrupted-f58da76.zip](phase5-local84-interrupted-f58da76.zip)
contains **all 22 original output files**, totaling **12,748,356 bytes**
uncompressed. Its **328,384 bytes** have SHA-256:

```text
fa0e5bab353d20235baef8f3df876132d6c3c3c03713ec2c23e6f4ad5d5b33d7
```

## What actually completed

The exact candidate is `f58da7608961410763f1d3dcc2f1302aba7a4968`, tree
`bf69b3a8f014af3e61e3fa5dc0c80d67f620be7a`. The run began at
`2026-12-01T20:16:49.026657+00:00` with clean source and matching pinned
dependencies. GNU Octave **8.4.0**, image **2.14.0** and statistics **1.6.3**
were supplied by authenticated Ubuntu noble-release packages on the existing
Debian 13 amd64 host; this is a local compatibility environment.

- All **527 Python tests** passed in **79.241 seconds**.
- The complete native numerical chain passed **149 Phase 5 + 111 Phase 4 +
  135 Phase 3 + 62 Phase 2 + 92 Phase 1 = 549 groups**, including required
  ISET checks. The [original numerical report](phase5/validation/phase5-validation.json)
  identifies the runtime and exact source. The candidate's strict numerical
  report checker also accepted that retained report; this was a report check,
  not a new native execution or complete artifact-verifier run.
- The Phase 1–4 runner-failure harness commands completed with exit zero.
  The Phase 5 harness did not record completion. Its original empty stdout
  and stderr are retained.

The execution tool was interrupted. The original process handle subsequently
reported unavailable; command-8 files stopped changing at 20:41:51 UTC, and
the remaining harness fixture stopped changing at 20:42:07 UTC. These states
were still unchanged at 20:56:10 UTC. Each fixture subprocess has a 60-second
timeout. The exact process termination time is not asserted. The coordinator
directed preservation of this interrupted attempt without another full rerun.

## Large warning log and readable selection

Twenty-one original files have readable copies here. The remaining original,
`logs/03-all-numerical-gates.stderr.txt`, is preserved **in full inside the ZIP**
and at its original execution location. Its redundant 12,080,462-byte loose
copy was omitted from this directory.

That log contains repeated ISET/Octave compatibility warnings and call stacks:
**20,840** MATLAB-style short-circuit warnings for `|`, **56** for `&`, and
**42** load-path warnings. There are **no lines beginning `error:`**. These
prefix counts describe the log; the numerical command's actual exit zero and
complete report establish its recorded result. No warning was suppressed or
removed from the original evidence.

Archive member bytes, readable copies and original file identities/hashes
were compared during retention. The source was still at the expected clean
revision when observed afterward; that separate observation does not replace
the unexecuted aggregate ending gate. The passed-only retention helper and
passed-archive auditor were not used for this interrupted attempt.

# Coordinating implementation and integration

This record describes work by the coordinating agent, which is separate from
the requested 100 numbered delegates. It is development evidence, not a
clean-source Phase 5 acceptance receipt.

## Contributions

- Froze the numerical and artifact contracts before implementation, coordinated
  exclusive file ownership, and reconciled observed-input, diagnostic-knownness,
  retained-value and exact-source configuration interfaces between contributors.
- Provisioned a task-local GNU Octave 9.4.0 runtime from signed Debian packages
  and ran the clean `e0deb1c` Phase 4 entry acceptance in a separate worktree.
  The complete 20-command receipt/archive is retained under
  `docs/evidence/phase5/entry/` with its original source identity.
- Implemented bounded represented-value accounting and the separate assumed
  sRGB preview API, with a 13-group native preview suite. The preview calculation
  uses the reviewed AWG4/XYZ and W3C sRGB definitions; exposure, hard clipping,
  invalid-pixel policy and camera-as-sRGB display remain explicit assumptions.
- Added the ten-suite numerical runner, 24-command aggregate acceptance runner,
  Phase 5 CI workflow and 219-scenario actual-Octave runner-failure harness.
  These preserve the prior acceptance chain and distinguish artificial controls
  from numerical execution and complete release acceptance.
- Wrote executable usage examples and updated architecture, roadmap and working
  rules while retaining historical Phase 1–4 acceptance identities.

## Focused execution before aggregate acceptance

The preview suite passed all 13 groups in GNU Octave 9.4.0. The profile,
mapped/unmapped development, preview and analytical AWG4/LogC4 examples in
`PHASE5_USAGE.md` executed successfully in that same runtime. Matrix/vector and
curve examples included signed and over-range inputs.

```bash
python3 scripts/test_phase5_runner_failure.py \
  --octave /workspace/scratch/396522f6c482/runtime/bin/octave
```

This command passed 219 failure/control scenarios, with 218 expected nonzero
process exits. Each temporary fixture copied the production runner, setup and
provenance helper unchanged. The controls test missing/skipped/malformed suites,
the full prerequisite chain, stale-success invalidation, report-write failures
and a process failure after a reported success. They did not execute scientific
numerical suites or ISET computation and report those facts explicitly.

The 14 preliminary in-memory demonstration previews were visually inspected as
an annotated contact sheet. Invalid pixels and unknown physical state remained
identified; the inspection made no color-calibration claim. The final accepted
demonstration and its source binding are assessed by the aggregate evidence.

Complete release commands, exact source revisions, final test counts, CI and
archive verification are recorded separately after those operations execute.
Native MATLAB has not been run in this environment.

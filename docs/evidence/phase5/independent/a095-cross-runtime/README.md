# Limited native cross-runtime readback

**Status: four selected Octave 9.4.0 bundles passed native readback in Octave
8.4.0.** The fresh process ran from 2026-12-01T20:35:27.761147+00:00 to
2026-12-01T20:35:36.825513+00:00, exited **0**, and emitted empty stderr.
The [execution record](octave84_reads_octave94/execution.json) retains the
exact command, candidate/tree, original file inventory and output digests.
The [unmodified native JSON output](octave84_reads_octave94/native.stdout.json)
contains the actual decoded shapes, domains, bindings and file hashes.

The [executed probe](a095_read_four.m) used the exact `f58da76` reader in
GNU Octave 8.4.0 to read four actual Octave 9.4.0 bundles:

| Fixture | Selected coverage |
| --- | --- |
| `color_patches` | Explicit nonidentity assumed mapping and white balance; 6×8 RGB. |
| `unmapped_camera` | Camera-linear terminal domain and canonical empty mapped stages; 6×8 RGB. |
| `dual_rails` | Retained dual-path rail/clipping/physical-state diagnostics; 6×8 RGB. |
| `structured_crop_dual` | 4×5 crop, BGGR parity and two unchanged original structured source files. |

All four native validation calls passed. The three mapped results retained
`awg4_logc4`; `unmapped_camera` retained `camera_rgb_linear` with empty mapped
stages. RGB arrays were binary64, shaped 6×8×3 for the first three and 4×5×3
for the structured crop. The latter preserved BGGR parity, ROI `[2 2 4 5]`,
`bundle_observation` / `structured` binding and `exact_source_binary64` policy.
Its two original source files were validated by the existing native reader.

The probe checked producer/reader versions, candidate source identity,
classes, shapes, domains, binding and hashes of ten selected scientific files.
Caller RNG and file handles were unchanged. The coordinating process also
verified that all **59 original demo files** retained their bytes and identities,
and that the reader checkout retained the exact candidate/tree and clean status.
No reciprocal 9.4-reading-8.4 check has executed. This result covers these four
wire-format reads only. It does not establish identical
cross-runtime generation or random streams, general Unicode interchange,
native MATLAB compatibility, camera calibration, or hosted CI execution.
Both local runtimes use the Debian 13 host; the 8.4 runtime uses authenticated
Ubuntu noble packages and compatible host libraries.

To reproduce, run a fresh process from the exact candidate's clean checkout,
adding its `matlab` directory and this probe directory to the path. Call
`setup_project(false)` followed by
`a095_read_four(demo_path, '9.4.0', '8.4.0')`, and capture the JSON-encoded
return value, command, stdout/stderr, process exit and input hashes. Store
original execution output separately from this explanatory record. The input
demo must remain untouched. A reciprocal read is optional and must be recorded
separately if it actually executes.

## Preserved reporting correction

The [first attempt](attempt1-report-shape/coordination-note.json) completed all
four native reads, exited 0 and preserved the inputs, but its diagnostic
constructor expanded a cell-valued file list into multiple records per bundle.
The outer Python presentation therefore exited 1 after recording the native
checks. Its original machine outputs and exact probe are preserved unchanged
under `attempt1-report-shape/`. Wrapping that cell value and asserting scalar
records corrected the reporting helper. The fresh successful execution linked
above used the corrected probe; no simulator or acceptance source was changed.

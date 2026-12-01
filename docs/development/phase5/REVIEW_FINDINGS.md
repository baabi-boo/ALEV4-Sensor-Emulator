# Phase 5 review findings and disposition

This register separates actual defects, contract clarifications and focused
checks from complete release acceptance. Reports identify the source state
they inspected; a static finding is not described as an executed bypass.
The [retained clean local acceptance](../../evidence/phase5/local/record.json)
identifies the integrated source that executed all gates: `f58da76`. Its
complete Octave 9.4.0 run passed; hosted CI remains a separate pending gate.

| Finding | Resolution and executed evidence |
| --- | --- |
| [a022](agent-reports/a022.md): usage confused input `full_well_saturated` with normalized output `physical_saturated`, and described optional mapping as an optional profile. | Corrected the field/domain guidance and retained the mandatory explicit reference. A previously uncovered standalone usage example passed Octave 9.4.0. |
| [a031](agent-reports/a031.md), [a034](agent-reports/a034.md): native profile character rows can contain bytes that are not exportable Unicode. | The narrow probe showed safe rejection before any target/stage creation, with unchanged RNG/handles, while valid UTF-8 `é` and `λ😀` roundtripped. [a038](agent-reports/a038.md) documented this runtime/wire distinction. No profile acceptance or wire format was changed. |
| [a036](agent-reports/a036.md): a cleanup warning promoted to an error could replace the original source-copy failure. | [a037](agent-reports/a037.md) protected nested cleanup before rethrow. The new regression failed before the fix, then all 12 focused write/source-copy cases passed; independent warnings-off and warnings-as-errors probes preserved the original exception, foreign files, absent target, RNG and handles. |
| [a040](agent-reports/a040.md): native readers accepted a single-bin column-shaped QE source that Python rejected. | [a043](agent-reports/a043.md) canonicalized copied direct single/dual configuration locally, preserving source bytes, parsed metadata and exact numerical bits. Spatial/structured behavior and earlier readers are unchanged. |
| [a042](agent-reports/a042.md): Python accepted unsupported JSON values in ignored source metadata that native preflight rejects. | [a043](agent-reports/a043.md) added whole-value grammar validation at the new intake boundary. The source suite passed 23 methods, including four new methods with 174 subcases; 36 native JSON grammar controls and 16 native source controls also passed. |
| [a041](agent-reports/a041.md): replay tolerance needed clearer documentation. | Recorded exact finite/sign/zero rules, stage budgets and the no-absolute-floor numerical allowance in the artifact contract. The supplied threshold bundle and 33 threshold-neighbor comparisons passed, without claiming universal cross-runtime bounds or bitwise authenticity. |
| [a044](agent-reports/a044.md): a diagnostic called 18 serialization checks independent RGB numerical samples. | Renamed the diagnostic to `rgb_serialization_samples=18` and separately reported `independent_rgb_numeric_anchors=3`. Numerical assertions and group inventory are unchanged. |
| [a045](agent-reports/a045.md): inherited report validation could accept repaired truncations of Phase 3/2 groups and reduced Phase 1 counts. | [a047](agent-reports/a047.md) added a Phase 5-local frozen contract for Phase 3's 135, Phase 2's 62 and Phase 1's 92 groups. Existing historical names are retained; no ISET group records are invented. Fourteen focused contract tests and 22 numerical/CLI/failure tests passed, including 27 prior-phase CLI reductions. Earlier verifiers remain unchanged. |
| [a046](agent-reports/a046.md): artifact prose implied acceptance supplied a camera-calibration check. | Corrected the text: aggregate acceptance checks clean source and dependencies; camera calibration remains outside scope. |
| [a048](agent-reports/a048.md): an initial tree-read failure could leave a reserved output directory without a receipt. | The coordinator moved that source read before directory creation. A targeted injected Git failure propagated, created no output and executed no gates. This was an evidence-lifecycle issue, not a false-release path. |
| [a050](agent-reports/a050.md): the frozen demo did not reject an extra source-backed fixture. | [a051](agent-reports/a051.md) reproduced acceptance of an internally consistent artificial 61-file demo/repeat. [a047](agent-reports/a047.md) enforced in-memory binding for the other thirteen fixtures and exactly 59 demo files. All four focused controls passed, including a real general structured-single bundle positive; the general API remains flexible. |
| [a054](agent-reports/a054.md): public prose attributed exposure/seed history to every color bundle. | Corrected the in-memory versus copied-source history distinction and made full Open Gate rejection under Phase 5 allocation guards explicit. Historical source and acceptance claims remain unchanged. |
| [a062](agent-reports/a062.md): the future measurement plan needed explicit EMVA General applicability and independent session replication. | [a065](agent-reports/a065.md), restored by [a073](agent-reports/a073.md), required temporal independence and stationary, spatially invariant noise before that analysis; persistent correlation requires a separately declared empirical protocol. Training/selection/held-out roles are distinct from independent session replication. The plan remains unimplemented. |
| [a064](agent-reports/a064.md): preview counters described different populations ambiguously. | [a066](agent-reports/a066.md), restored by [a073](agent-reports/a073.md), documented disjoint invalid/unknown pixel counts and clipping counts over all display components before invalid-pixel replacement. Renderer behavior is unchanged. |
| [a067](agent-reports/a067.md): incomplete retained geometry could acquire constructor defaults and lose coordinate identity. | [a068](agent-reports/a068.md) required the exact complete seven-field schema before canonicalization. The 19-group normalization suite passed with 64 new omission/unknown-field rejection controls before executor replacement; the author restored the exact patch afterward. The complete integrated `f58da76` source then passed the fresh Octave 9.4.0 aggregate, including this suite. |
| First complete candidate: numerical report parsing applied the artifact wire format's 63-character key limit to a 64-character diagnostic. | [a069](agent-reports/a069.md) separated bounded numerical-evidence parsing from unchanged artifact/source parsing. Ten new tests and 46 combined report tests passed after restoration. [a071](agent-reports/a071.md) also shortened the producer diagnostic to 58 characters without changing assertions or frozen group names. The first aggregate remains failed. |

The combined Phase 5 Python regression after the source/report/demo fixes
passed **201 tests** under Python **3.12.14**, with no skipped tests. This is
focused integration evidence, not the aggregate clean-source release gate.
The subsequent complete clean-source run at **`f58da76`** passed **527 Python
tests** under Python **3.12.16**, **149 Phase 5 numerical groups across ten
suites**, and **400 preserved Phase 1–4 groups** under Octave **9.4.0**. All
**24 aggregate commands** exited zero, including **219 Phase 5 failure
scenarios**, complete demos, independent verification and fresh-process
repeats. The native artifact suite passed **21 groups and 305 cases**, including
the added cleanup control. The [original aggregate receipt](../../evidence/phase5/local/acceptance.json)
and [complete archived output record](../../evidence/phase5/local/record.json)
retain their original source identity; these results do not imply hosted CI
or native MATLAB execution.

An unexpected executor replacement removed temporary working outputs after the
first failed aggregate. Saved GitHub commits preserved the implementation and
entry archive. The [recovery record](INTERRUPTION_AND_RECOVERY.md) distinguishes
pre-reset observations and reconstructed task reports from the separately
executed, retained fresh acceptance; no lost receipt was recreated or relabeled.

No review finding established a calibrated camera response, authentic RAW
capture, measured dynamic range, or native MATLAB execution. Read the exact
reports for what was executed, inspected, corrected and left outside scope.

# Phase 5 review findings and disposition

This register separates actual defects, contract clarifications and focused
checks from complete release acceptance. Reports identify the source state
they inspected; a static finding is not described as an executed bypass.
The clean acceptance record will identify the complete source that executes
all gates after integration.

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

The combined Phase 5 Python regression after the source/report/demo fixes
passed **201 tests** under Python **3.12.14**, with no skipped tests. This is
focused integration evidence, not the aggregate clean-source release gate.
The native Phase 5 inventory remains **149 groups across ten suites**; the
runner-failure inventory remains **219 scenarios**. The updated native artifact
group adds one targeted cleanup case; its complete execution belongs to the
new aggregate receipt.

No review finding established a calibrated camera response, authentic RAW
capture, measured dynamic range, or native MATLAB execution. Read the exact
reports for what was executed, inspected, corrected and left outside scope.

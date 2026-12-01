# Phase 6 pilot acquisition worksheet

**BLANK TEMPLATE — Phase 6 remains PLANNED, NOT IMPLEMENTED.** No hardware access,
capture, measurement, extraction or calibration is established by this document.
Fill and freeze the protocol before acquisition; retain every amendment. The
[Phase 6 plan](PHASE6_PLAN.md) governs this worksheet. Its
[primary-source register](PHASE6_PLAN.md#primary-sources-and-reviewed-boundaries)
identifies the methodological and camera-documentation references; this pilot
does not establish EMVA conformity or release a calibrated profile.

## 1. Freeze identity, access and the intended comparison

| Required field | Enter before capture |
| --- | --- |
| Worksheet/protocol version; frozen UTC; operator; public session ID | ______ |
| Accepted Phase 5 revision and acceptance evidence; analysis revision/runtime | ______ |
| Intended observable comparison and units; quantities left unidentified | ______ |
| Camera/body public ID, model variant, hardware and installed SUP | ______ |
| Private serial-to-public-ID record; asset owner and acquisition permission | ______ |
| Usage/redistribution terms, publication restrictions and authorized summaries | ______ |
| Original storage under excluded `data/raw/`; derived private `data/calibration/` location | ______ |
| Separate backup location, hash-verification method and responsible operator | ______ |
| Lawful body access, operator, stable flat source and proven extraction available? | ______ |

Begin implementation only from an identified accepted Phase 5 revision. Keep
private serials and personal details out of public manifests. A downloadable
sample does not establish redistribution rights. Preserve immutable originals
and a separately verified backup; never overwrite a failed acquisition.

## 2. Freeze settings, coordinates and extraction

| Control | Fixed value, evidence or explicit unknown |
| --- | --- |
| Normal recording mode, full recorded resolution, codec, bit depth and sampling | ______ |
| Frame rate (proposed 24 fps), actual exposure seconds and shutter settings | ______ |
| EI, manual white balance/tint, texture, look and pixel-mask/correction state | ______ |
| ES disabled where available; unavoidable/unknown processing and its consequences | ______ |
| Lens ID, focus, aperture, distance, ND/filters and illumination geometry | ______ |
| Dark-acquisition method and stray-light check; fixed flat-source setting | ______ |
| Full-frame orientation and coordinate reference; native sensor origin if known | ______ |
| Central analysis ROI, one-based recorded-frame `[row_start column_start 256 256]` | ______ |
| CFA at crop origin or channel order; any crop/rotation/flip transform | ______ |
| Authorized extraction tool/version/settings; exact command or saved recipe | ______ |
| Output type, scale, units, black handling, channel order, masks and every transform | ______ |
| Extraction replay procedure, expected comparisons and handling of discrepancies | ______ |

Retain complete original clips and full-frame coordinates, even though analysis
uses one declared **256×256** crop. Do not infer a physical sensor crop origin
from recorded-frame coordinates. ARRIRAW logarithmic samples are not linear ADC
DN and must not be decoded with Phase 5 LogC4 merely because both are logarithmic.
An output-domain declaration must distinguish camera-system output from electrons
or native sensor RGB; record immutable and unknown processing honestly.

## 3. Freeze monitoring, settling and decision rules

| Field | Planned method / log reference |
| --- | --- |
| Ambient/housing/reported sensor temperature channels, precision and calibration | ______ |
| Warm-up history, fan mode, power and temperature trace timestamps | ______ |
| Source spectrum, optical plane, uniformity and irradiance-monitor instrument | ______ |
| Monitor calibration/uncertainty, sampling times, drift estimator and reference | ______ |
| Settling intervals, discarded-frame rules and reasons, frozen before capture | ______ |
| Separation between blocks; block 2 preassigned as the repeat check | ______ |
| Usable-sample/rail definitions and declared comparison metrics | ______ |
| Handling of missing monitoring, unexpected drift, flicker, flare or correlation | ______ |

The project pilot limits are **sensor-temperature change ≤0.5 °C over five
minutes** and **monitored irradiance drift ≤0.2% within each block**. Record the
observed values, estimator and measurement precision. If monitoring cannot
resolve these limits, stop the quantitative route and record the limitation and
proposed redesign. At the longest exposure, set the fixed flat source to about
half the usable output range, without rail occupancy in the analysis crop.
Retain signed values, rails and all originals; do not silently repair defects,
denoise, discard clipped pixels or normalize away frame-to-frame drift.

## 4. Acquisition schedule — 16 cells, 16 retained frames each

The fractions below are **proposed defaults**, not confirmed camera settings.
Verify actual supported settings at the selected frame rate. If unavailable,
freeze four supported doubling exposure times before capture and record the
amendment. Record actual seconds for every cell. Each cell retains **16 successive
frames**; full clips also preserve settling/discard history. Cell IDs are labels,
not a claim that the listed order has already been executed.

| Cell | Block | Condition | Proposed exposure (s) | Actual exposure (s) | Clip, 16 frame IDs and acquisition-log reference |
| --- | ---: | --- | --- | --- | --- |
| B1-E1-D | 1 | Dark | 1/384 | ______ | ______ |
| B1-E1-F | 1 | Flat | 1/384 | ______ | ______ |
| B1-E2-D | 1 | Dark | 1/192 | ______ | ______ |
| B1-E2-F | 1 | Flat | 1/192 | ______ | ______ |
| B1-E3-D | 1 | Dark | 1/96 | ______ | ______ |
| B1-E3-F | 1 | Flat | 1/96 | ______ | ______ |
| B1-E4-D | 1 | Dark | 1/48 | ______ | ______ |
| B1-E4-F | 1 | Flat | 1/48 | ______ | ______ |
| B2-E1-D | 2 | Dark | 1/384 | ______ | ______ |
| B2-E1-F | 2 | Flat | 1/384 | ______ | ______ |
| B2-E2-D | 2 | Dark | 1/192 | ______ | ______ |
| B2-E2-F | 2 | Flat | 1/192 | ______ | ______ |
| B2-E3-D | 2 | Dark | 1/96 | ______ | ______ |
| B2-E3-F | 2 | Flat | 1/96 | ______ | ______ |
| B2-E4-D | 2 | Dark | 1/48 | ______ | ______ |
| B2-E4-F | 2 | Flat | 1/48 | ______ | ______ |

Planned retained total: **2 blocks ×4 exposures ×2 conditions ×16 frames =256**.
Actual unique retained frames: ______. Missing/extra/retaken cells, original
identities and amendment references: ______. Keep failed attempts separately.
For each cell, log UTC start/end, frame timestamps, actual settings, settling and
discard intervals/reasons, temperature observations, source-monitor trace, dark
method, rail fractions and any setup change. For each block, retain the complete
monitoring trace and observed temperature-change/irradiance-drift assessment.

## 5. Required output tables and evidence

| Deliverable | Minimum contents / completed location |
| --- | --- |
| Original/derived asset manifest | Asset ID, private path, bytes, SHA-256, parent asset/frame IDs, transformation and rights/backup references. Location: ______ |
| Acquisition log | One row per cell plus frame IDs/timestamps, actual exposure, settings, ROI and monitoring/settling/exclusion references. Location: ______ |
| Frame-level output table | Cell/frame/channel identity, declared units, means, usable/rail counts and explicit missing values; preserve original samples. Location: ______ |
| Cell/channel statistics | Means, temporal variances with estimator/sample counts, dark histograms/rails, row/column structure, lag correlations and drift. Separate CFA populations where the domain permits. Location: ______ |
| Block-repeat comparison | Matched exposure/condition/channel identities, predeclared metrics, differences, uncertainty and unexplained changes. Location: ______ |
| Extraction replay record | Original/output hashes, counts, coordinates, commands, tool/settings/runtime and comparison result. Location: ______ |
| Plots and go/no-go report | Labeled domains/units, monitoring traces, observed statistics, limitations, failures and next protocol decision. Location: ______ |

## 6. Complete the decision without expanding the claim

For each frozen criterion, enter **pass / fail / unresolved** and the evidence:
provenance/hashes/counts ______; unique frames/full originals/coordinates ______;
settings and extraction repeatability ______; temperature limit/resolution ______;
irradiance limit/resolution ______; usable unclipped samples ______; established
output domain and relevant processing limits ______. Quantitative go requires all
applicable pilot conditions established; otherwise retain a failed/incomplete or
inconclusive pilot, specify the missing observation and freeze a revised protocol.

Before applying EMVA General, establish successive-image temporal noise
independence and stationary, spatially invariant noise parameters as required by
the plan's Unit 6A/S6-02. Applicability evidence and outcome: ______. Persistent
correlation or history-dependent processing requires a separately declared
empirical, correlation-aware output protocol; do not label its estimates as
EMVA-derived physical parameters. Proposed analysis route and limits: ______.

Decision, reviewer, UTC, evidence links and next action: ______. Four exposure
levels do not establish a full response curve or exposure latitude. Two pilot
blocks are a repeat check, not established independent-session replication.
Later training, model-selection and held-out roles need predeclared independent
replication within each role, with budgets and dependence-aware uncertainty from
pilot results. Existing QE, noise, electron reference and color mapping remain
assumed. This worksheet supplies no fit, calibration, sensor identity or stop-count result.

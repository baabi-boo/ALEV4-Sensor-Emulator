# Phase 6 plan: controlled camera characterization

**Status: PLANNED, NOT IMPLEMENTED. No camera measurements have been obtained.**
Prepared 2026-12-01 UTC. This is the next-phase protocol, not calibration evidence
or a replacement for [Phase 5 acceptance](PHASE5_PLAN.md). Begin implementation
only from an identified accepted Phase 5 revision, preserving every earlier gate.

The first objective is a reproducible comparison with one identified ALEXA 35
body, recording mode and processing path. Expand claims only when new conditions
are measured. The existing QE, noise maps, electron reference, white balance and
camera-to-AWG4 matrix remain **assumed**. Published AWG4/LogC4 definitions remain
separate from fitted camera response. No 17-stop result, proprietary readout,
REVEAL reproduction, ARRIRAW decoder or encoder is promised by this plan.

## Primary sources and reviewed boundaries

The following official sources were read on 2026-12-01; sections use printed
numbering. These are methodological references, not measurements of our camera.

| ID | Exact source/version | Use and limit |
| --- | --- | --- |
| S6-01 | [EMVA 1288 Release 4.0 Linear][emva-linear], **16 June 2021**, §§1.2, 2, 6–9 | Linear-model assumptions; temporal/spatial statistics and calibrated spectral response. |
| S6-02 | [EMVA 1288 Release 4.0 General][emva-general], **16 June 2021**, §§1–2, 6–10 | Characterize observable response when preprocessing or nonlinearity prevents physical-parameter identification, subject to temporal independence and stationary, spatially invariant noise parameters. |
| S6-03 | [ALEXA 35 User Manual][arri-manual], **SUP 6.2.0, version 6.2, October 2026, K11816**, §§6.6, 8.5, 10, 16.2 | Temperature/settings records; ES temporal reduction, textures and pixel correction affect the observation. Recheck against the actual installed SUP. |
| S6-04 | [ARRIRAW FAQ][arri-raw], undated mutable page, “What is ARRIRAW?”, development options and verified copies | ARRIRAW is a logarithmic Bayer representation; external processing has selectable behavior. It is not this project's synthetic RAW format. |
| S6-05 | [REVEAL Color Science][arri-reveal], undated mutable page, “Building blocks” | Camera-native RGB, ACE4 mapping, AWG4 and LogC4 are distinct stages. No numerical native-camera calibration is supplied here. |
| S6-06 | [CIE 1931 2-degree observer dataset][cie-observer], **CIE 2019**, DOI `10.25039/CIE.DS.xvudnb9b`, CIE 018:2019 Table 6 | Official 1 nm color-matching-function reference; dataset metadata reviewed, values not imported. |
| S6-07 | [ISO/CIE 11664-6:2022][cie-delta], **edition 2, August 2022** | Defines CIEDE2000 for appropriately normalized CIELAB object-color comparisons; public abstract reviewed, full standard not obtained. |

[emva-linear]: https://www.emva.org/wp-content/uploads/EMVA1288Linear_4.0Release.pdf
[emva-general]: https://www.emva.org/wp-content/uploads/EMVA1288General_4.0Release.pdf
[arri-manual]: https://www.arri.com/resource/blob/410964/8c471b4b4f621ff613980da56873e859/alexa-35-sup-6-2-0-user-manual-en-data.pdf
[arri-raw]: https://www.arri.com/en/learn/camera-systems/pre-postproduction/file-formats-data-handling/arriraw-faq
[arri-reveal]: https://www.arri.com/en/learn/camera-systems/image-science/reveal-color-science
[cie-observer]: https://cie.co.at/datatable/cie-1931-colour-matching-functions-2-degree-observer
[cie-delta]: https://www.iso.org/standard/82662.html

This review used official webpage/PDF text, not camera footage or software.
No local source-byte hashes or execution of vendor tools are claimed. Before
implementation, freeze any numerical source transcription, version, license and
SHA-256 of lawfully retained bytes. The [Phase 5 source register](PHASE5_SOURCES.md)
already freezes the separate **2025-01-23** ARRI LogC4/AWG4 specification.
The pilot below is a project protocol; it is not EMVA conformity or certification.

## Unit 6A — establish the observable domain and identifiability

First demonstrate the extraction path on a lawful short operator capture.
Record original file identity, vendor-tool/version/settings, output type, scale,
black handling, channel order, CFA/crop origin, masks and every applied transform.
Use an existing authorized tool; decoder implementation is outside this phase.
ARRIRAW logarithmic sample codes must not be treated as linear ADC DN or decoded
with the Phase 5 scene-linear LogC4 function merely because both are logarithmic.

Begin with **camera-system output characterization**. Before applying S6-02,
Unit 6A must establish temporal noise independence between successive images
and stationary, spatially invariant noise parameters [S6-02, §1.2, printed
page 6]. General does not remove these applicability requirements. If persistent
temporal correlation or history-dependent processing prevents them from being
established, use a separately declared empirical, correlation-aware output
protocol; do not report its estimates as EMVA-derived physical parameters.
Move to physical fits only after demonstrating their requisite observation and
assumptions. Even ARRIRAW may contain early texture or correction effects
[S6-03]; choosing a default texture or disabling ES does not establish
unprocessed sensor access.

| Candidate quantity | Required evidence and what remains unidentified |
| --- | --- |
| Effective response, temporal noise, clipping | Measured output units and transfer; de-log output is not automatically electrons. |
| Conversion gain and electron noise | Verified linear, sufficiently unprocessed Poisson regime and applicable photon-transfer model; otherwise report effective output statistics only [S6-01/S6-02]. |
| Absolute QE | Calibrated photons at the stated entrance plane plus independently justified gain; otherwise report relative spectral responsivity. |
| QE, fill factor, lens/filter transmission | The measured product cannot separate these factors unaided. EMVA total-area QE includes fill factor/microlenses [S6-01, §2.1]; do not multiply those effects twice in the simulator. |
| Dark current, offsets, PRNU/DSNU | Separate time, temperature, illumination/shading and correction effects. Compensation can hide physical dark current; observed residual maps are not bare-sensor maps. |
| Full well and individual gain paths | Output saturation does not identify physical full well. A single merged output cannot uniquely recover hidden high/low gains, read noises or shared-charge covariance. |
| Native-camera color matrix | Requires a justified native RGB domain. AWG4 exports allow system-output comparisons, not recovery of the native mapping or spectral QE. |

For each proposed fit, list free/fixed parameters, units, bounds, input evidence,
sensitivity-rank/conditioning checks and confounded alternatives. Retain profile
likelihoods or equivalent uncertainty evidence; insufficient information means
“unidentified,” not a best-fit physical claim. Never use simulation truth to
correct measurements or improve an observed-channel merge.

## Unit 6B — freeze acquisition controls and provenance

Create a versioned acquisition manifest before capture. Record these controls:

- Body/model variant, private serial-to-public-ID association, hardware/SUP,
  sensor/recording mode, resolution, native sampling/crop, codec and bit depth.
- Frame IDs/timestamps, actual exposure seconds, shutter/frame rate, EI, ES,
  texture, white balance/tint, look, pixel-mask state and processing settings.
- Lens/serial, focus, aperture, distance, illumination geometry, ND and filters;
  document immutable or unknown processing instead of assuming it is disabled.
- Ambient/housing and reported sensor temperatures with measurement precision;
  warm-up history, fan mode, power, instrument calibration dates and uncertainties.
- Source spectrum, irradiance-monitor traces, source uniformity, optical plane,
  chart ID/condition and measured patch reflectances where available.
- Original/derived file SHA-256, byte counts, frame selection, transformations,
  exclusions with reasons, operator, session/time, analysis revision and runtime.

Use continuous stable illumination and a fixed setup; diagnose flicker, drift,
flare and rolling-readout interaction before collecting fit data. Change one
factor at a time. Record dark conditions at each exposure time; preserve signed
values, rail fractions and all original frames. Do not silently repair defects,
denoise, discard clipped pixels or normalize away frame-to-frame drift.

Keep originals in excluded `data/raw/` and derived private measurements in
`data/calibration/`. Record owner, acquisition permission, usage/redistribution
terms and any publication restrictions per asset. Public manifests need not expose
serials or personal details. Commit only authorized derived summaries or genuinely
redistributable fixtures; a publicly downloadable sample is not a distribution
license. Preserve immutable originals and a separately verified backup.

## First small milestone — 256-frame feasibility pilot

This is the next contributor's bounded acquisition ticket; it does not fit or
release a calibrated profile. Its prerequisites are lawful body access, an
operator, stable flat source, exposure/temperature log and proven extraction.
The [blank pilot worksheet](PHASE6_PILOT_WORKSHEET.md) provides the sixteen
acquisition cells and fields for recording these observations; it contains no
measured data.

1. Fix one normal recording mode, EI, manual white balance, texture, lens/filter
   state and processing path. Disable ES where available; retain all unavoidable
   processing in the domain declaration. Analyze one declared central 256×256
   crop, retaining its full-frame coordinates and the complete original clips.
2. At 24 fps, propose exposures `1/384, 1/192, 1/96, 1/48 s`; confirm actual
   supported settings. If unavailable, freeze four supported doubling times
   before capture. Set the fixed flat source so the longest exposure is about
   half the usable output range, without rail occupancy in the analysis crop.
3. Wait for stable temperature. Project pilot limits: sensor-temperature change
   at most 0.5 °C over five minutes and monitored irradiance drift at most 0.2%
   within each block. If monitoring cannot resolve these limits, report the
   limitation and stop the quantitative route; record any proposed redesign.
4. Retain 16 successive frames per exposure for dark and flat conditions in
   each of two separated acquisition blocks: `2 × 4 × 2 × 16 = 256` frames.
   Log settling/discard intervals; preassign the second block as a repeat check.
5. Verify hashes, counts, unique frame identities, coordinates, settings and
   extraction repeatability. Report per-channel means, temporal variances,
   dark histograms/rails, row/column structure, lag correlations and drift.
6. Deliver manifest, acquisition log, extraction recipe, plots and a go/no-go
   report. Quantitative go requires complete provenance, stable monitored input,
   usable unclipped samples and an explicitly established domain. Otherwise
   retain a failed/incomplete pilot and specify the missing observation.

These frame counts and stability limits are proposed project choices. Increase
the later sample budget from pilot precision/correlation results, before fitting.
Four exposure settings cannot establish a full response curve or exposure latitude.

## Unit 6C — acquire targeted characterization sets after the pilot

| Set | Planned acquisition and analysis |
| --- | --- |
| Dark | Multiple exposure times at each attainable stabilized temperature; repeat sessions. Estimate output bias, temporal noise, residual fixed maps, hot-pixel tails, row/column and temporal correlations. Report temperature limits; do not infer a temperature law from one point. |
| Flat/exposure | Extend to at least 50 measured radiant-exposure levels with repeated frames, matched darks and independent source monitoring. Cover low signal, linear range, transition and clipping; only use photon-transfer fitting when Unit 6A permits it [S6-01, §6]. |
| Spatial nonuniformity | Repeat source positions/geometry and measure illumination independently to separate shading from persistent pixel structure. Retain both uncompensated maps and explicitly corrected residuals with uncertainty. |
| Spectral | Begin with a declared visible range, e.g. 400–700 nm in 5 nm steps and measured bandwidth at most 5 nm, plus darks and reference-detector readings. Verify stray light/order leakage; measure tails before extending any spectral claim. S6-01 §9 supplies the fuller spectral procedure. |
| Color | Capture a measured reflectance chart, neutral scale and a separate validation target under measured daylight-like, tungsten-like and spectrally distinct LED illumination. Include unsaturated exposure brackets and repeat sessions; nominal CCT alone is insufficient. |
| Exposure latitude | Capture a calibrated step/Xyla target with exposure brackets, darks, patch transmittance and flare checks. Freeze input-referred SNR thresholds (1 and 2), saturation rule and ROI before analysis; report endpoint bounds when the bracket is incomplete. |

Analyze CFA populations separately where the observed domain permits, including
the two green positions. A lens-mounted spectral result includes its optics;
label the entrance plane and avoid claiming bare-sensor QE. Retain nm-bin widths,
photon/energy conversions, detector calibration and exposure uncertainty.
Timing/motion and measured optical MTF require separate protocols; they are not
requirements of this first bounded characterization milestone.

## Unit 6D — fit and validate without changing existing assumptions

Create a separately versioned measured-data/fitted-parameter design before code.
Keep `published`, `assumed`, `measured` and `fitted` provenance per parameter;
do not relabel existing Phase 5 assumed-only profiles or overwrite default QE/noise.
A future opt-in adapter must validate units, coordinates, acquisition applicability
and uncertainty, with new regression gates before it can feed the simulator.

Fit dark/response/noise first, spectral response second, color last. For native
RGB, derive target XYZ from measured illumination × patch reflectance using the
frozen CIE observer [S6-06]; declare white/reference normalization and any
adaptation to D65 before the derived XYZ-to-AWG4 transform. Constrain/fix white
balance and normalization before fitting a 3×3 matrix so their scale ambiguity
is explicit. A finite chart fit cannot identify arbitrary spectral response.
For processed AWG4 references, compare the whole declared output pipeline instead.

Freeze training, model-selection and final held-out manifests before fitting.
Reserve complete repeat sessions, unfit exposure levels and distinct patches/
illuminant spectra; adjacent frames from one clip must not straddle these groups.
Predeclare independent session replication within each role and its sample
budget from the pilot precision/correlation results. Three sessions assigned
one each to training, selection and held-out evaluation establish roles, not
between-session replication or precision. Increase replication where needed
before fitting. Do not tune to the held-out residuals.

Report estimates, covariance/confounding, residual plots and 95% intervals.
Use temporal/spatial blocks appropriate to measured correlation, not every pixel
as an independent replicate; include between-session variability and systematic
radiometry, timing, temperature, chart, decoder, quantization and flare uncertainty.
Separate parameter intervals from predictive intervals. Predeclare sample budgets,
exclusions, metrics and uncertainty propagation; insufficient precision is inconclusive.

## Objective gates for a narrowly scoped calibration claim

These are initial **project targets**, not ARRI specifications or EMVA limits.
Freeze them before fit acquisition; changes require a new protocol and held-out
set. Require the 95% upper uncertainty bound on each error to meet its target.
For each median or percentile gate, predeclare the target population, weighting,
aggregation across sessions/patches/conditions, quantile definition and a method
for the upper uncertainty bound that accounts for measured dependence. Frame or
pixel counts cannot substitute for independent session replication. If the
planned data cannot support that bound, retain an inconclusive gate.

| Gate | Required result on held-out data |
| --- | --- |
| Identity/domain | Complete hashes and metadata; independent replay of extraction/metrics; no unknown transform relevant to the claimed parameter. |
| Mean response | RMS prediction error ≤1% of the declared usable signal span; publish per-level errors and exclude no failure by post-hoc cropping. |
| Noise/structure | Temporal standard-deviation error ≤10%; declared row/column, DSNU and PRNU summary errors ≤20% where resolved. Near-zero quantities need preregistered absolute tolerances. |
| Spectral | Normalized response RMS error ≤5% over the measured band; report normalization and all unmeasured wavelengths. Absolute QE additionally requires a defensible absolute uncertainty budget. |
| Color | Held-out diffuse-chart median ΔE00 ≤3 and 95th percentile ≤6 under each claimed illuminant; freeze CIELAB white, normalization and metric implementation from S6-07 before use. Also publish XYZ residuals and worst patches. |
| Exposure latitude | Predicted/measured endpoints agree within 0.5 stop under the same declared SNR/flare/clip protocol; incomplete endpoints remain bounds, with no required stop-count target. |
| Reproducibility | Independent metric implementation, separate-process analysis replay, exact dataset/fit/source/runtime identity, all preserved Phase 1–5 acceptance and clean pinned dependencies. |

Passing one gate permits only that limited result; the full claim needs all
applicable gates and explicit unavailable dimensions. Retain failures and compare
against the frozen assumed baseline. Publish body/mode/temperature/illumination/
exposure/processing validity ranges; one body does not establish population
equivalence. Calibration completion remains open until the measurements, fits,
held-out results and independent review actually exist.

# ALEV4 Sensor Emulator

A research-oriented, **independent and unaffiliated** project working toward an ALEV4-inspired camera sensor model.

> **Phase 5 passed complete local acceptance in GNU Octave 9.4.0; release acceptance remains OPEN pending hosted CI.** Published candidate [`f58da76`](https://github.com/baabi-boo/ALEV4-Sensor-Emulator/commit/f58da7608961410763f1d3dcc2f1302aba7a4968) is on `main`. Its clean execution passed **24 command gates, 527 Python tests and 549 numerical groups**, with all five fresh-process demo/repeat pairs verified. The [complete retained archive and independent rechecks](docs/evidence/phase5/README.md) preserve the original source identity. All six candidate CI workflows remain **QUEUED** at the latest recorded observation. The [acceptance record](docs/PHASE5_COMPLETION.md) and [requirements matrix](docs/development/phase5/ACCEPTANCE_MATRIX.md) distinguish this local pass from the remaining release evidence. There is **no calibrated ALEV4 model, demonstrated 17-stop performance, or genuine ARRIRAW encoder**. Native MATLAB execution remains unverified.

Phase 5 adds observed-RAW normalization, bilinear Bayer demosaic, an explicit assumed camera-to-AWG4 mapping, published AWG4/LogC4 transforms, typed source-bound color bundles, and separate display previews. Start with the [usage guide](docs/PHASE5_USAGE.md), [numerical design](docs/PHASE5_DESIGN.md), [sources](docs/PHASE5_SOURCES.md), and [artifact contract](docs/PHASE5_ARTIFACTS.md). The [development record](docs/development/phase5/README.md) separates focused execution from release acceptance.

Candidate [`ad036efe6bb6d298545055df37cc4b4681c3e8da`](https://github.com/baabi-boo/ALEV4-Sensor-Emulator/commit/ad036efe6bb6d298545055df37cc4b4681c3e8da) passed **all 20 acceptance commands, 400 numerical groups, and 316 Python tests** in GNU Octave **9.4.0 locally** and **8.4.0 in CI**, including all four phases' independently verified fresh-process demo/repeat pairs. All five candidate workflows passed; the downloaded CI archive was independently verified and is [retained with its receipts](docs/evidence/phase4/README.md). The [completion report](docs/PHASE4_COMPLETION.md) and [development record](docs/development/phase4/README.md) identify the exact tested source. A later test-only decimal-diagnostic correction has focused 14-group Octave 9.4.0 evidence; those candidate receipts do not claim full acceptance of subsequent edits. The accepted Phase 1–3 releases below remain historical evidence, and every earlier gate remains required by Phase 4.

## Accepted earlier phases

Phase 3 source [`beedd8bfd1cea3c722409ef0f959fcec5420c5f2`](https://github.com/baabi-boo/ALEV4-Sensor-Emulator/commit/beedd8bfd1cea3c722409ef0f959fcec5420c5f2) passed all 16 acceptance commands in GNU Octave **9.4.0 locally** and **8.4.0 in GitHub CI**: **135 Phase 3 numerical groups across all nine required suites, 62 Phase 2 groups, 92 Phase 1 regression groups, and 145 Python tests** in each execution. Separate runner failure/control checks and independently verified fresh-process repeats passed for all three phases. All four candidate workflows passed, and the downloaded CI archive and its artifacts were independently verified. These results identify that implementation commit; later documentation and evidence commits do not change the recorded tested source.

Phase 2 remains complete and acceptance-tested at source [`ab1c0bad7cbcf993d0b95980214d45f45f59028c`](https://github.com/baabi-boo/ALEV4-Sensor-Emulator/commit/ab1c0bad7cbcf993d0b95980214d45f45f59028c), in GNU Octave 8.4.0 in GitHub CI and 9.4.0 locally. That source passed **62 Phase 2 numerical groups, all 92 Phase 1 regression groups, and 47 Python tests**, plus failure checks and independently verified fresh-process demos. The [Phase 2 completion report](docs/PHASE2_COMPLETION.md) retains its historical evidence; all of those gates remain required by Phase 4.

Phase 1 remains complete and acceptance-tested in GNU Octave 8.4.0. Its historical acceptance covered 91 numerical test groups, 29 Python tests, failure reporting, genuine ISETCam integration, and repeated-process artifacts. Those results and their exact revision remain recorded in the [Phase 1 completion report](docs/PHASE1_COMPLETION.md); they do not establish acceptance of later source revisions.

## What Phase 5 adds

- Signed electron reconstruction from observed single/dual RAW and complete configuration, divided by an explicit electron reference. Structured spatial development selects the recorded structured readout and retains crop/CFA geometry.
- Deterministic bilinear demosaic for all four Bayer patterns, preserving own-channel samples and fixed contributor support. Rail usability, physical-state knownness, and reconstruction validity remain separate.
- An explicit assumed white balance and camera-to-AWG4 matrix. Without a mapping, development ends at camera RGB. Published AWG4-to-XYZ D65, AWG4-to-ACES AP0, and signed LogC4 encode/decode helpers have independent scalar references.
- A distinct typed color format retaining observed inputs and all developed stages. Optional source binding copies original synthetic bundles unchanged and verifies their bytes and mathematical association independently.
- Fourteen small demonstration fixtures with separate declared sRGB previews, plus a 24-command acceptance runner preserving every Phase 1–4 gate. Integration evidence is recorded separately from clean-source release acceptance.

These operations are post-capture mathematics. They do not fit the assumed sensor response to a real camera, infer a camera color matrix, or reproduce a proprietary ARRI rendering pipeline.

## The preserved Phase 4 structured-noise layer

- A separate structured-noise model with supplied full-grid maps. Achromatic PRNU, dark-current rates in electrons per photosite per second, and signed fixed electronic offsets retain their photosite identity through one-based crops. A scalar map denotes a uniform full grid; labels and seeds do not generate fixed maps.
- PRNU applied to photoelectron expectation, plus exposure-dependent dark charge. Photo and dark shot noise have separate switches and named streams; their sampled charge enters one physical well shared by simultaneous gain paths.
- Shared and path-specific fixed offsets and Gaussian row, column, and frame components after the well, alongside the existing per-pixel read noise. Signed readouts, ADC clipping, physical saturation and reconstruction validity remain distinct. Dual-gain merging still uses recorded RAW channels and configuration only.
- Independent frame sequences with explicit absolute indices, deterministic reset/continuation in the recorded runtime, persistent fixed maps, and caller RNG restoration. **EI labels change metadata only**; exposure and electronic-gain sweeps use their explicit settings.
- Direct single/dual and spatial wrappers. A valid disabled model directly returns the corresponding legacy exposure result; disabled sequences retain legacy frames inside a new sequence envelope. Existing APIs and artifact identities remain available.
- Typed, hashed structured bundles retaining full maps, component draws, readouts and spatial history, with native round trips and independent Python semantic verification. Twenty-four small assumed demo fixtures and the complete acceptance runner passed on the recorded candidate while preserving every earlier gate.

The [source register](docs/PHASE4_SOURCES.md) distinguishes generic published noise theory from the project's assumed parameters. The temporal model uses independent frames; no temperature law, correlated flicker/1/f model, rolling shutter, camera EI policy or measured ALEV4 noise is implemented. Reproducibility is limited to the recorded runtime/version.

## The preserved Phase 3 spatial layer

- Explicit full-grid coordinates, one-based active crops, physical pixel centres and edges, and crop-adjusted Bayer phase. Geometry binds to either existing readout without changing its electronics.
- An opt-in ALEXA 35 Open Gate geometry profile using published 4608-by-3164 photosites and 6.075 micrometre pitch. The caller supplies the assumed Bayer origin; the profile does not establish total die size, measured QE or optical response.
- Conservative rectangle-overlap averaging of cell-average spectral photon irradiance, with complete footprint coverage and exact aligned-copy paths. Pixel area, fill factor, exposure, QE and bin width are applied once by the existing integration stage.
- Shared or per-bin finite optical PSFs with explicit sampling, origin and valid-support crop. Physical-frequency complex OTF/MTF is separate from an optional continuous pixel-aperture reference.
- A restricted real ISETCam uniform/ramp/checker/edge comparison. Native point samples receive a declared bilinear reconstruction, independent footprint integration and refinement checks; already computed optics receive no implicit second PSF.
- Eight spatial demo fixtures, versioned hashed input/optical/sample/readout bundles, strict native decoding, independent Python scalar verification, and a complete acceptance command preserving every earlier phase gate.

The [source register](docs/PHASE3_SOURCES.md) distinguishes published geometry from derived dimensions and assumed spectral/optical parameters. These results validate the declared mathematical model; real-camera characterization remains later work.

## The preserved Phase 2 readout

- **One exposure and one sampled photocharge array**, shared by two electronic paths after physical full-well clipping.
- Independent high/low read noises, gains in DN/electron, black offsets, and 2–16-bit ADCs, with retained signed readouts and separate clipping diagnostics.
- Electron-domain reconstruction from the observed RAW channels. A smoothstep transition uses low-gain observations, with a quantization margin that finishes the handoff before high gain reaches its upper rail.
- Separate masks for usable recorded channels, physical well saturation, and recoverable signal. Low gain can recover a high-ADC-clipped highlight; it cannot recover charge lost at physical full well.
- A versioned synthetic bundle containing both ADC planes, merged float64 electrons, flags, and complete configuration/provenance metadata.
- Six deterministic/noisy demonstration fixtures, statistical covariance and noise-order tests, independent Python decoding, failure checks, and fresh-process repeat verification.

The merge is a documented reconstruction policy, not a claim of optimal or unbiased fusion near its noisy transition. Default electronic and spectral parameters are illustrative, not measurements of an ARRI sensor.

## The preserved Phase 1 foundation

The single-gain API continues to provide explicit spectral-bin integration, effective RGB QE, pixel area and fill factor, four Bayer patterns, Poisson shot noise, signed Gaussian read noise, physical clipping, and 1–16-bit ADC quantization. It retains seeded same-runtime reproducibility with caller RNG restoration, labelled synthetic RAW I/O, controlled fixtures, and a headless ISETCam uniform-scene comparison.

Both readout paths use the same spectral integration helper, also used by the structured model. This is a sensor-physics foundation; camera rendering, calibrated optics, and hardware/firmware emulation remain separate work.

## Components

| Component | Location | Role |
| --- | --- | --- |
| Standalone numerical core | `matlab/+alev4/` | Geometry, optics, spatial/spectral integration, single/dual and structured readout, independent sequences, observable merge, post-capture color development, and synthetic I/O |
| ISETCam | `third_party/isetcam` | Pinned scene/optics/Bayer reference for the retained uniform baseline and restricted nonuniform fixtures |
| ISETHdrsensor | `third_party/isethdrsensor` | Pinned HDR research dependency; not executed by the current single/dual core |
| Numerical and file tests | `matlab/tests/`, `scripts/tests/` | Analytical physics, statistical noise, error handling, provenance, and corruption checks |
| Acceptance workflows | `.github/workflows/` | Phase 5 with preserved Phase 1–4 gates, separate earlier-phase workflows, and repository integrity; execution records identify each tested source |

The upstream projects remain separately maintained Git submodules. The simultaneous dual-gain model is implemented in this repository; linking ISETHdrsensor's RGBW/multi-capture research does not supply ARRI's proprietary readout architecture.

## Quick start

Use Git, Python 3.10 or newer, and GNU Octave with the `image` package for the complete ISETCam prerequisite. The standalone core does not require the ISET toolboxes or a statistics package. CI currently installs Octave, `octave-image`, and `octave-statistics`; the custom Poisson sampler does not call `poissrnd`.

`main` is the canonical development branch and contains the accepted Phase 1–4
implementation and evidence, plus Phase 5 development. Select it explicitly:

```bash
git clone --branch main https://github.com/baabi-boo/ALEV4-Sensor-Emulator.git
cd ALEV4-Sensor-Emulator
git submodule update --init --recursive --depth 1
python3 scripts/verify_submodules.py --require-checkout
python3 scripts/run_phase5_acceptance.py --output-root outputs/phase5-acceptance
```

The acceptance command requires a clean checkout and a new output directory. Its 24 command gates execute all ten Phase 5 numerical suites and the complete Phase 1–4 numerical/ISET prerequisites, Python and runner-failure tests, all five phases' demos and fresh-process repeats, independent artifact verification, and dependency checks before and after execution. It records the exact source revision, commands, exit statuses and file hashes. For an edited working tree, `--development` runs the same gates but deliberately leaves `release_accepted=false`.

The [Phase 5 usage guide](docs/PHASE5_USAGE.md) covers observed-input selection, profiles, color domains and masks, source-bound bundles, previews and complete acceptance. Core-only Phase 5 execution leaves `phase5_passed=false`. The [Phase 4 usage guide](docs/PHASE4_USAGE.md) remains the guide for small direct/spatial examples, fixed-map crops, dual electronics, sequences, disabled compatibility, bundles, and individual numerical/demo/verifier commands. Use fresh demo directories on subsequent runs. Core-only Phase 4 execution deliberately leaves `phase4_passed=false`; a numerical pass alone is not complete release acceptance. All earlier entrypoints and their [Phase 1](docs/PHASE1_USAGE.md), [Phase 2](docs/PHASE2_USAGE.md), and [Phase 3](docs/PHASE3_USAGE.md) guides remain available, including the preserved PSF and ISET interfaces.

For MATLAB, use the same `.m` entrypoints after `addpath('matlab')`. The ISETCam integration path requires the Image Processing Toolbox. These interfaces are documented for verification; native MATLAB has not been executed as part of the retained acceptance evidence.

## Synthetic artifact contracts

| Output | Files and units | Contract |
| --- | --- | --- |
| Phase 1 single gain | Row-major, little-endian uint16 DN plus JSON; optional grayscale Bayer preview | `ALEV4-SYNTHETIC-RAW`; [Phase 1 usage](docs/PHASE1_USAGE.md) |
| Phase 2 simultaneous dual gain | Two uint16 DN planes, signed float64 electrons, diagnostic/validity flags, and JSON | `ALEV4-SYNTHETIC-DUAL-GAIN`; [bundle specification](docs/PHASE2_ARTIFACTS.md) |
| Phase 3 spatial exposure | Float64 input, optical, sampled and expected-charge planes; optional PSF; preserved single/dual payloads; hashed manifest | `ALEV4-SYNTHETIC-SPATIAL`; [spatial specification](docs/PHASE3_ARTIFACTS.md) |
| Phase 4 structured exposure | `structured.json` typed manifest and little-endian `data.bin`; retained double/uint16/logical values, exact shapes/units, fixed maps, components, and complete spatial history | `ALEV4-SYNTHETIC-STRUCTURED-NOISE`; [structured specification](docs/PHASE4_ARTIFACTS.md) |
| Phase 5 color development | `color.json` and typed little-endian `data.bin`, optionally unchanged originals under `source/`; scientific stages and masks are separate from display previews | `ALEV4-SYNTHETIC-COLOR`; [color specification](docs/PHASE5_ARTIFACTS.md) |

The export manifests identify configuration, units, runtime, and observed Git revisions. An in-memory Phase 5 result retains observed codes, complete configuration, diagnostic masks, geometry and its explicit color profile; its schema does not retain capture exposure or simulation seed. A source-backed color bundle preserves such history, where present, in unchanged original files under `source/`. Neither color binding claims to authenticate a camera capture or random draw. None of these formats is ARRIRAW or DNG.

Earlier readout limits are 100 million pixels and 2,000,000 UTF-8 metadata bytes; spatial cubes are limited to 100 million numeric samples. Phase 4 bounds total retained numeric/logical values and makes conservative allocation checks; see its [usage limits](docs/PHASE4_USAGE.md#supported-sizes-and-allocation-checks). Phase 5 separately counts represented input/profile/configuration values and reserves 128 values per active photosite within a 100-million-value budget, then checks the retained result against the same replay reservation. This excludes full 4608-by-3164 Open Gate color development; use [small crops within the Phase 5 limits](docs/PHASE5_USAGE.md#supported-sizes-and-numerical-limits). These bounds are not full-frame memory or throughput guarantees.

The Phase 4 payload uses true C row-major order, distinct from Phase 3's plane-major cube order. Readers verify actual bytes and reconstruct deterministic map, charge, electronics, ADC and observed-channel merge semantics; hashes alone cannot validate changed physics. Source labels and seeds associate provenance but do not authenticate stochastic draws or prove execution.

## Current development and later phases

The [Phase 4 completion report](docs/PHASE4_COMPLETION.md) records the accepted candidate and the scope of the later reporting correction. Its [retained local and CI evidence](docs/evidence/phase4/README.md) preserves original source identities and checksums; a later revision must be assessed from its own execution evidence.

Phase 5 now implements the post-capture color layer described in its [plan](docs/PHASE5_PLAN.md), [design](docs/PHASE5_DESIGN.md), and [usage guide](docs/PHASE5_USAGE.md). Its [acceptance record](docs/PHASE5_COMPLETION.md) now includes complete clean-source local execution and retained, independently replayed artifacts; overall release acceptance remains open pending hosted candidate CI. A [figure from the accepted synthetic demo](docs/assets/phase5-color-demo.png) illustrates the scientific/display separation without establishing calibration. The planned, unimplemented [Phase 6 characterization pilot](docs/PHASE6_PLAN.md#first-small-milestone--256-frame-feasibility-pilot) starts with 256 controlled dark/flat frames and verified extraction; it does not fit or release a calibrated profile. Performance/reporting remains Phase 7. Published geometry and transforms are sourced; actual ALEV4 spectral, optical, noise and camera-color behaviour remains uncalibrated. LogC4 is a post-capture encoding; a plausible preview or a matching dynamic-range number does not establish sensor equivalence.

## Documentation

- [Phase 5 implementation and acceptance record](docs/PHASE5_COMPLETION.md) and [requirements-to-evidence matrix](docs/development/phase5/ACCEPTANCE_MATRIX.md)
- [Phase 5 usage](docs/PHASE5_USAGE.md), [design](docs/PHASE5_DESIGN.md), [sources](docs/PHASE5_SOURCES.md), and [color artifacts](docs/PHASE5_ARTIFACTS.md)
- [Phase 5 retained acceptance evidence and replay instructions](docs/evidence/phase5/README.md)
- [Phase 5 development evidence and agent reports](docs/development/phase5/README.md)
- [Phase 6 controlled-characterization plan](docs/PHASE6_PLAN.md) and [blank pilot worksheet](docs/PHASE6_PILOT_WORKSHEET.md); acquisition and calibration remain unimplemented
- [Phase 4 completion report](docs/PHASE4_COMPLETION.md) and [retained acceptance evidence](docs/evidence/phase4/README.md)
- [Phase 4 usage and acceptance commands](docs/PHASE4_USAGE.md)
- [Phase 4 numerical contract](docs/PHASE4_DESIGN.md), [source register](docs/PHASE4_SOURCES.md), and [typed bundle format](docs/PHASE4_ARTIFACTS.md)
- [Phase 4 development evidence and agent reports](docs/development/phase4/README.md)
- [Phase 4 implementation and release plan](docs/PHASE4_PLAN.md)
- [Phase 5 post-capture implementation and acceptance plan](docs/PHASE5_PLAN.md)
- [Phase 3 completion record and retained evidence](docs/PHASE3_COMPLETION.md)
- [Phase 3 implementation and review ledger](docs/PHASE3_REVIEW_LOG.md)
- [Phase 3 usage and acceptance commands](docs/PHASE3_USAGE.md)
- [Phase 3 numerical contract](docs/PHASE3_DESIGN.md), [source register](docs/PHASE3_SOURCES.md), and [spatial bundle format](docs/PHASE3_ARTIFACTS.md)
- [Phase 2 completion report and evidence](docs/PHASE2_COMPLETION.md)
- [Phase 2 usage and acceptance commands](docs/PHASE2_USAGE.md)
- [Phase 2 numerical contract](docs/PHASE2_DESIGN.md) and [bundle format](docs/PHASE2_ARTIFACTS.md)
- [Phase 2 implementation and review ledger](docs/PHASE2_REVIEW_LOG.md)
- [Phase 1 completion report](docs/PHASE1_COMPLETION.md), [review ledger](docs/PHASE1_REVIEW_LOG.md), [usage](docs/PHASE1_USAGE.md), and [numerical contract](docs/PHASE1_DESIGN.md)
- [Architecture and scope](docs/ARCHITECTURE.md)
- [Development roadmap](docs/ROADMAP.md)
- [Phase 3 implementation plan](docs/PHASE3_PLAN.md) and [validation plan](docs/VALIDATION.md)
- [Future-agent working rules](AGENTS.md)

## Source material and attribution

- [ISETCam](https://github.com/ISET/isetcam) and [ISETHdrsensor](https://github.com/ISET/isethdrsensor)
- [ARRI ALEV sensors](https://www.arri.com/en/learn/arri-camera-technology/alev-sensors)
- [ARRI ALEXA 35 specifications](https://www.arri.com/en/camera-systems/cameras/alexa-35)
- [ARRI reference images and footage](https://www.arri.com/en/learn/camera-systems/camera-sample-footage-reference-image)
- [ARRI Log C documentation](https://www.arri.com/en/learn/camera-systems/image-science/log-c)

This project is **not affiliated with, endorsed by, or sponsored by ARRI**. ARRI and ALEXA are trademarks of their respective owner. Third-party submodule code remains subject to its own licenses. No ARRI firmware, proprietary calibration tables, or copyrighted footage is distributed here.

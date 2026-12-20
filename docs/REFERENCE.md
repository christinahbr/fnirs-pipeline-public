# Reference

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

This part is for experts and for anyone maintaining the code.

## Requirements in detail

The pipeline needs the Signal Processing, Statistics and Machine Learning, and Wavelet toolboxes for MATLAB. `tests/check_dependencies.m`
lists what each function uses.

**Homer2 and Homer3 are not required.** The Homer2 functions the pipeline uses are included in `toolbox/` (conversion to optical
density and to concentration, bandpass, motion detection, wavelet / PCA / CBSI motion correction, short-separation regression, the
extinction-coefficient table), together with `inpaint_nans` (John D'Errico) and the wavelet file `db2.mat`. A script that lists every
function the toolbox calls found none that is missing, so no separate Homer2 installation is needed. Homer3 used to be required
for `.snirf` files. Since 2026-10-29, `.snirf` files are read directly with MATLAB's own HDF5 functions, so Homer3 is not needed
either.

> [!WARNING]
> If you do have Homer2 or Homer3 on your MATLAB path, put this toolbox **after** them or leave them off. Homer3 has files with
> the same names (for example `GetExtinctions.m`), and whichever copy comes first on the path is the one MATLAB runs.

**Results will not exactly match Homer3.** One difference matters. This toolbox converts to HbO/HbR with a different default
extinction-coefficient table than Homer3 (Gratzer / Kollias, from Prahl's compilation, rather than Wray et al., 1988). At 760/850 nm the
conversion weights differ by 2-5%, so results won't exactly match Homer3's. I kept this table because fNIRSpreProcessing has always
used this table. The other differences, step by step, are in [Comparison with Homer3](HOMER_COMPARISON.md).

### Recordings the pipeline was tested on

| System | Software | Recordings | What was checked |
|---|---|---|---|
| NIRx NIRSport2 | Aurora 2023.9.3, 2023.9.6, 2025.2.3, 2025.2.4 | One and two sensor sets, accelerometer on and off | The checks compared the `.snirf` reader with the `.nirs` file Aurora wrote beside each `.snirf` file (data, time, channel order, triggers), and covered short channels, accelerometers, triggers (`.snirf`, `_lsl.tri`) and the BIDS layout. |
| NIRx NIRScoutX 64x32 | NIRStar 15.3 | With and without short channels | The checks compared short detectors from the `.hdr` with the probe geometry and triggers from `.evt` digital-input bits with `.hdr` Events, and covered segments from marker order and a full run from raw files to outputs. |

These checks used recordings from my own studies, which are not part of this repo. The tests included here run on synthetic data.


## Trigger encodings on the two NIRx systems

| System | Where the triggers are | Encoding |
|---|---|---|
| NIRScout / NIRSport1 (NIRStar) | `.evt` (sample + digital-input lines DI1-DI8) and `.hdr` `[Markers] Events` (time, code, sample) | The code is the binary number on the input lines (DI1 = 1, DI2 = 2, DI3 = 4, DI4 = 8), so NIRScout codes are 1-15. Larger or combined meanings are sent as several pulses or by marker order, so use `occurrence` in the spec. Both files are read and compared. |
| NIRSport2 (Aurora) | `.snirf` (one stim group per value), `_lsl.tri` (clock time; sample; value), `.nirs` (one column per value) | Values are integers from LSL or the trigger port. The `.snirf` is used and compared with the `.tri`. A `.nirs` file alone does not store the values, so codes are then the column numbers. |

## Aurora versions

Aurora 2025.2 `.snirf` files store intensities 1000 times larger than the `.nirs` file
from the same recording (in 2023.9 they are equal). This does not change any result, because optical density divides each channel by its
mean and no step uses absolute intensity. Only the mean intensity in the quality report reflects the scale difference.

## Removed scripts

These fNIRSpreProcessing scripts were removed on 2026-10-30:

| Removed script | Replaced by |
|---|---|
| `prePREprocessing.m` | `checkStudy.m` |
| `triggerCheck.m`, `triggerChangeManual.m`, `triggerDuplicate.m` | `triggerReport`, which reports the triggers of every scan. Corrections, including copying a trigger that a partner's file has, now go in the manual-corrections file instead of being written into the raw files. |
| `reOrganizeFolders.m` | A scan list (layout 3 in [Data organization](DATA_ORGANIZATION.md)), which handles any folder organization without moving data |
| `reduceMagChans.m` (divided unusually large channels by a fixed factor) and `postReduction.m` (its comparison script) | Nothing |

## Parameters and their sources

Every setting and option is listed in **[Parameters, options and sources](PARAMETERS.md)** with its value, what the setting does, the papers that describe the method or use a
comparable value, and where the value in this toolbox comes from. The 41 references were checked against Crossref, PubMed or the
publisher. In short, the values come from four kinds of sources:

- **Published methods** are the source for wavelet motion correction (Molavi & Dumont, 2012), CBSI (Cui, Bray & Reiss, 2010), targeted
  PCA (Yücel et al., 2014), spatial PC filter (Zhang, Noah & Hirsch, 2016), short-separation regression (Saager & Berger, 2005; Gagnon
  et al., 2012), the modified Beer-Lambert law (Delpy et al., 1988), the scalp coupling index and its 0.8 threshold (Pollonini et al.,
  2014; Hernandez & Pollonini, 2020), and the ISC statistic with a circular-shift null (Nastase et al., 2019).
- **Homer defaults** are the source for wavelet IQR 1.5 and the 15 mm short-channel cutoff (for comparison, Brigadoi & Cooper, 2015,
  give 8.4 mm as the optimal short-channel distance).
- These values are **inherited from the earlier pipelines** (Burns's preprocessingfNIRS and fNIRSpreProcessing): the QCoD bad-channel screen and its
  threshold, the 2 s saturation rule, the motion thresholds 5 / 2 / 1 s / 1 s (standard deviations / optical-density units / time window / mask; for comparison, Cooper et al., 2012, used 20 / 0.5 / 0.5 / 2 and
  Brigadoi et al., 2014, used 50 / 0.4 / 1 / 1), the 0.008-0.2 Hz band and filter orders, the partial pathlength factor [6 6] (consistent
  with adult values of about 6; Duncan et al., 1996), z-scoring, and baseline-volatility motion correction. The "uncertain channel" check was also inherited and was removed on 2026-12-02.
- **This toolbox's own choices** (reasons in [Method notes](METHOD_NOTES.md)) are the accelerometer regression design, the edge-handling
  protocol, and the ISC permutation count.

Report the values you used. `pipelineParamsUsed` in each output file has all of them.

## Bug fixes and changes

The settings kept from fNIRSpreProcessing, the bugs fixed, the features added and the methods tested but not adopted are on their own page, [Bug fixes and changes](CHANGES.md).

## Folder structure

The stage folders are the same as in fNIRSpreProcessing, now inside `toolbox/`. Two folders are new. `config/` holds the code that
reads the settings (unnumbered, like `helperScripts/`, because `config/` is not a pipeline stage), and `datasets/` holds the settings themselves.

```
toolbox/
  0_checkData/           check folders and triggers before preprocessing: checkStudy, triggerReport, folderRename (was 0_prePreProcessing)
  1_design_extract/      reading raw NIRx / .nirs / .snirf files and accelerometer data
  2_trimming/            optional trimming before preprocessing
  3_removeNoisy/         saturation and QCoD bad-channel screen
  4_filtering/           motion correction, bandpass, short-channel regression, Hb conversion
  5_qualityControl/      channel QA masks, motion flags, quality report, ISC band and edge diagnostics
  6_compileData/         compiling scans into one .mat
  7_postPreProcessing/   plots and checks after preprocessing
  config/                pipelineParams.m: loads the settings below (new)
  helperScripts/         manual / function versions of the run script, compileOnly, mniTableMaker, practiceProcess (one-scan walk-through)
datasets/
  defaults.json          every threshold and setting the pipeline uses
  example_study/         a template overrides file; keep your study's own file with your study's code
docs/                    where each setting comes from, and method notes (see the list at the end)
tests/                   checks that run on synthetic data; run them after changing anything in toolbox/
```

## Tests

Run these from `tests/` after any change to `toolbox/`. All run on synthetic data.

| Test | Checks |
|---|---|
| `test_params` | Settings load correctly, and no value is typed into toolbox code |
| `test_designs` | Every folder layout, the count check, trim times, compile |
| `test_formats` | Probe units, short channels, `.snirf` orientation |
| `test_triggers` | Both trigger encodings, flags, manual corrections, segments |
| `test_layouts` | BIDS, scan lists, corrected triggers |
| `test_ssr`, `test_spatial_pc`, `test_edge_inputs`, `test_aux`, `test_aux_native`, `test_zero_intensity`, `test_flag_motion`, `test_qc_report`, `test_isc_band`, `test_edge_sensitivity` | One step or input type each, as named |
| `test_smoke` | Everything end to end: every motion-correction method, every trim option, the pop-up, manual and function scripts (with stand-in dialogs from `tests/dialog_stubs`), and the helper scripts |

## Documents in docs/

| File | Contents |
|---|---|
| [PARAMETERS.md](PARAMETERS.md) | Lists every parameter and option, with its source and where the value comes from. |
| [METHOD_NOTES.md](METHOD_NOTES.md) | Covers edge handling, motion detection and correction, and accelerometers. |
| [HOMER_COMPARISON.md](HOMER_COMPARISON.md) | Compares the included Homer2 functions with Homer3, step by step. |
| [CHANGES.md](CHANGES.md) | Lists what changed from fNIRSpreProcessing: bug fixes, added features and removed options. |

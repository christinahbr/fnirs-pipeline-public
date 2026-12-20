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
either. If you do have Homer2 or Homer3 on your MATLAB path, put this toolbox **after** them or leave them off. Homer3 has files with
the same names (for example `GetExtinctions.m`), and whichever copy comes first on the path is the one MATLAB runs.

**Results will not exactly match Homer3.** One difference matters. This toolbox converts to HbO/HbR with a different default
extinction-coefficient table than Homer3 (Gratzer / Kollias, from Prahl's compilation, rather than Wray et al., 1988). At 760/850 nm the
conversion weights differ by 2-5%, so results won't exactly match Homer3's. I kept this table because fNIRSpreProcessing has always
used this table. The other differences, step by step, are in `docs/HOMER_COMPARISON.md`.

### Recordings the pipeline was tested on

| System | Software | Recordings | What was checked |
|---|---|---|---|
| NIRx NIRSport2 | Aurora 2023.9.3, 2023.9.6, 2025.2.3, 2025.2.4 | One and two sensor sets, accelerometer on and off | The checks compared the `.snirf` reader with the `.nirs` file Aurora wrote beside each `.snirf` file (data, time, channel order, triggers), and covered short channels, accelerometers, triggers (`.snirf`, `_lsl.tri`) and the BIDS layout. |
| NIRx NIRScoutX 64x32 | NIRStar 15.3 | With and without short channels | The checks compared short detectors from the `.hdr` with the probe geometry and triggers from `.evt` digital-input bits with `.hdr` Events, and covered segments from marker order and a full run from raw files to outputs. |

These checks used recordings from CH's own studies, which are not part of this repo. The tests included here run on synthetic data.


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

These fNIRSpreProcessing scripts were removed on 2026-10-30. `prePREprocessing.m` was replaced by `checkStudy.m`. `triggerCheck.m`,
`triggerChangeManual.m` and `triggerDuplicate.m` were replaced by `triggerReport`, which reports the triggers of every scan.
Corrections, including copying a trigger that a partner's file has, now go in the manual-corrections file instead of being written
into the raw files. `reOrganizeFolders.m` was removed because a scan list (layout 3 in [Data organization](DATA_ORGANIZATION.md)) handles
any folder organization without moving data. `reduceMagChans.m`, which divided unusually large channels by a fixed factor, and `postReduction.m`, its comparison script, were also removed.

## Parameters and their sources

Every setting and option is listed in **`docs/PARAMETERS.md`** with its value, what the setting does, the papers that describe the method or use a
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
- **This toolbox's own choices** (reasons in `docs/METHOD_NOTES.md`) are the accelerometer regression design, the edge-handling
  protocol, and the ISC permutation count.

Report the values you used. `pipelineParamsUsed` in each output file has all of them.

## Changes from fNIRSpreProcessing

I kept fNIRSpreProcessing's setting for every parameter unless a bug, a measurement, or a published source justified a change.

Several settings are unchanged. The default bandpass is the same in both repos, **0.008-0.2 Hz** with a zero-phase Butterworth filter,
5th-order high-pass and 3rd-order low-pass. Motion correction is still wavelet (db2, IQR 1.5) by default. The bad-channel screen is the
same (saturation of 2 s or more, and a QCoD threshold of 0.6 - 0.03 x sampling rate). Hb conversion with partial pathlength factors
[6 6], z-scoring of the whole recording, the 15 mm short-channel distance, the motion-detection thresholds (5 / 2 / 1 s / 1 s), and the
first two output files are also unchanged (the third was removed on 2026-12-02; see below).
With the same settings, this repo reproduced data that fNIRSpreProcessing had processed exactly (maximum difference 0). A later check
on MATLAB R2026a compared new output with output made earlier by older commits of this code. The two were not byte-identical. The
largest difference was 1.5e-04 across three sample datasets, including z-scored values, and no channel changed between kept and
removed. That check does not separate the MATLAB version from the code.

These bugs were fixed:

| Problem in the old code | Now |
|---|---|
| Short-channel regression did nothing. `hmrSSR` was called with its default "task" mode and no stimulus onsets, so `hmrSSR` returned the data unchanged. Data preprocessed with short-channel regression before 2026-10-17 was not actually corrected. | Short-channel regression runs over the whole recording, using each long channel's nearest short channel. |
| Short channels already flagged as bad were still used as regressors. | Bad short channels are skipped. If none is usable, the regression is skipped and the reason is recorded in `ssrInfo`. |
| `removeBadChannels` looped over both wavelengths as if they were separate channels, so a gap in the second wavelength could flag the wrong channel. Another copy crashed on any missing value. | Loops over channels and checks both wavelengths. Results are identical on data without gaps. |
| Exact-zero light intensity (a detector dropout) became infinite optical density and crashed the wavelet step. | Exact zeros are treated as missing, like saturation. Small negative readings, which are normal noise in some files, are left alone. |
| NIRScout raw triggers ignored the marker code, so every column of `s` held every trigger and `events.tsv` had duplicate rows. Output from multi-code NIRScout recordings has the wrong `s`. Recordings with one code, and corrected triggers from `triggerReport`, were not affected. | Each code has its own column, and `events.tsv` gives the code. |
| Probe positions in meters gave all-NaN output, and cm positions with no stated unit gave HbO and HbR 10 times too large. | Conversion uses the same unit check as short-channel detection. |
| A flat (constant-intensity) channel passed the QCoD screen, and a flat short channel then turned long channels into NaN. | Flat channels fail the screen and are never regressed on. |
| All-zero probe positions, or the spatial PC filter with fewer than 3 long channels left, finished as `processed` with unusable output. | The scan stops with a clear error and is listed as failed at the end of the run. |
| A corrected trigger outside the recording landed on the first or last sample. | Such a trigger is skipped with a warning. |
| `.tri` onsets ignored a file clock that does not start at 0; `folderRename` could move a folder inside one with the target name; SNIRF stim arrays with as many triggers as columns could be read the wrong way round. | Onsets count from the first sample; `folderRename` stops before renaming anything; rising onsets settle the orientation in most of these cases. |
| macOS `._` metadata files next to the data were mistaken for the real files (`._rec_probeInfo.mat` sorts first), so the scan failed. | Hidden files are ignored wherever the pipeline looks for data files. |
| Wavelet correction crashed on a recording with fewer samples than data columns, and a very short recording with few channels finished as `processed` although the high-pass filter cannot be applied to so short a recording. | The crash is fixed, and a recording shorter than one cycle of the high-pass cutoff stops with "Recording too short". |
| The spatial PC filter (`'spatialPC'`) did not match its paper (Zhang et al., 2016). The code used a nearly flat kernel (`exp(-r^2/50)` on a unit sphere, rather than sigma = 50 degrees of arc), filtered both wavelengths of optical density together, and swapped latitude and longitude. The filter was also skipped without a message when the scan had no `probeInfo` coordinates, while the output still said `motionCorr` 2. | The filter was rewritten from the paper and is applied to HbO and HbR separately after conversion, with sigma = 50 degrees (`motionCorrection.spatialPCSigmaDeg`), on active long channels only, and without the Mapping Toolbox. Without coordinates the filter stops with a clear error. Analyses that used code 2 without coordinates as "no correction" get the same result from code 7. |
| The channel-loss check ran only when compile was also on, so turning on the check alone did nothing. | The check runs on its own and writes its two `.csv` reports. The data are compiled in memory for the check, and `_compile.mat` is saved only when compile is on. |
| The channel-loss report only handled dyads, and compiling all channels (output choice 1) with the check on stopped with an error (no file name was set for that case). | The report covers groups of any size (a `Group` column instead of `Dyad` for groups larger than two) and has files for all three output choices. |
| Compiling groups with more members than scans per member stopped with an error (scan folders were looked up by subject number), and with fewer groups than members per group the compiled arrays had extra all-NaN groups. | Scan folders are looked up by scan number, and the compiled arrays have one entry per group. |
| A trim time of 0 in a trim `.mat` or spreadsheet crashed the scan. An empty cell did too, with an unclear message. | 0 means "do not trim this scan", and an empty cell is a clear error for that scan. |
| `channelLossOnly` wrote the per-channel "noisy" table into both output files, so the "clean and certain" per-channel report was a copy. The script also added folders that no longer exist. | Each file gets its own table, and the toolbox path is found from the script's location. |
| `plotCheck` with one panel per channel needed `tight_subplot`, which was never included. | Uses MATLAB's built-in `tiledlayout`. |
| `folderRename` renamed raw files in subject folders, failed after renaming a subject folder whose scans needed renaming, failed on short names, and renamed output folders. | `folderRename` was rewritten and now renames folders only, skips output folders, and lists the renames before doing them. |
| The pop-up, manual and function scripts only found the toolbox when MATLAB's current folder was the toolbox folder. | They add the toolbox from their own location. |
| `testQCoD` used its own copy of the QCoD threshold and could only be pointed at a scan through a dialog. | Uses the pipeline's threshold, and takes an optional scan folder. |
| `.snirf` files written in row-major order (Aurora's writer, MNE and other C/C++/Python tools) with 3 or more triggers of one code were read as 3 triggers with wrong times; positions could be read transposed when the probe defined an optode no channel used; data stored with time as [start, step] were transposed into garbage. | Triggers are oriented by their known number of columns, positions by their coordinate dimension, and data by the number of channels before time is expanded. |
| Scan folders with the same name in different subject folders (`D1/alice/rest` and `D1/bob/rest`, or `S01/rest` and `S02/rest`) shared one id, so the trigger check merged their triggers and one subject could get another's. | Such scans are named `GROUP_SUBJECT_SCAN`, or `SUBJECT_SCAN` for single subjects. |
| Trigger times were on the file's own clock while the corrected triggers were placed from the first sample, so they landed late in files whose clock does not start at 0. After trimming, full-rate accelerometer data were shifted the same way. | Trigger times are measured from the first sample everywhere, and the accelerometer shift uses the trimmed start. |
| With all-zero probe positions, every channel counted as short. The quality report also labeled short channels with its own rule (units from the file only, no NIRScout `.hdr` list), which could disagree with the regression. | All-zero positions mean "geometry unknown" (only listed short detectors count), and the report uses the same rule as the regression. |
| Planning a BIDS dataset (`checkStudy`, `triggerReport`) wrote `derivatives/` into the dataset. | Planning writes nothing. |
| Leaving the compile pop-up blank stopped the run with an unclear error (after every scan was processed), and a trim spreadsheet read its number of scans from that pop-up. | The compile pop-up has defaults (do not compile), blank answers count as 0, and the trim spreadsheet uses the scans per subject from the first pop-up. |
| The header of `runNIRSPreproc.m` described an older version (pop-up order, output names, functions and contacts that no longer exist). | Lists the current pop-ups with the answers for a first run. |

These features were added:

| Addition | Default |
|---|---|
| All settings are in `datasets/defaults.json` and are saved with every output, together with the code's git commit. | always on |
| Accelerometer / gyroscope regression runs where the recording has that data (`docs/METHOD_NOTES.md`). | on when data exist |
| Motion flags come from the Homer motion detector at fNIRSpreProcessing's thresholds, run on unfiltered optical density. They are for quality control and sensitivity analyses only. | on (flags only) |
| Each scan gets a quality report (`qcReport`), and the study gets a summary (`compileQCReports`). | on |
| Targeted PCA motion correction (`'tpca'`) is a corrected version of the old PCA option, which was removed. | available, not used |
| Robust correlation for ISC (`isc.robust`) is AnalyzIR's `robust_corrcoef2`, ported exactly. | available, off |
| Motion censoring for ISC (`isc.motionCensor`, `motionCensorMask` + `iscCensored`) is available (see [Motion censoring as a sensitivity analysis](OUTPUTS.md#motion-censoring-as-a-sensitivity-analysis)). | available, off |
| ISC diagnostics include a band comparison (`iscBandDiagnostic`) and edge-handling checks (`iscEdgeSensitivity`, `dyadEdgeSensitivity`). | analysis tools |
| `.snirf` files are read directly (no Homer3), and every trigger is kept. The old reader kept only the first, and only if the trigger fell exactly on a sample time. | always |
| Short-channel regression can be set to automatic, always or never in the pop-up. Units are checked, and NIRScout short detectors are read from the `.hdr`. | the study setting (pop-up default) |
| Accelerometers are found by channel name, with any number of sensor units and any storage order, and are trimmed together with the optical data. | on when data exist |
| One script (`preprocessStudy`) handles every design. The number of subjects per group and scans per subject is checked against the folders before processing. | Replaces the four design scripts (`preprocessSoloSingle`, `preprocessSoloMulti`, `preprocessHyperSingle`, `preprocessHyperMulti`), which are removed. |
| The pipeline reads BIDS datasets (input and `derivatives/` output) and a scan list for any other organization, and detects the device from the files. | automatic |
| The trigger check (`triggerReport`) covers NIRScout and NIRSport2 triggers, expected counts, a partner check, manual corrections and a segmentation sheet. | run before preprocessing |
| Preprocessing uses the corrected triggers from the trigger check (so `s` matches `segments.csv`) and writes a BIDS `events.tsv` for every scan. | automatic when `trigger_check/triggers.csv` exists |
| Short-channel regression also runs with no motion correction (`'none'`). | when short-channel regression is on |
| Short-channel regression is used by default whenever the cap has short channels (`ssr.doSSR = "auto"`). The default used to be off. | on |
| Stuck (constant) accelerometer channels are ignored, and channel names without a set number are recognized. | always |
| Short-channel regression saves the short channel used by each long channel, and its distance. A long channel whose nearest short channel is unusable uses the nearest usable one (`ssr.fallbackToNextShort = true`; `false` leaves that long channel uncorrected). This decision was weighed against Gagnon et al. (2012). | on |
| Short-channel regression was rewritten as `shortSeparationRegression`, based on `hmrSSR.m` by NIRx Medical Technologies and the published formula. Results are identical, and the unused block-by-block mode was dropped. | when short-channel regression is on |
| Tests on synthetic data are in `tests/`. | run after any change |

The default band is unchanged (0.008-0.2 Hz). See [Choosing a bandpass](CHOOSING_A_BANDPASS.md) for why, and for the alternatives other
labs use.

These methods were tested but not adopted: TDDR motion correction, scalp coupling index, removing the
bandpass entirely, AR pre-whitening, and robust weighting (robust weighting is available as the option `isc.robust`, off by default).
The old PCA option (`'legacyPCA'`) was removed, because the method changed the signal much more than the other methods and wrote corrected data
back to the wrong rows (`docs/METHOD_NOTES.md`). Old outputs made with this option can be reproduced only with fNIRSpreProcessing.

**The uncertain-channel check was removed** on 2026-12-02. After correction and filtering, the old code replaced jumps larger than 3 SD
within 1 s by linear interpolation and removed a channel whose HbO correlated less than about 0.92 with the result (`_nouncertainch`).
The check was redundant. In CH's conversation data (220 scans, two bands), every channel the check flagged had already been removed by the
noisy-channel screen, probably because a jump within 1 s is rare in a signal already low-passed at 0.15-0.2 Hz. The check also has no
published precedent. The original code does not explain its threshold table, and Homer2 and Homer3 have no channel-level check after
correction (they handle remaining motion by rejecting trials or segments). Choosing 3 for the compile output now stops with an error, and settings files
that still contain `qa` give a warning and are otherwise read normally.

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

Run these from `tests/` after any change to `toolbox/`. All run on synthetic data: `test_params` (settings load correctly and no value is
typed into toolbox code), `test_designs` (every folder layout, the count check, trim times, compile), `test_formats` (probe units, short
channels, `.snirf` orientation), `test_triggers` (both trigger encodings, flags, manual corrections, segments), `test_layouts` (BIDS, scan
lists, corrected triggers), `test_ssr`, `test_spatial_pc`, `test_edge_inputs`, `test_aux`, `test_aux_native`, `test_zero_intensity`, `test_flag_motion`, `test_qc_report`,
`test_isc_band` and `test_edge_sensitivity`. `test_smoke` runs everything end to end: every motion-correction code, every trim option, the
pop-up, manual and function scripts (with stand-in dialogs from `tests/dialog_stubs`), and the helper scripts.

## Documents in docs/

| File | Contents |
|---|---|
| `PARAMETERS.md` | Lists every parameter and option, with its source and where the value comes from. |
| `METHOD_NOTES.md` | Covers edge handling, motion detection and correction, and accelerometers. |
| `HOMER_COMPARISON.md` | Compares the included Homer2 functions with Homer3, step by step. |

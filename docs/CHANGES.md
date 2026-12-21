# Bug fixes and changes

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

This page compares the pipeline with fNIRSpreProcessing, the lab's earlier preprocessing code: the settings that stayed the same, the bugs that were fixed, the features that were added, the options that were deprecated, and the other methods that were tested.

## Unchanged settings

These settings are the same as in fNIRSpreProcessing:

- **Bandpass:** 0.008-0.2 Hz by default, with a zero-phase Butterworth filter (5th-order high-pass and 3rd-order low-pass)
- **Motion correction:** wavelet by default (db2, IQR 1.5)
- **Bad-channel screen:** saturation of 2 s or more, and a QCoD threshold of 0.6 - 0.03 x sampling rate
- **Conversion to hemoglobin:** partial pathlength factors of [6 6]
- **Z-scoring:** uses the whole recording
- **Short channels:** channels shorter than 15 mm
- **Motion detection:** flags changes within 1 s that are larger than 5 SD or 2 optical density units, plus 1 s on either side
- **Output files:** `_preprocessed` and `_preprocessed_nonoisych` (a third file, `_preprocessed_nouncertainch`, was removed; see [Deprecated options](#deprecated-options))

With the same settings, this repo reproduced data that fNIRSpreProcessing had processed exactly (maximum difference 0). A later check
on MATLAB R2026a compared new output with output made earlier by older commits of this code. The two were not byte-identical. The
largest difference was 1.5e-04 across three sample datasets, including z-scored values, and no channel changed between kept and
removed. That check does not separate the MATLAB version from the code.

## Bug fixes

> [!IMPORTANT]
> Three of these bugs change results for data processed with the old code:
>
> - Short-channel regression did nothing.
> - Multi-code NIRScout recordings have the wrong `s` (raw triggers).
> - The spatial PC filter used the wrong amount of smoothing and swapped latitude and longitude.

| Problem in the old code | Now |
|---|---|
| Short-channel regression did nothing. `hmrSSR` was called with its default "task" mode and no stimulus onsets, so `hmrSSR` returned the data unchanged. Data preprocessed with short-channel regression in the old code were not actually corrected. | Short-channel regression runs over the whole recording, using each long channel's nearest short channel. |
| Short channels already flagged as bad were still used as regressors. | Bad short channels are skipped. If none is usable, the regression is skipped and the reason is recorded in `ssrInfo`. |
| `removeBadChannels` looped over both wavelengths as if they were separate channels, so a gap in the second wavelength could flag the wrong channel. Another copy crashed on any missing value. | Loops over channels and checks both wavelengths. Results are identical on data without gaps. |
| Exact-zero light intensity (a detector dropout) became infinite optical density and crashed the wavelet step. | Exact zeros are treated as missing, like saturation. Small negative readings, which are normal noise in some files, are left alone. |
| NIRScout raw triggers ignored the marker code, so every column of `s` held every trigger and `events.tsv` had duplicate rows. Output from multi-code NIRScout recordings has the wrong `s`. Recordings with one code, and corrected triggers from `triggerReport`, were not affected. | Each code has its own column, and `events.tsv` gives the code. |
| With `.snirf` files, the auxiliary-inputs number had to be above 0 for the accelerometer data to be read at all. When the number was above 0, a loop error wrote the same channel into every column of a sensor set, so each set held copies of its last channel (for example gyroscope Z six times), while the channel names were listed correctly. A channel count that the number did not divide evenly could crash the reader. The old code only saved the accelerometer data, so the preprocessed brain data were not affected. | Accelerometer and gyroscope channels are found from their names, with any number of units and any storage order, and the auxiliary-inputs number is ignored. |
| Probe positions in meters gave all-NaN output, and cm positions with no stated unit gave HbO and HbR 10 times too large. | Conversion uses the same unit check as short-channel detection. |
| A flat (constant-intensity) channel passed the QCoD screen, and a flat short channel then turned long channels into NaN. | Flat channels fail the screen and are never regressed on. |
| All-zero probe positions, or the spatial PC filter with fewer than 3 long channels left, finished as `processed` with unusable output. | The scan stops with a clear error and is listed as failed at the end of the run. |
| A corrected trigger outside the recording landed on the first or last sample. | Such a trigger is skipped with a warning. |
| `.tri` onsets ignored a file clock that does not start at 0; `folderRename` could move a folder inside one with the target name; SNIRF stim arrays with as many triggers as columns could be read the wrong way round. | Onsets count from the first sample; `folderRename` stops before renaming anything; rising onsets settle the orientation in most of these cases. |
| macOS `._` metadata files next to the data were mistaken for the real files (`._rec_probeInfo.mat` sorts first), so the scan failed. | Hidden files are ignored wherever the pipeline looks for data files. |
| Wavelet correction crashed on a recording with fewer samples than data columns, and a very short recording with few channels finished as `processed` although the high-pass filter cannot be applied to so short a recording. | The crash is fixed, and a recording shorter than one cycle of the high-pass cutoff stops with "Recording too short". |
| The spatial PC filter (`'spatialPC'`) did not match its paper (Zhang et al., 2016). The code used a nearly flat kernel (`exp(-r^2/50)` on a unit sphere, rather than sigma = 50 degrees of arc), filtered both wavelengths of optical density together, and swapped latitude and longitude. The filter was also skipped without a message when the scan had no `probeInfo` coordinates, while the output still said `motionCorr` 2 (the old number for `'spatialPC'`). | The filter was rewritten from the paper and is applied to HbO and HbR separately after conversion, with sigma = 50 degrees (`motionCorrection.spatialPCSigmaDeg`), on active long channels only, and without the Mapping Toolbox. Without coordinates the filter stops with a clear error. Analyses that used the old code 2 without coordinates as "no correction" get the same result from `'none'` (the old code 7). |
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

## Added features

| Addition | Default |
|---|---|
| All settings are in `settings/defaults.json` (the folder was named `datasets` until 2026-12-20) and are saved with every output, together with the code's git commit. | always on |
| Accelerometer / gyroscope regression runs where the recording has that data ([Method notes](METHOD_NOTES.md)). | on when data exist |
| Motion flags come from the Homer motion detector at fNIRSpreProcessing's thresholds, run on unfiltered optical density. They are for quality control and sensitivity analyses only. | on (flags only) |
| Each scan gets a quality report (`qcReport`), and the study gets a summary (`compileQCReports`). | on |
| Targeted PCA motion correction (`'tpca'`) is a corrected version of the old PCA option, which was removed. | available, not used |
| TDDR motion correction (`'tddr'`; Fishburn et al., 2019) runs the authors' reference code (added 2026-12-19). | available, not used |
| Robust correlation for ISC (`isc.robust`) is AnalyzIR's `robust_corrcoef2`, ported exactly. | available, off |
| Motion censoring for ISC (`isc.motionCensor`, `motionCensorMask` + `iscCensored`) is available (see [Motion censoring as a sensitivity analysis](OUTPUTS.md#motion-censoring-as-a-sensitivity-analysis)). | available, off |
| ISC diagnostics include a band comparison (`iscBandDiagnostic`) and edge-handling checks (`iscEdgeSensitivity`, `dyadEdgeSensitivity`); see [Optional ISC checks](OPTIONAL_ISC_CHECKS.md). | analysis tools |
| `.snirf` files are read directly (no Homer3), and every trigger is kept. The old reader kept only the first, and only if the trigger fell exactly on a sample time. | always |
| Short-channel regression can be set to automatic, always or never in the pop-up. Units are checked, and NIRScout short detectors are read from the `.hdr`. | the study setting (pop-up default) |
| Accelerometers are found by channel name, with any number of sensor sets and any storage order, and are trimmed together with the optical data. | on when data exist |
| One script (`preprocessStudy`) handles every design. The number of subjects per group and scans per subject is checked against the folders before processing. | always |
| The pipeline reads BIDS datasets (input and `derivatives/` output) and a scan list for any other organization, and detects the device from the files. | automatic |
| `makeTriggerSpec` builds a trigger spec by asking questions in pop-ups (added 2026-12-20). | optional |
| The trigger check (`triggerReport`) covers NIRScout and NIRSport2 triggers, expected counts, a partner check, manual corrections and a segmentation sheet. | run before preprocessing |
| Preprocessing uses the corrected triggers from the trigger check (so `s` matches `segments.csv`) and writes a BIDS `events.tsv` for every scan. | automatic when `trigger_check/triggers.csv` exists |
| Short-channel regression also runs with no motion correction (`'none'`). | when short-channel regression is on |
| Short-channel regression is used by default whenever the montage lists short channels (`ssr.doSSR = "auto"`). The default used to be off. | on |
| Stuck (constant) accelerometer channels are ignored, and channel names without a set number are recognized. | always |
| Four options for building the scalp signal from the short channels (`ssr.regressor`, added 2026-12-20): the nearest short channel, the most correlated one, the average of all, or up to 6 principal components of all. The default (`"nearest"`) gives the same output as before. See [Short channels and accelerometers](SHORT_CHANNELS_AND_ACCELEROMETERS.md). | `"nearest"` |
| Short-channel regression saves the short channel used by each long channel, and its distance. A long channel whose nearest short channel is unusable uses the nearest usable one (`ssr.fallbackToNextShort = true`; `false` leaves that long channel uncorrected). This decision was weighed against Gagnon et al. (2012). | on |
| Short-channel regression was rewritten as `shortSeparationRegression`, based on `hmrSSR.m` by NIRx Medical Technologies and the published formula. Results are identical, and the unused block-by-block mode was dropped. | when short-channel regression is on |
| Tests on synthetic data are in `tests/`. | run after any change |

The default band is unchanged (0.008-0.2 Hz). See [Choosing a bandpass](CHOOSING_A_BANDPASS.md) for why, and for the alternatives other
labs use.

## Deprecated options

These options were part of fNIRSpreProcessing and can no longer be chosen. Old outputs made with either of the two motion-correction methods can be reproduced only with fNIRSpreProcessing.

| Deprecated option | Why the option was removed | Use instead |
|---|---|---|
| Legacy PCA motion correction (`'legacyPCA'`) | The method wrote corrected data back to the wrong rows and changed the signal much more than the other methods ([details](MOTION.md#removed-legacy-options)). | Targeted PCA (`'tpca'`), or the default, wavelet |
| Baseline volatility motion correction (`'baselineVolatility'`) | The method ran on raw intensity, so short-channel and accelerometer regression were skipped ([details](MOTION.md#removed-legacy-options)). | Wavelet (the default) |
| Uncertain-channel check and its output file (`_nouncertainch`) | In my data, the check removed no channels beyond the noisy-channel screen (explained below). | The output without noisy channels (`_nonoisych`) |
| Auxiliary-inputs field in the Study Info pop-up (`numaux`) | Accelerometers and gyroscopes are now found from their channel names. | Nothing to enter. Scripts can still pass `numaux`, but the value is ignored. |
| Separate scripts for each study design (`preprocessSoloSingle`, `preprocessSoloMulti`, `preprocessHyperSingle`, `preprocessHyperMulti`) | One script now handles every design. | `runNIRSPreproc`, or `preprocessStudy` in a script |

Other scripts that were replaced, such as `prePREprocessing.m` and `triggerCheck.m`, are listed under [Removed scripts](REFERENCE.md#removed-scripts).

**More about the uncertain-channel check.** The check came from Shannon Burns's code. After correction and filtering, the old code replaced jumps larger than 3 SD
within 1 s by linear interpolation and removed a channel whose HbO correlated less than about 0.92 with the result.
In my conversation data (220 scans, two bands), every channel the check flagged had already been removed by the
noisy-channel screen, probably because a jump within 1 s is rare in a signal already low-passed at 0.15-0.2 Hz. The check also has no
published precedent that I could find. Homer2 and Homer3 have no channel-level check after
correction (they handle remaining motion by rejecting trials or segments). Choosing 3 for the compile output now stops with an error, and settings files
that still contain `qa` give a warning and are otherwise read normally. The compile step picks files by name, so an old `_nouncertainch` file in a folder is ignored.

## Other methods tested

I tested five other methods, and the results did not support adding any of them to the default steps. The first four rows come from 29 scans of people watching videos. For those rows, z
shows how far ISC was above chance (circular-shift null), and a higher z means the shared signal was easier to detect.

| Method | Purpose | Test result | Status in this pipeline |
|---|---|---|---|
| Scalp coupling index for rejecting channels | Removes channels where the heartbeat is weak, a sign of poor contact with the scalp | Depending on the cutoff, 11-37% of long channels would be removed, compared with 0.9% for the QCoD screen. At a middle cutoff, the extra channels had about the same ISC as the others (Fisher z .164 and .167). The recordings were sampled at about 5 Hz, barely fast enough to measure the heartbeat, so results may differ at higher sampling rates. | Reported for each channel in the quality report, but not used to remove channels |
| Almost no bandpass (0.004-1.2 Hz) | Keeps nearly all frequencies, similar to AnalyzIR's advice not to filter | ISC was detected about as well (z = 8.2, compared with 8.5 for 0.008-0.2 Hz), but long channels stood out less from short channels (difference in z of 5.1, compared with 6.2). More of the shared signal may therefore have come from the scalp. | Not a default. You can set your own band ([Choosing a bandpass](CHOOSING_A_BANDPASS.md)) |
| Prewhitening (autoregressive, AR) | Removes the slow, predictable part of each signal before correlating | Results depended on how the model was fitted (z = 12.2 with one version and 5.4 with another, compared with 8.5 without prewhitening). Prewhitening also changes the question, because slow shared changes are usually the signal of interest in ISC ([explanation](TOOLBOX_COMPARISON.md#why-this-pipeline-filters-and-corrects-motion)). | Not available |
| Robust weighting of the correlation | Gives less weight to extreme samples, such as motion spikes | Detection was nearly the same (z = 8.4, compared with 8.5). In conversation data, synchrony between partners was also nearly the same (.025, compared with .023). Robust weighting may matter more when large movements are frequent, as in studies of infants. | Available as `isc.robust`, off by default ([how to use](OPTIONAL_ISC_CHECKS.md#robust-correlation-robustcorr)) |
| TDDR as the default motion correction | Reduces motion spikes, like wavelet | In 80 scans, TDDR left larger spikes than wavelet (16.9 SD, compared with 4.4) and removed more signal shared across people (ISC of the removed part .060, compared with .031) ([full comparison](MOTION.md#comparing-motion-correction-methods)). | Available as `'tddr'` |

---

**← Return to [the list of pages](../README.md#pages)**

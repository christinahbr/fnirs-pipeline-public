# Using the outputs

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

Each scan gives two `.mat` files (in `PreProcessedFiles/`, or `derivatives/fnirs-pipeline/` for BIDS with `desc-` names), which differ
only in which channels are set to NaN:

| File | Channels removed | Typical use |
|---|---|---|
| `_preprocessed` | none | Inspecting every channel, including those the screen removed |
| `_preprocessed_nonoisych` | noisy channels (saturation, QCoD) | Main analyses |

Output made before 2026-12-02 also has a third file, `_preprocessed_nouncertainch`. This file came from a second channel check, inherited
from Shannon Burns's code, that ran after motion correction and filtering. The check smoothed over jumps larger than 3 SD within 1 s and
marked a channel "uncertain" if its HbO then correlated less than about 0.92 with the original. Uncertain channels were removed in this
third file. The check was removed for two reasons. First, the check was redundant. In my conversation data (220 scans, two bands), every
channel the check flagged had already been removed by the noisy-channel screen, so `_nouncertainch` and `_nonoisych` always contained the same
channels. Jumps that large within 1 s are rare once the signal has been low-pass filtered at 0.15-0.2 Hz. Second, the check has no published
precedent. Burns's code does not explain its threshold, and Homer2 and Homer3 have no channel-level check after correction. The compile
step picks files by name, so an old `_nouncertainch` file in a folder is ignored.

```matlab
L = load('IPC_01_IPC_01_A_rest_preprocessed_nonoisych.mat');
X = L.z_oxy;                                      % time x channels, z-scored HbO; L.oxy is not z-scored
long = L.qcReport.channels.type == "long";        % short channels are still in the columns: drop them for analysis
X = X(:, long);                                   % columns that are all NaN are removed channels
```

Every file contains these variables:

| Variable | Contents |
|---|---|
| `oxy`, `deoxy`, `totaloxy` | These hold HbO, HbR and HbT as time x channel, in the channel order of `SD.MeasList`. |
| `z_oxy`, `z_deoxy`, `z_totaloxy` | These hold the same signals, z-scored. |
| `t` | Gives time in seconds from the recording start. |
| `s` | Holds the triggers as samples x trigger codes. For `.snirf` files, there is one column per code, in order of first appearance. |
| `samprate` | Gives the sampling rate. |
| `SD` | Describes the probe (sources, detectors and channels). |
| `aux` | Holds accelerometer / gyroscope data on the same time grid, as samples x 4 x 3. |
| `ssrInfo`, `auxInfo` | These record what the short-channel and accelerometer regressions did, or why they were skipped. |
| `motionFlags` | Marks flagged motion windows, for quality control only. |
| `qcReport` | Reports per-channel quality. |
| `pipelineParamsUsed` | Records every setting and the code version. |
| `events` | Lists the triggers in `s`, one row each. |
| `triggerSource` | Says where the triggers came from, either the raw files or the corrected `triggers.csv`. |
| `triggerColumns` | Gives the trigger code and label of each column of `s` (`code` is NaN when the trigger has a name instead of a number). |

Next to them the run writes these files:

- `<scan>_qc_channels.csv` has one row per channel, with its distance, short or long, QCoD and scalp coupling index.
- `<scan>_qc_aux.csv` has one row per sensor channel, saying whether the sensor channel is present, flat, clipped or noisy.
- `<scan>_qc_summary.csv` has the scan's quality summary.
- `<scan>_events.tsv` (for BIDS, `_desc-preprocessed_events.tsv`) has the triggers in `s` as a BIDS events file, with the onset in
  seconds from the first sample of the output, the trial type and the code.
- `channel_mnicoords.csv` is written when a `digpts.txt` file was found.

`compileQCReports(outputFolder, 'qc_all.csv')` combines the summaries of every scan into one table. In that table, look for scans with many bad
channels, sensors that are flat or clipped, or an unusually large `aux_median_R2`.

The pipeline has already filtered the whole recording, so you can now cut analysis windows from the outputs with `segments.csv`. Without trimming,
`start_frame` and `end_frame` in `segments.csv` index the rows of the output arrays directly (both count from the recording start,
sample 1):

```matlab
S = readtable('trigger_check/segments.csv', 'TextType', 'string');
S = S(S.status == "ok" | S.reviewer_ok == "1", :);              % reviewed segments
k = find(S.scan_id == "IPC_01_IPC_01_A_rest" & S.segment == "rest", 1);
w = L.z_oxy(S.start_frame(k):S.end_frame(k), long);
```

Keep windows at least 10 s away from the recording's start and end, where the filter's start-up artifact is (`docs/METHOD_NOTES.md`).

## Choosing a signal to analyze

- Analyze the `_preprocessed_nonoisych` file, in which noisy channels are already set to NaN.
- Analyze HbO as the main signal and report HbR as well. Best-practice guidance for fNIRS papers asks for both
  (Yücel et al., 2021).
- For correlations (ISC, synchrony, functional connectivity), use `z_oxy` / `z_deoxy`. Z-scoring is a per-channel rescaling, so a correlation does
  not change, but channels and people are put on the same scale when you average or plot them.
- For a GLM (task activation, betas), use `oxy` / `deoxy` (concentration changes, not z-scored), so effects are in concentration units,
  and read the GLM notes in [Choosing a bandpass](CHOOSING_A_BANDPASS.md).
- Always drop the short channels (`qcReport.channels.type == "short"`), because they measure the scalp, not the brain.

## Removed channels and ROIs

Removed channels are NaN in the `_nonoisych` file, so analyses skip them. No whole scan is excluded for losing channels, and most scans lose few. What to check is how losses affect the regions of interest you analyze:

- **If you average channels into an ROI, consider whether all of its channels are available.** When an ROI is the average of two channels and one was removed, that scan's value comes from one channel, so the ROI covers a smaller area and is noisier than the same ROI in other scans. Decide before you look at results whether to keep such scans, and report how many there were.
- **An ROI with no channels left has no value for that scan.** The value is missing for that ROI only.
- **Look at unusual scans.** In the table from `compileQCReports`, an unusually high `motion_fraction` (share of the scan flagged as motion) or `aux_median_R2` (share of the signal the accelerometers explained) marks a scan to inspect with `plotCheck` or `practiceProcess`.

```matlab
L = load(f);                                                   % one _preprocessed_nonoisych.mat
roi = [28 30];                                                 % the channels you average into this ROI
nAvailable = sum(~all(isnan(L.z_oxy(:, roi)), 1));             % how many of them are left
roiSignal = mean(L.z_oxy(:, roi), 2, 'omitnan');               % the ROI's average over the channels that are left
```

## Next steps

Load every scan, drop the short channels, cut your windows, and then run your analysis:

```matlab
F = dir(fullfile('/path/to/data/PreProcessedFiles', '**', '*_preprocessed_nonoisych.mat'));
for k = 1:numel(F)
    L = load(fullfile(F(k).folder, F(k).name));
    long = L.qcReport.channels.type == "long";
    X{k} = L.z_oxy(:, long);                                    % time x long channels
    E{k} = L.events;                                            % triggers: onset (s from the first sample), trial_type, value
end
```

Windows can be cut from `segments.csv` (above) or from `events`. The sample of an event is `round(onset * samprate) + 1`.

To combine everything into one file, use the compile step kept from fNIRSpreProcessing (nested-folder layout only, turned on in the
Compile data info pop-up). The compile step writes `oxy3D` and `deoxy3D`, with one entry per scan. Each entry holds every subject's data, time, triggers,
accelerometer data, sampling rate and lost channels. The
[fNIRSpreProcessing README](https://github.com/abinnquist/fNIRSpreProcessing#preprocessing-from-raw-data-to-hb-change) describes the
structure, apart from the triggers. `7_postPreProcessing/plotCheck.m` uses this file.

The compiled file keeps every trigger code. The trigger field (`triggers`, or `triggers1` and `triggers2` for the two partners) has one
column per code, and the table `triggerCodes` says which code each column holds. The columns are the same for every subject and scan, so
look a code up instead of assuming its position:

```matlab
col = find(oxy3D(1).triggerCodes.code == 2);                    % the column that holds trigger code 2
onsets = find(oxy3D(1).triggers(:, col, 5));                    % samples at which subject 5 has that trigger in scan 1
```

## Motion censoring as a sensitivity analysis

Motion censoring is optional and not part of the default analysis. I am not aware of an established standard for censoring motion
in fNIRS inter-subject correlation, so censoring is set up as a check of whether a result depends on moments flagged as motion, reported next
to the uncensored result.

---

**← Return to [Short channels and accelerometers](SHORT_CHANNELS_AND_ACCELEROMETERS.md)**

**Continue to [Setting up a new study](NEW_STUDY.md) →**

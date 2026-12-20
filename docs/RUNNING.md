# Running the pipeline

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

fNIRSpreProcessing offered three ways of starting a run, and all three are kept. You can answer pop-ups, fill in a script, or call a
function. They give the same output. All three call `toolbox/1_design_extract/preprocessStudy.m`, which you can also call directly from
your own script (the fourth option below).

**Option 1 uses pop-ups.** Open `toolbox/runNIRSPreproc.m` and press Run. The pop-ups come in this order:

1. **Study Info** asks for the folder prefix (leave the prefix blank to use every folder), the subjects per group (1 for single subjects, 2 for
   dyads, and so on), the scans per subject,
   and the full path of your study's overrides file. If you leave the path blank, the defaults in `datasets/defaults.json` are used (see
   [Setting up a new study](NEW_STUDY.md)).
2. In **Motion correction**, wavelet is preselected and is the default in `datasets/defaults.json`. The options are listed in the
   `motionCorr` row of the table below.
3. **Short channels** offers "use the study setting" (preselected), "automatic", "yes" and "no" (see
   [Short channels](SHORT_CHANNELS_AND_ACCELEROMETERS.md)).
4. In **Device**, choose "Detect from the files" (I recommend this) or the system.
5. **Compile data info** covers the channel-loss check, ID length, compile yes/no, number of scans, z-scored or not, and channel rejection
   level. These only matter if you want everything combined into one `.mat`, or a report of the channels lost per subject and scan
   (nested-folder layout only). The channel-loss check works with or without compiling. Leave the defaults (0) to skip both.
6. In **Trimming**, the usual answer is **No trim** (preselected). Recordings are then processed at full length, and you cut analysis
   windows afterwards. See [Trimming](#trimming) for when trimming helps.
7. In the **folder window** ("Choose the folder that holds all your data"), pick the folder that holds all your data.

**Option 2 runs without pop-ups.** Open `toolbox/helperScripts/manualPreProc.m`, fill in the inputs at the top, and press Run.

**Option 3 runs the pipeline as a function.** The call is `functionPreProc(dataprefix, subjectsPerGroup, scansPerSubject, motionCorr, device, numaux, datasetName,
shortChannels)`, and the last two arguments are optional. For example, `functionPreProc('IPC', 2, 3, 'wavelet', 0, 0)` processes dyads
with three scans each, with wavelet correction, the device detected from the files and 0 for `numaux`, which is ignored and kept only so older calls still run. In fNIRSpreProcessing, the
second and third arguments were hyperscan (0/1) and multiscan (0/1). A call written that old way now stops with a message instead of
running.

You can also run the pipeline from your own script. This is needed for a scan list, a different output folder, or reruns:

```matlab
cfg = struct('rawdir', '/path/to/data', 'subjectsPerGroup', 2, 'scansPerSubject', 3, ...
             'datasetName', '/path/to/my_study/fnirs_overrides.json', 'shortChannels', 'auto', ...
             'outputDir', '/path/to/fnirs_out');            % optional: keep outputs out of the data folder
out = preprocessStudy(cfg);                                 % out.scans lists every scan and its status
```

| Option | What the option does | Default |
|---|---|---|
| `rawdir` | Names the folder that holds all the data. | required |
| `subjectsPerGroup`, `scansPerSubject` | They give the design, which is checked against the folders before anything runs. | required |
| `dataprefix` | Only folders starting with this prefix are data (nested layout). | `''` (every folder) |
| `scanList` | Gives a CSV file or table of scans for any other organization. | none |
| `layout` | Chooses how the data are organized: `'bids'`, `'folders'` (nested folders) or `'list'` (a scan list). With `'auto'`, a folder with `dataset_description.json` or `sub-*` folders is read as BIDS and any other folder as nested folders. Setting `scanList` selects `'list'`. See [Data organization](DATA_ORGANIZATION.md). | `'auto'` |
| `groupColumn` | For BIDS with dyads or larger groups, names the column of `participants.tsv` that gives each subject's group. | `'group'` |
| `device` | 0 detects the device, 1 is NIRScout / NIRSport1, 2 is `.nirs`, and 3 is `.snirf`. | 0 |
| `motionCorr` | Names the method: `'wavelet'` (wavelet filtering), `'tpca'` (targeted PCA), `'baselineVolatility'`, `'spatialPC'` (spatial PC filter, which needs a probeInfo file and at least 3 long channels left after screening, with wide head coverage), `'cbsi'`, `'ssrOnly'` (short-channel regression only), or `'none'` (no motion-correction step; short-channel and accelerometer regression still run if they are on). The old PCA by channel was removed. Numbers are not accepted, because methods have been named since 2026-12-07. | the study setting (`motionCorrection.method`, default `'wavelet'`) |
| `shortChannels` | Takes `''` (the study setting), `'auto'`, `'yes'` or `'no'`. | `''` |
| `useAux` | Turns accelerometer regression on (`true`) or off (`false`). | `true` |
| `datasetName` | Gives the path of the study's overrides `.json` file to apply (or a folder name in `datasets/`, such as `example_study`). | `''` (the defaults in `datasets/defaults.json`) |
| `paramOverrides` | Holds other settings for this run, for example `struct('bandpass', struct('hz', [0.01 0.5]))`. | none |
| `outputDir` | Sets where outputs go. | inside `rawdir` |
| `overwrite` | Redoes scans that already have output. | `false` |
| `allowCountMismatch` | Processes the data even if the folders do not match the design. | `false` |
| `folders` | Limits processing to these group / subject folders. | all |
| `triggers` | Chooses which triggers go into the outputs. With `'auto'`, the corrected triggers from the trigger check (`triggers.csv` in `rawdir/trigger_check/`, or `rawdir/derivatives/trigger-check/` for BIDS) are used if that file exists. A path to a `triggers.csv` file uses that file, which needs its `trigger_report.csv` beside it. `'none'` uses the triggers in the raw files. With corrected triggers, the trigger matrix `s` matches `segments.csv`, and scans the trigger check did not cover keep the triggers in their raw files, with a warning. See [Checking triggers](TRIGGERS.md). | `'auto'` |
| `trim`, `trimTimes`, `compInfo` | These are the trimming options (see [Trimming](#trimming)) and the compile options, kept from fNIRSpreProcessing. | no trim, no compile |

A scan whose output file already exists is skipped when you rerun, so a run that stopped can simply be started again, and the new run continues
where the old one left off. To redo scans with different settings, set `overwrite = true`, delete the old output, or (better, so both versions
can be compared) write to a new `outputDir`. Scans with no recognizable raw files are reported as `no data` and checked again on the next
run. If a scan fails, the error is printed, the remaining scans are still processed, and the failed scans are listed at the end. Fix
the problem and run again.

Wavelet motion correction is the slowest step of a run. Long recordings take noticeably longer than short ones.

## Trimming

Trimming removes the beginning of a recording before anything else is done. Trimming only cuts the start, and the end is never trimmed. You
choose a trimming option in the Trimming pop-up, or with the `trim` option in a script. The options are numbered in the order the pop-up lists them.

| Option | The processed recording starts at |
|---|---|
| 1 | the first sample (no trim) |
| 2 | the first trigger |
| 3 | the last trigger |
| 4 | a start frame per scan from a `.mat` file holding `trimTimes` |
| 5 | a start frame per scan from a spreadsheet (one row per group or subject, one column per scan and subject, read by `trimConvert`) |

In options 4 and 5, a start of 0 means "do not trim this scan". An empty cell is an error for that scan, so a forgotten value is not
silently ignored.

**By default, nothing is trimmed.** I suggest not trimming to your analysis window. Instead, preprocess the full recording and cut
windows afterwards. A filter needs data on both sides of each sample, so filtering works better on continuous data than on cut
segments, especially for high-pass filters (Widmann et al., 2015). Filtering the whole recording keeps the filter's edge effects out of
your windows ([Handling recording edges](METHOD_NOTES.md#handling-recording-edges)). Preprocessing the full recording also keeps every time on one clock with the raw files, `triggers.csv` and `segments.csv`.

Trimming helps when the stretch before the task is unlike the rest of the recording. Several steps use the whole recording: the
bad-channel screen (QCoD), the wavelet threshold, the PCA methods, the accelerometer regression and the z-scoring. A long stretch before
the task that is unlike the rest (the cap being adjusted, the participant moving around or talking to the researcher, lights changing, a
recording left running for many minutes before the task) can change how the whole recording is cleaned and scaled. Trimming that stretch off keeps
the stretch out of those calculations. Trimming can also save time when recordings start long before the task.

> [!TIP]
> **If you trim, leave at least 10 s before the first trigger.** Filter start-up effects last at least that long, and possibly
> considerably longer (Nastase et al., 2019; [Handling recording edges](METHOD_NOTES.md#handling-recording-edges)). The edge-handling protocol on that page also
> keeps analysis windows at least 10 s from the recording's ends (setting `isc.edgeSec`). Options 2 and 3 cut exactly at a trigger, so
> the start-up effects fall on the first seconds of the task. I recommend option 4 or 5 instead, with a start some time before the first
> trigger.

After trimming, `t`, `s` and the output `events.tsv` start at the new first sample, but `triggers.csv` and `segments.csv` are still on
the clock of the raw recording. To cut windows, use `s` or the output `events.tsv`, or subtract the number of trimmed frames from the
frames in `segments.csv`.

<details><summary><b>References</b></summary>

- Nastase SA, Gazzola V, Hasson U, Keysers C (2019). Measuring shared responses across subjects using intersubject correlation. *Social Cognitive and Affective Neuroscience* 14(6):667-685. doi:10.1093/scan/nsz037
- Widmann A, Schröger E, Maess B (2015). Digital filter design for electrophysiological data - a practical approach. *Journal of Neuroscience Methods* 250:34-46. doi:10.1016/j.jneumeth.2014.08.002

## Helper scripts

`helperScripts/practiceProcess.m` is for learning. The script preprocesses one scan with the same code as a full run, into a temporary folder.
The script then shows which channels were removed and why, whether short-channel and accelerometer regression ran, how much of the scan was flagged
as motion, and the signal before and after the correction steps. Set the scan folder (or leave the folder blank to choose one) and run the script section
by section. To use your corrected triggers, set `triggersFile` to the path of
the `triggers.csv` from the trigger check, and `scanId` to the scan's `scan_id` in `trigger_report.csv`.

The helper scripts kept from fNIRSpreProcessing still work: `5_qualityControl/testQCoD.m` (see which channels the QCoD screen marks bad, with their spectra),
`channelLossOnly.m`, `compileOnly.m` and `mniTableMaker.m`. Their descriptions are in the [fNIRSpreProcessing README](https://github.com/abinnquist/fNIRSpreProcessing).
`channelLossOnly.m` writes `QAreport_allsubj_channelskept.csv` (channels kept per subject and scan) and `QAreport_allch_channelskept.csv`
(how many subjects kept each channel). The channel-loss check in the Compile data info pop-up counts the channels *removed* instead, in
`QAreport_allsubj_cleanchannels.csv` and `QAreport_allchans_cleanchannels.csv` (`_allchannels` when all channels are compiled).

</details>

---

**← Return to [Checking triggers and building a segmentation sheet](TRIGGERS.md)**

**Continue to [Short channels and accelerometers](SHORT_CHANNELS_AND_ACCELEROMETERS.md) →**

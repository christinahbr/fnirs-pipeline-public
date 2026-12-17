# fnirs-pipeline

MATLAB code that preprocesses fNIRS data recorded with NIRx systems (NIRSport2 with Aurora, NIRScout or NIRSport1 with NIRStar). It takes
the raw recordings of a whole study, removes bad channels, motion artifacts and noise, and gives you oxy- and deoxyhemoglobin time series
ready for analysis, with a quality report for every scan. It continues the Social Cognitive Neuroscience (SCN) Lab's
[fNIRSpreProcessing](https://github.com/abinnquist/fNIRSpreProcessing) pipeline by Ashley Binnquist, which built on Shannon Burns's
[preprocessingfNIRS](https://github.com/smburns47/preprocessingfNIRS); most of the code and the step-based layout come from those repos.

The pipeline was developed and tested on naturalistic hyperscanning and inter-subject correlation (ISC) data: conversations between
partners (NIRScout and NIRSport2) and video viewing. It works for any NIRx recording, but some choices matter more when people talk;
they are collected in [Conversation studies](#conversation-studies).

**New to fNIRS preprocessing?** Read [What preprocessing does](#what-preprocessing-does) first, and look up unfamiliar terms in the
[Glossary](#glossary). Then follow the Quick start. Material for experts and for maintaining the code is collected in
[Reference](#reference) at the end.

## Quick start

1. **Check that you have what it needs.** MATLAB with the Signal Processing, Statistics and Machine Learning, and Wavelet toolboxes (tested
   on R2026a). Homer2 and Homer3 are not needed.
2. **Put the code and the data on your computer.** Download or clone this repo. If your data are in cloud storage (such as Box), make the
   data folder available offline or copy it to your computer. The pipeline reads every file, and files that are only in the cloud make
   it slow or make it fail.
3. **Organize the data.** Already have NIRx recordings? Put each recording's folder (all the files the recording software wrote) at
   `DATA/SUBJECT/SCAN/`, or `DATA/GROUP/SUBJECT/SCAN/` for dyads; see [Data organization](#data-organization). The file names inside do
   not matter. BIDS is also supported but optional.
4. **Make a settings file for your study.** I (CH) recommend this for every study. Copy `datasets/example_study/overrides.json` into your
   study's folder (for example `my_study/fnirs_overrides.json`). You will enter its full path in the first pop-up of step 8. As copied, the file changes
   nothing. Its one setting says that short-channel regression is used whenever the cap has short channels, which is already the
   default in `datasets/defaults.json`. The file is where you record any setting your study changes, so that every run of the study
   uses the same settings ([Setting up a new study](#setting-up-a-new-study)).
5. **In MATLAB, add the toolbox to the path:** `addpath(genpath('/path/to/fnirs-pipeline/toolbox'))`.
6. **Try one scan first.** I (CH) recommend this before a full run. Open `toolbox/helperScripts/practiceProcess.m`, set `scanfolder` to one
   scan's folder (and `overridesFile` to your file from step 4), and run it section by section. It shows what each step did to that scan.
7. **Check the folders and triggers.** Open `toolbox/0_checkData/checkStudy.m`, fill in the inputs at the top (data folder, subjects per
   group, scans per subject) and run it. It lists every scan it found and any trigger problems. Fix what it flags. If you will cut
   analysis windows from triggers, also give it a trigger spec, a CSV file that says which triggers each scan should have and which
   windows to cut from them ([a one-line example](#checking-triggers-and-building-a-segmentation-sheet)).
8. **Run the preprocessing.** Open `toolbox/runNIRSPreproc.m` and press Run. Answer the pop-ups:

   | Pop-up | Answer for a first run |
   |---|---|
   | Study info | prefix blank; subjects per group (1, or 2 for dyads); scans per subject; auxiliary inputs 0; the path of your overrides file from step 4 (or blank) |
   | Motion correction | Wavelet (preselected) |
   | Short-channel regression | Use the study setting (preselected) |
   | Device | Detect from the files (preselected) |
   | Compile data info | leave the defaults (0 = do not compile) |
   | Trim | No trim (preselected) |
   | Folder | the folder that holds all your data |

9. **Check the run.** It prints `Preprocessing N scans`, one line per scan, a summary such as `Done: 40 processed, 2 no data`, and a table
   of every scan's status. A scan that fails is listed with its error; the others are still processed.
10. **Check quality.** `T = compileQCReports('/path/to/data/PreProcessedFiles'); disp(T)` puts every scan's quality summary in one table.
    Then check what is left in the channels you will analyze ([Removed channels and ROIs](#removed-channels-and-rois)).
11. **Analyze.** Load the `_preprocessed_nonoisych.mat` files ([Using the outputs](#using-the-outputs)).

## What preprocessing does

An fNIRS system shines near-infrared light into the head from **sources** and measures how much comes back at **detectors** a few
centimeters away. Each source-detector pair is a **channel**, measured at two wavelengths of light. Changes in the returning light follow
changes in blood oxygenation in the tissue under the channel, which is what you want. But the raw signal also contains slow drift, the
heartbeat, breathing, slow blood-pressure waves (Mayer waves), blood flow in the scalp, and artifacts from movement. Preprocessing removes
as much of that as it can and converts light into hemoglobin. The steps, in the order this pipeline runs them:

1. **Read the recording** and its triggers (markers sent during the task), whatever the system and file type.
2. **Remove bad channels.** A channel whose detector was saturated (received too much light) for 2 s or more, or whose signal looks like
   noise rather than physiology (the QCoD test: a clean channel's power is concentrated at low frequencies), is set aside. Shorter gaps
   are filled in.
3. **Convert to optical density:** the log of each channel's light relative to its own average. This puts all channels on one scale,
   and the corrections below work on it.
4. **Correct motion.** Head movement shifts the optodes against the skin and creates spikes and steps. The default, wavelet correction,
   removes sudden outlying changes while keeping slower ones.
5. **Band-pass filter** (0.008-0.2 Hz by default): removes slow drift below and fast noise, such as the heartbeat, above.
6. **Remove measured motion** (NIRSport2 recordings with accelerometers): the part of the signal that follows the accelerometer and
   gyroscope is regressed out.
7. **Remove scalp signal** (caps with short channels, when turned on): short channels (about 8 mm) see mostly the scalp, so their
   signal is regressed out of each nearby regular channel.
8. **Convert to hemoglobin** with the modified Beer-Lambert law: oxyhemoglobin (HbO), deoxyhemoglobin (HbR) and their sum (HbT).
9. **Z-score.** Each channel is also z-scored (scaled to mean 0, SD 1) in a separate copy. (A second channel check after correction,
   the "uncertain channel" check, was removed on 2026-12-02; see [Using the outputs](#using-the-outputs).)
10. **Save** two versions of each scan (all channels; noisy channels removed), a quality report,
    and the triggers as an `events.tsv`.

Every setting is in `datasets/defaults.json`, and `docs/PARAMETERS.md` gives the source of each value. To see these steps on one of
your own scans, run `toolbox/helperScripts/practiceProcess.m`.

## Data organization

**Which layout to use.** For recordings you already have, use nested folders (layout 2): it only needs folders, not renamed files.
BIDS (layout 1) is worth it when you plan to share the data. A scan list (layout 3) handles any other organization without moving files.

**You point the pipeline at the one folder that holds all your data.** In scripts this folder is called `rawdir`. The pop-up version
asks you to pick it, and in the manual or function version you type its path (the three versions are described in
[Running the pipeline](#running-the-pipeline)). Everything is found from there. Three ways of organizing the data inside it work. BIDS
and nested folders are recognized automatically. A scan list has to be passed explicitly, so it can only be used from a script that
calls `preprocessStudy` or `triggerReport`, not from the pop-up version.

### 1. BIDS (optional; a standard for sharing data)

BIDS (Brain Imaging Data Structure) is the organization fMRI and EEG data are shared in; its fNIRS part is NIRS-BIDS
(Luke et al., 2025). Each scan is one file, named by its subject, optional session, task and optional run, inside a `nirs` folder:

```
rawdir/
  dataset_description.json            {"Name": "My study", "BIDSVersion": "1.10.0"}
  participants.tsv                    participant_id <tab> group   (group needed only for hyperscanning)
  sub-01/
    nirs/
      sub-01_task-rest_nirs.snirf
      sub-01_task-conversation_run-1_nirs.snirf
      sub-01_task-conversation_run-2_nirs.snirf
  sub-02/
    ses-1/nirs/sub-02_ses-1_task-rest_nirs.snirf          (sessions are optional)
    ses-2/nirs/sub-02_ses-2_task-rest_nirs.snirf
```

For a dyad (or larger group) study, every person is a subject, and `participants.tsv` says which group each belongs to:

```
participant_id  group
sub-01          dyad-001
sub-02          dyad-001
sub-03          dyad-002
sub-04          dyad-002
```

BIDS uses `.snirf` files (Aurora writes them; NIRScout data can be converted). `_nirs.nirs` files and `_nirs` folders holding NIRScout raw
files (`sub-01_task-rest_nirs/`) are also accepted. Output goes to `rawdir/derivatives/fnirs-pipeline/`, mirroring the input:
`derivatives/fnirs-pipeline/sub-01/nirs/sub-01_task-rest_desc-preprocessed_nirs.mat` (and `desc-nonoisych`).
The raw files are never changed. A BIDS dataset is recognized by its `dataset_description.json` or `sub-*` folders.

### 2. Nested folders (as in fNIRSpreProcessing)

One folder per group, subject and scan, holding all the files the recording software wrote:

| Design | Subjects per group | Layout | Example |
|---|---|---|---|
| Single subjects, one scan | 1 | `rawdir/SUBJECT/raw files` | `rawdir/IPC_101/` |
| Single subjects, several scans | 1 | `rawdir/SUBJECT/SCAN/raw files` | `rawdir/IPC_101/IPC_101_rest/` |
| Dyads, triads, ..., one scan | 2, 3, ... | `rawdir/GROUP/SUBJECT/raw files` | `rawdir/IPC_01/IPC_01_A/` |
| Dyads, triads, ..., several scans | 2, 3, ... | `rawdir/GROUP/SUBJECT/SCAN/raw files` | `rawdir/IPC_01/IPC_01_A/IPC_01_A_rest/` |

For example, a dyad study with two scans:

```
rawdir/
  IPC_01/
    IPC_01_A/  IPC_01_A_rest/  (2026-03-10_001.snirf, .nirs, _config.json, _probeInfo.mat, ...)
               IPC_01_A_task/
    IPC_01_B/  IPC_01_B_rest/
               IPC_01_B_task/
  IPC_02/ ...
```

Output goes to `rawdir/PreProcessedFiles/` (or to another folder you set with the `outputDir` option), with the same folders and the
file names fNIRSpreProcessing used (`IPC_01_IPC_01_A_rest_preprocessed.mat`, ...). If scan folders in different subject folders share a
name (`S01/rest` and `S02/rest`), the subject folder is added to the file name (`S01_rest_preprocessed.mat`).

**A shared prefix on folder names is now optional.** In fNIRSpreProcessing every group, subject and scan folder had to start with the
same study prefix (such as `IPC`), and folders without it were skipped. Leave the prefix blank and every folder is used (except hidden
folders and `PreProcessedFiles`). The prefix is still useful when the data folder also holds non-data folders (for example `probes/` or
`QC/`), because then only folders that start with it are treated as data. The optional compile step (combining all scans into one
`.mat`) still needs it.

### 3. Any other organization: a scan list

If your folders are organized some other way, list the scans in a CSV file and pass it as `scanList` to `preprocessStudy` or
`triggerReport` (see [Running the pipeline](#running-the-pipeline)). For example, for data stored as
`DYAD/fNIRS/SCAN/SubjectN/`:

```
group,subject,scan,path
101,Subject1,conversation,101/fNIRS/conversation/Subject1
101,Subject2,conversation,101/fNIRS/conversation/Subject2
101,Subject1,rewatch,101/fNIRS/rewatch/Subject1
...
```

Paths are relative to `rawdir` (or absolute); leave `group` empty for single-subject studies. Output goes to
`rawdir/PreProcessedFiles/GROUP/SUBJECT/SCAN/`.

### For all three

**File names inside a scan folder do not matter.** The raw files keep whatever names the recording software gave them (for example
`2026-05-19_002.snirf` or `NIRS.wl1`).

**The recording system is detected from the files.** You can also set it yourself in the Device pop-up or with the `device` option,
which numbers the file types. A folder with a `.nirs` file is read as device 2; a `.snirf` file beside it then supplies the
accelerometer data at their full sampling rate. A `.snirf` file alone is read as device 3. NIRScout / NIRSport1 raw files (`.hdr`,
`.wl1`, `.wl2`) are device 1, which also needs the `*_probeInfo.mat` file. A `digpts.txt` file, if present, is used to write channel MNI
coordinates.

**The folders are checked before anything is processed.** You tell the pipeline how many subjects are in each group and how many scans
each subject has. If a group has the wrong number of subjects, or a subject has the wrong number of scans, it stops and lists every
mismatch, so a misnamed or missing folder is caught at the start rather than halfway through. If the mismatches are expected (for example,
a participant who missed a session), set the `preprocessStudy` option `allowCountMismatch = true` in a script to process what is there
(see [From your own script](#running-the-pipeline)).

### Tools for checking the data (`toolbox/0_checkData/`)

None of these change your raw files, except `folderRename` when you tell it to.

| Tool | What it does | How to use it |
|---|---|---|
| `checkStudy.m` | the usual first step. It lists every scan the pipeline would process, any group or subject that does not match the design, and the trigger check below | open it, fill in the inputs at the top (data folder, prefix, subjects per group, scans per subject, and optionally a spec and a manual-corrections file), and run it section by section |
| `triggerReport` | the trigger check: report, corrections and segmentation sheet | see [Checking triggers](#checking-triggers-and-building-a-segmentation-sheet) |
| `readTriggers` | reads one scan's triggers, whatever the system (used by `triggerReport`) | `T = readTriggers('/path/to/scan_folder', 0)` returns a table of code, label, onset (s) and sample. The second argument is the device code, and 0 means detect it from the files. |
| `folderRename` | adds the prefix to data folders that lack it (`PREFIX_<old name>`); folders only, never files | `folderRename(rawdir, 'IPC', hyperscan, multiscan)` lists what it would rename. Set `hyperscan` to 1 if the folders are grouped (dyads, triads) and 0 otherwise, and `multiscan` to 1 if subjects have several scan folders. Add `true` as a fifth argument to rename. You only need a prefix for the compile step or when the data folder also holds other folders. |
| `countScans` | counts the scans of each subject (used by the compile step and `compileOnly`) | not run directly |

## Checking triggers and building a segmentation sheet

Before preprocessing, run `triggerReport` on the study (or `checkStudy.m`, which runs it with the folder check). It reads every scan's
triggers, checks them against what you expected, and writes
three CSV files (to `rawdir/trigger_check/`, or `derivatives/trigger-check/` for BIDS; raw files are never changed):

| File | Contents |
|---|---|
| `trigger_report.csv` | one row per scan: recording length, number of triggers, codes found, **flags**, details |
| `triggers.csv` | one row per trigger: code, label, time (s), sample, which occurrence of that code it is, and the file it came from |
| `segments.csv` | one row per segment you defined: start and end (s and samples), `ok` or `needs_review` with the reason, and empty `reviewer_ok` / `reviewer_notes` columns for the person who checks it |

The flags are: `no_raw_files` (no recording the pipeline can read in that folder), `no_triggers`, `missing_trigger` and `extra_trigger` (against the expected count), `unexpected_code`, `close_together`
(less than 1 s apart; often a double pulse), `same_sample_triggers`, `after_recording_end`, `files_disagree` (the trigger files of one
recording do not match), `partner_mismatch` (hyperscanning partners whose trigger sequences or timing differ), `inconsistent_across_subjects` (a different number of triggers than
in the other subjects' recordings of the same scan), and `manual_changes`.

```matlab
out = triggerReport(struct('rawdir', '/path/to/data', 'subjectsPerGroup', 2, 'scansPerSubject', 3));   % report only
out = triggerReport(struct('rawdir', '/path/to/data', 'subjectsPerGroup', 2, 'scansPerSubject', 3, ...
                           'spec', 'trigger_spec.csv', 'manual', 'manual_triggers.csv'));      % with expectations and fixes
```

**What you have to give it.** It needs only what it takes to find the scans: the data folder, the subjects per group and the scans per
subject (plus the prefix, if you use one). With nothing else, it reports every scan's triggers and the flags that need no expectations (`no_triggers`,
`close_together`, `same_sample_triggers`, `after_recording_end`, `files_disagree`, `partner_mismatch`, `inconsistent_across_subjects`). Add a spec (described below) to
also check the expected codes and counts and to build `segments.csv`. Add a manual-corrections file (also below) to fix triggers.

**Triggers that differ across subjects.** A recording gets the flag `inconsistent_across_subjects` when it has a different number of
triggers of some code than most recordings of the same scan, and `details` says which code and how many. If no number is shared by more
than half of the recordings, all of them are flagged. Trigger times and order are not compared, because they can differ by design. If the
number of triggers may vary (button presses, for example), give that code an `expected_count` range in the spec, such as `0-50`, and the
spec is used instead. The compile step also compares subjects, without the spec, and prints a warning that lists the ones that differ.

**Scans without triggers** (rest scans, or a recording where the trigger cable was off) are still listed. They get the `no_triggers`
flag and no rows in `triggers.csv`. If they are supposed to have none, add a spec row with a blank code and an `expected_count` of 0
(for example `*rest*,,no triggers,0`). The flag then goes away for those scans, and any trigger that does appear is flagged as extra.
To cut segments from such a scan, add the triggers by hand in the manual-corrections file (for example from the session log).

**The simplest spec.** For a block design with ten 30 s blocks, each starting with trigger code 1:

```
scan,code,label,expected_count,segment,occurrence,offset_s,duration_s
*,1,task block,10,block,,0,30
```

Every scan (`*`) should have ten code-1 triggers, and `segments.csv` gets one 30 s segment per trigger. Without a spec there is no
`segments.csv`, but you can still cut windows from the triggers saved in the outputs (`s` or `events.tsv`; see
[Using the outputs](#using-the-outputs)).

**The spec (`trigger_spec.csv`) in full** says what each scan should contain and how to cut segments. One row per code or segment:

```
scan,code,label,expected_count,segment,occurrence,offset_s,duration_s,end_code,end_occurrence
*conversation*,10,rest_begin,0-1,rest,1,0,180,,
*conversation*,3,beliefs,7,convo_beliefs,4,,,3,5
*conversation*,9,end,0-1,,,,,,
```

- `scan` matches scan names with `*` wildcards (`*task-rest*` for BIDS).
- `expected_count` can be a number or a range (`2-3`).
- A segment starts at the `occurrence`-th trigger with that code (blank = one segment per trigger), plus `offset_s`.
- It ends either after `duration_s`, or at the `end_occurrence`-th trigger with `end_code` (blank = the next one after the start).

In this example the rest period is the 180 s after the rest marker (code 10). The NIRScout records every marker of a block with the same
code, so the conversation runs from the 4th to the 5th code-3 marker.

**Manual corrections (`manual_triggers.csv`)** are how researchers fix triggers by hand, for example from a session log or the video:

```
scan_id,action,code,onset_s,new_onset_s,note
001_Subject2_conversation,add,10,1520.0,,rest start from the session notes
001_Subject1_conversation,remove,1,97.2,,double pulse
```

`add` inserts a missing trigger, `remove` deletes the nearest trigger with that code (within 1 s), and `move` changes a trigger's time. Every
manual change is labelled `manual` in `triggers.csv`, listed in the report, and any segment that depends on it is marked `needs_review`.
To also write a BIDS-style `_events.tsv` per scan, add
`'writeEvents', true` to the `triggerReport` settings (`checkStudy.m` does this already). How the two NIRx systems encode triggers is described in
[Reference](#trigger-encodings-on-the-two-nirx-systems).

**The preprocessing uses the corrected triggers.** When `rawdir/trigger_check/triggers.csv` exists (`derivatives/trigger-check/` for
BIDS), the run uses it in place of the triggers in the raw files, so `s` in the outputs includes your manual additions, removals and moves
and matches `segments.csv`. It prints which source it used, and each output records it in `triggerSource`. A scan added after the trigger
check keeps the triggers from its raw files, with a warning, until you run `triggerReport` again. To use the raw triggers instead,
set the `preprocessStudy` option `triggers` to `'none'` in a script. To use a trigger check saved elsewhere, set `triggers` to the path
of its `triggers.csv`. Run `triggerReport` again whenever you
change the manual corrections.

## Running the pipeline

There are three ways of starting a run, kept from fNIRSpreProcessing: with pop-ups, with a script you fill in, or as a function.
They give the same output. All three call `toolbox/1_design_extract/preprocessStudy.m`, which you can also call directly from your
own script (the fourth option below).

**Option 1: with pop-ups** (`toolbox/runNIRSPreproc.m`, press Run). The pop-ups come in this order:

1. **Study info:** folder prefix (leave blank to use every folder), subjects per group (1 = single subjects, 2 = dyads, ...), scans per
   subject, number of auxiliary inputs (enter 0; accelerometers are found automatically), and the full path of your study's overrides
   file (blank = the defaults in `datasets/defaults.json`; see [Setting up a new study](#setting-up-a-new-study)).
2. **Motion correction:** wavelet is preselected and is the default in `datasets/defaults.json`. The options are listed in the
   `motionCorr` row of the table below.
3. **Short-channel regression:** use the study setting (preselected) / automatic / yes / no (see [Short channels](#short-channels-and-accelerometers)).
4. **Device:** "Detect from the files" (CH recommends this) or the system.
5. **Compile options:** channel-loss check, ID length, compile yes/no, number of scans, z-scored or not, channel rejection level. These
   only matter if you want everything combined into one `.mat`, or a report of the channels lost per subject and scan (nested-folder
   layout only). The channel-loss check works with or without compiling. Leave the defaults (0) to skip both.
6. **Trimming:** usually **No trim** (preselected). Recordings are then processed at full length, and you cut analysis windows
   afterwards. See [Trimming](#trimming) for when trimming helps.
7. **Data folder:** pick the folder that holds all your data.

**Option 2: no pop-ups.** Open `toolbox/helperScripts/manualPreProc.m`, fill in the inputs at the top, and press Run.

**Option 3: as a function.** `functionPreProc(dataprefix, subjectsPerGroup, scansPerSubject, motionCorr, device, numaux, datasetName,
shortChannels)` (the last two are optional), for example `functionPreProc('IPC', 2, 3, 'wavelet', 0, 0)` for dyads with three scans each, wavelet
correction, the device detected from the files and no auxiliary inputs. In fNIRSpreProcessing, the second and third arguments were
hyperscan (0/1) and multiscan (0/1). A call written that old way now stops with a message instead of running.

**From your own script** (needed for a scan list, a different output folder, or reruns):

```matlab
cfg = struct('rawdir', '/path/to/data', 'subjectsPerGroup', 2, 'scansPerSubject', 3, ...
             'datasetName', '/path/to/my_study/fnirs_overrides.json', 'shortChannels', 'auto', ...
             'outputDir', '/path/to/fnirs_out');            % optional: keep outputs out of the data folder
out = preprocessStudy(cfg);                                 % out.scans lists every scan and its status
```

| Option | What it does | Default |
|---|---|---|
| `rawdir` | the folder that holds all the data | required |
| `subjectsPerGroup`, `scansPerSubject` | the design; checked against the folders before anything runs | required |
| `dataprefix` | only folders starting with this are data (nested layout) | `''` (every folder) |
| `scanList` | CSV or table of scans for any other organization | none |
| `device` | 0 detect, 1 NIRScout / NIRSport1, 2 `.nirs`, 3 `.snirf` | 0 |
| `motionCorr` | method name: `'wavelet'` (wavelet filtering), `'tpca'` (targeted PCA), `'baselineVolatility'`, `'spatialPC'` (spatial PC filter; needs a probeInfo file and at least 3 long channels left after screening, with wide head coverage), `'cbsi'`, `'ssrOnly'` (short-channel regression only), `'none'` (no motion-correction step; short-channel and accelerometer regression still run if they are on). The old PCA by channel was removed. Numbers are not accepted (methods are named since 2026-12-07) | the study setting (`motionCorrection.method`, default `'wavelet'`) |
| `shortChannels` | `''` (the study setting) / `'auto'` / `'yes'` / `'no'` | `''` |
| `useAux` | accelerometer regression on (`true`) or off (`false`) | `true` |
| `datasetName` | path of the study's overrides `.json` file to apply (or a folder name in `datasets/`, such as `example_study`) | `''` (the defaults in `datasets/defaults.json`) |
| `paramOverrides` | other settings for this run, e.g. `struct('bandpass', struct('hz', [0.01 0.5]))` | none |
| `outputDir` | where outputs go | inside `rawdir` |
| `overwrite` | redo scans that already have output | `false` |
| `allowCountMismatch` | process even if the folders do not match the design | `false` |
| `folders` | process only these group / subject folders | all |
| `trim`, `trimTimes`, `compInfo` | the trimming options (see [Trimming](#trimming)) and the compile options, kept from fNIRSpreProcessing | no trim, no compile |

**Rerunning.** A scan whose output file already exists is skipped, so a run that stopped can simply be started again and continues where
it left off. To redo scans with different settings, set `overwrite = true`, delete the old output, or (better, so both versions can be
compared) write to a new `outputDir`. Scans with no recognizable raw files are reported as `no data` and checked again on the next run.
If a scan fails, the error is printed, the remaining scans are still processed, and the failed scans are listed at the end. Fix the
problem and run again.

**How long it takes.** Wavelet motion correction is the slowest step. Long recordings take noticeably longer than short ones.

### Trimming

Trimming removes the beginning of a recording before anything else is done. It only cuts the start; the end is never trimmed. You choose
it in the Trimming pop-up, or with the `trim` option in a script. The options are numbered in the order the pop-up lists them:
1 = no trim, 2 = start at the first trigger, 3 = start at the last trigger, 4 = a start frame per scan from a `.mat` file holding
`trimTimes`, and 5 = the same from a spreadsheet (one row per group or subject, one column per scan and subject; read by `trimConvert`).
In options 4 and 5, a start of 0 means "do not trim this scan". An empty cell is an error for that scan, so a forgotten value is not
silently ignored.

**By default, nothing is trimmed.** I (CH) suggest not trimming to your analysis window. Instead, preprocess the full recording and cut
windows afterwards. A filter needs data on both sides of each sample, so filtering works better on continuous data than on cut
segments, especially for high-pass filters (Widmann et al., 2015). Filtering the whole recording keeps the filter's edge effects out of
your windows (`docs/METHOD_NOTES.md`). It also keeps every time on one clock with the raw files, `triggers.csv` and `segments.csv`.

**When trimming helps.** Several steps use the whole recording: the bad-channel screen (QCoD), the wavelet threshold, the PCA methods,
the accelerometer regression and the z-scoring. A long stretch before the task that is unlike the rest
(the cap being adjusted, the participant moving around or talking to the researcher, lights changing, a recording left running for many
minutes before the task) can change how the whole recording is cleaned and scaled. Trimming it off keeps it out of those calculations.
Trimming can also save time when recordings start long before the task.

**If you trim, leave at least 10 s before the first trigger.** Filter start-up effects last at least that long, and possibly
considerably longer (Nastase et al., 2019; `docs/METHOD_NOTES.md`). The edge-handling protocol described in `docs/METHOD_NOTES.md` also
keeps analysis windows at least 10 s from the recording's ends (setting `isc.edgeSec`). Options 2 and 3 cut exactly at a trigger, so
the start-up effects fall on the first seconds of the task. I (CH) recommend option 4 or 5 instead, with a start some time before the first
trigger.

After trimming, `t`, `s` and the output `events.tsv` start at the new first sample, but `triggers.csv` and `segments.csv` are still on
the clock of the raw recording. To cut windows, use `s` or the output `events.tsv`, or subtract the number of trimmed frames from the
frames in `segments.csv`.

**References**

- Nastase SA, Gazzola V, Hasson U, Keysers C (2019). Measuring shared responses across subjects using intersubject correlation. *Social Cognitive and Affective Neuroscience* 14(6):667-685. doi:10.1093/scan/nsz037
- Widmann A, Schröger E, Maess B (2015). Digital filter design for electrophysiological data - a practical approach. *Journal of Neuroscience Methods* 250:34-46. doi:10.1016/j.jneumeth.2014.08.002

## Short channels and accelerometers

**Short channels** (source-detector distance of about 8 mm) measure scalp blood flow rather than brain activity, and can be regressed out
of the long channels (short-separation regression).

**By default the pipeline uses short channels whenever the cap has them** (`"ssr": {"doSSR": "auto"}`), as recommended for fNIRS
studies that record them (Yücel et al., 2021). Caps without short channels are processed without it, and `ssrInfo` says why.

**Check that the short-channel optodes were attached.** The pipeline decides which channels are short from the montage (probe) file
selected in the recording software, not from what was on the cap. If a montage with short channels is selected, the recording contains
data for the short channels even when no short-channel optodes were attached. This happened in one of CH's datasets: the short channels
were not used, and the signals recorded for them were spurious, the result of how the detector that serves the short channels was
handled. Regressing the long channels on signals like these removes something unrelated to the scalp. So when short-channel
regression is on by default (`"auto"`), the run prints a notice after the first scan. The notice lists the short channels the montage
defines and the ones being regressed out, and asks you to confirm the optodes were attached. If they were not, stop the run and set
`"ssr": {"doSSR": false}` in your study's overrides file. Setting `"doSSR": true` records that they were attached, and the notice is
not shown.

At the end of the run, `short_channel_summary.csv` (in the output folder) lists every short channel across scans: the share of scans
in which it passed the channel screen, its median scalp-coupling index (heartbeat), and its median light level relative to the long
channels. If more than half of the short-channel recordings failed the screen, MATLAB warns that the montage may not match the
hardware. Passing the screen does not confirm that a short channel was attached.

The pop-up asks whether to do this:

- **Use the study setting** (the pop-up's default): whatever your study's overrides file says (`ssr.doSSR`). Without an overrides
  file, the default in `datasets/defaults.json` is used, which is automatic. Set it once in the overrides file so every run of the
  study does the same.
- **Automatic**: regress them out when the probe has short channels. Recordings without them are processed without it, and `ssrInfo`
  records why.
- **Yes**: always. A scan with no short channels stops the run, so a probe problem is not missed.
- **No**: never.

In scripts this is `shortChannels = '' | 'auto' | 'yes' | 'no'` (`''` = the study setting, the default everywhere), or `ssr.doSSR`
(`true`, `false` or `"auto"`) in the overrides file. Choosing anything other than the study setting overrides the file for that run
(recorded in `pipelineParamsUsed`).

The pipeline finds short channels in two ways:

- **From the probe geometry:** any channel shorter than 15 mm (`ssr.shortThreshMM`). Files store positions in different units (Aurora
  `.nirs` and `.snirf` files in mm, NIRx probeInfo files in cm, and the SNIRF standard also allows m). So the unit is read from the file
  and checked against the channel lengths. If it is missing or clearly wrong, it is inferred from the channel lengths and a warning is
  shown.
- **From the NIRScout `.hdr` file**, which lists the short detectors (`ShortBundles`, `ShortDetIndex`). Every channel on those detectors
  is treated as short whatever its stored position.

On the recordings this was tested on, both ways find the same channels. Short-separation regression runs only with the
motion-correction methods that work in optical density: `'spatialPC'`, `'wavelet'`, `'ssrOnly'`, `'none'` and `'tpca'`. Wavelet, the
default, is one of them, and `'none'` means no motion-correction step.

**Why short channels are regressed out before the ISC, not inside a model.** Studies that use short channels as regressors (for
example Santosa et al., 2020) do so inside a general linear model (GLM) that estimates task responses, so the model's statistics
account for them. ISC has no GLM: it correlates continuous signals. The equivalent is to regress the short channels out of each long
channel first and compute ISC on the cleaned data, as AnalyzIR's own short-channel prefilter (`ShortDistanceFilter`) does and as
Lanka, Bortfeld & Huppert (2022) recommend for connectivity. The permutation nulls (circular shifts, non-partner pairs) are built from
the same cleaned data as the real pairs, so the prefilter does not bias the test.

**Which short channel each long channel uses.** Each long channel is regressed on its nearest short channel, fitted over the whole
recording after the bandpass. If that nearest short channel is unusable (failed the channel screen, or flat), the long channel uses the
nearest usable short channel instead (`ssr.fallbackToNextShort = true`, the default). This was a judgment call. Against the fallback:
Gagnon et al. (2012) found that a short channel helps less the farther it is from the long channel, with a practical benefit only
within about 1.5 cm, and on a 40-long / 8-short NIRSport2 montage every fallback is more than 15 mm away (median about 70 mm in one of
CH's studies). For it: without a fallback about 6% of long channels keep all of their scalp signal, scalp hemodynamics are
largely shared across the head (short channels correlate 0.69-0.92; Wyser et al., 2020), so a distant short channel still removes the
shared part, and Homer3's nearest-channel option falls back the same way. Set `ssr.fallbackToNextShort` to `false` to leave those
channels uncorrected instead. The short channel each long channel used, and its distance, are saved in `ssrInfo` (`refShort`,
`refDistMM`; `skippedLong` lists any uncorrected channels) and in the `ssr_role` column of the QC report. Check these distances for your
montage: with sparse short channels, most long channels are more than 15 mm from any short channel even when all of them are good.

**Accelerometers and gyroscopes** (NIRSport2) are used automatically whenever the recording has them, to regress motion out of the
signal (`docs/METHOD_NOTES.md`). You do not need to enter them as auxiliary inputs.

- **What is recorded.** Each sensor set is one accelerometer plus one gyroscope (x, y, z, about 100 Hz). Recordings contain one set or
  two (named `_1` and `_2`). In every NIRSport2 recording the pipeline was tested on, the file lists only one device even when two
  sensor sets were recorded, so the files do not say where each set sits (for example, on which part of the cap); check your hardware
  setup for that.
  They are found by channel name (`ACCEL_X_1`, `ACCEL_X`, or the older `accelerometer_1_x`), whatever the Aurora version.
- **One set is usually enough.** If a recording has one set, or the second is stuck, empty or all zero, the regression uses the set that
  works.
- **It runs only with the motion-correction methods that work in optical density:** `'spatialPC'`, `'wavelet'`, `'ssrOnly'`, `'none'`
  and `'tpca'`. Wavelet, the default, is one of them. `'none'` means "no motion-correction step"; both the accelerometer and the short-channel regression still
  run with it unless you turn them off with `useAux = false` and short channels "no". Short-channel regression runs with the same
  options. With `'baselineVolatility'` and `'cbsi'`, both regressions are skipped. `auxInfo` records the reason, and `ssrInfo.method` says
  `ssr_skipped_method`. If short channels
  were set to "yes", MATLAB also warns that the data were not short-channel corrected.
- **I (CH) recommend checking the accelerometer output by hand for every study.** The regression can remove a large share of the signal, and some of it may
  be brain activity when movement is tied to the task (speaking, nodding). Look at `<scan>_qc_aux.csv` and `auxInfo` for each scan and
  plot the sensor channels of scans that stand out (a flat, clipped or pure-noise sensor, two sets that disagree, a much higher
  `medianR2` than the other scans). A connected sensor that records only noise cannot be detected automatically. If in doubt, compare
  results with `useAux = false`.
- **When a recording has both files, the sensor channels are read from the `.snirf` file.** The copy in the `.nirs` file is resampled
  to the optical sampling rate, which smooths brief rotations.

## Using the outputs

Each scan gives two `.mat` files (in `PreProcessedFiles/`, or `derivatives/fnirs-pipeline/` for BIDS with `desc-` names), which differ
only in which channels are set to NaN:

| File | Channels removed | Use |
|---|---|---|
| `_preprocessed` | none | to look at everything |
| `_preprocessed_nonoisych` | noisy channels (saturation, QCoD) | **usually the one to analyze** |

Output made before 2026-12-02 also has a third file, `_preprocessed_nouncertainch`. It came from a second channel check, inherited
from Shannon Burns's code, that ran after motion correction and filtering. The check smoothed over jumps larger than 3 SD within 1 s and
marked a channel "uncertain" if its HbO then correlated less than about 0.92 with the original; uncertain channels were removed in this
third file. The check was removed for two reasons. First, it was redundant: in CH's conversation data (220 scans, two bands), every
channel it flagged had already been removed by the noisy-channel screen, so `_nouncertainch` and `_nonoisych` always contained the same
channels. Jumps that large within 1 s are rare once the signal has been low-pass filtered at 0.15-0.2 Hz. Second, it has no published
precedent: Burns's code does not explain its threshold, and Homer2 and Homer3 have no channel-level check after correction. The compile
step picks files by name, so an old `_nouncertainch` file in a folder is ignored.

```matlab
L = load('IPC_01_IPC_01_A_rest_preprocessed_nonoisych.mat');
X = L.z_oxy;                                      % time x channels, z-scored HbO; L.oxy is not z-scored
long = L.qcReport.channels.type == "long";        % short channels are still in the columns: drop them for analysis
X = X(:, long);                                   % columns that are all NaN are removed channels
```

Variables in every file:

| Variable | Contents |
|---|---|
| `oxy`, `deoxy`, `totaloxy` | HbO, HbR and HbT, time x channel, in the channel order of `SD.MeasList` |
| `z_oxy`, `z_deoxy`, `z_totaloxy` | the same, z-scored |
| `t` | time in seconds from the recording start |
| `s` | triggers, samples x trigger codes; for `.snirf` files, one column per code, in order of first appearance |
| `samprate` | sampling rate |
| `SD` | the probe (sources, detectors and channels) |
| `aux` | accelerometer / gyroscope data on the same time grid, samples x 4 x 3 |
| `ssrInfo`, `auxInfo` | what the short-channel and accelerometer regressions did, or why they were skipped |
| `motionFlags` | flagged motion windows, for quality control only |
| `qcReport` | per-channel quality |
| `pipelineParamsUsed` | every setting and the code version |
| `events` | the triggers in `s`, one row each |
| `triggerSource` | where the triggers came from: the raw files, or the corrected `triggers.csv` |
| `triggerColumns` | the trigger code and label of each column of `s` (`code` is NaN when the trigger has a name instead of a number) |

Next to them the run writes these files:

- `<scan>_qc_channels.csv`: one row per channel, with its distance, short or long, QCoD and scalp coupling index.
- `<scan>_qc_aux.csv`: one row per sensor channel, saying whether it is present, flat, clipped or noisy.
- `<scan>_qc_summary.csv`: the scan's quality summary.
- `<scan>_events.tsv` (for BIDS, `_desc-preprocessed_events.tsv`): the triggers in `s` as a BIDS events file, with the onset in seconds
  from the first sample of the output, the trial type and the code.
- `channel_mnicoords.csv`, when a `digpts.txt` file was found.

`compileQCReports(outputFolder, 'qc_all.csv')` combines the summaries of every scan into one table. In it, look for scans with many bad
channels, sensors that are flat or clipped, or an unusually large `aux_median_R2`.

**Cutting analysis windows from `segments.csv`.** The pipeline has already filtered the whole recording, so you can now cut the
windows from the outputs. Without trimming, `start_frame` and
`end_frame` in `segments.csv` index the rows of the output arrays directly (both count from the recording start, sample 1):

```matlab
S = readtable('trigger_check/segments.csv', 'TextType', 'string');
S = S(S.status == "ok" | S.reviewer_ok == "1", :);              % reviewed segments
k = find(S.scan_id == "IPC_01_IPC_01_A_rest" & S.segment == "rest", 1);
w = L.z_oxy(S.start_frame(k):S.end_frame(k), long);
```

Keep windows at least 10 s away from the recording's start and end, where the filter's start-up artifact is (`docs/METHOD_NOTES.md`).

### Which signal to analyze

- **The file:** `_preprocessed_nonoisych` (noisy channels already set to NaN).
- **HbO or HbR:** analyze HbO as the main signal and report HbR as well. Best-practice guidance for fNIRS papers asks for both
  (Yücel et al., 2021).
- **Correlations (ISC, synchrony, functional connectivity):** use `z_oxy` / `z_deoxy`. Z-scoring is a per-channel rescaling, so it does
  not change a correlation, but it puts channels and people on the same scale when you average or plot them.
- **A GLM (task activation, betas):** use `oxy` / `deoxy` (concentration changes, not z-scored), so effects are in concentration units, and
  read the GLM notes in [Choosing a bandpass](#choosing-a-bandpass).
- **Always drop the short channels** (`qcReport.channels.type == "short"`): they measure the scalp, not the brain.

### Removed channels and ROIs

Removed channels are NaN in the `_nonoisych` file, so analyses skip them. No whole scan is excluded for losing channels, and most scans lose few. What to check is how losses affect the regions of interest you analyze:

- **If you average channels into an ROI, consider whether all of its channels are available.** When an ROI is the average of two channels and one was removed, that scan's value comes from one channel, so it covers a smaller area and is noisier than the same ROI in other scans. Decide before you look at results whether to keep such scans, and report how many there were.
- **An ROI with no channels left has no value for that scan.** It is missing for that ROI only.
- **Look at unusual scans.** In the table from `compileQCReports`, an unusually high `motion_fraction` (share of the scan flagged as motion) or `aux_median_R2` (share of the signal the accelerometers explained) marks a scan to inspect with `plotCheck` or `practiceProcess`.

```matlab
L = load(f);                                                   % one _preprocessed_nonoisych.mat
roi = [28 30];                                                 % the channels you average into this ROI
nAvailable = sum(~all(isnan(L.z_oxy(:, roi)), 1));             % how many of them are left
roiSignal = mean(L.z_oxy(:, roi), 2, 'omitnan');               % the ROI's average over the channels that are left
```

### What to do next

Load every scan, drop the short channels, cut your windows, then run your analysis:

```matlab
F = dir(fullfile('/path/to/data/PreProcessedFiles', '**', '*_preprocessed_nonoisych.mat'));
for k = 1:numel(F)
    L = load(fullfile(F(k).folder, F(k).name));
    long = L.qcReport.channels.type == "long";
    X{k} = L.z_oxy(:, long);                                    % time x long channels
    E{k} = L.events;                                            % triggers: onset (s from the first sample), trial_type, value
end
```

Windows can be cut from `segments.csv` (above) or from `events`: the sample of an event is `round(onset * samprate) + 1`.

**Combining everything into one file.** The compile step kept from fNIRSpreProcessing (nested-folder layout only; turned on in the
Compile options pop-up) writes `oxy3D` and `deoxy3D`, with one entry per scan. Each entry holds every subject's data, time, triggers,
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

### Sensitivity analysis: motion censoring

This is optional and not part of the default analysis. I (CH) am not aware of an established standard for censoring motion in fNIRS
inter-subject correlation, so it is set up as a check of whether a result depends on moments flagged as motion, reported next to the
uncensored result.

## Setting up a new study

You don't need to edit anything in this repo. Make a small `.json` file in your study's own folder or repo (for example
`my_study/fnirs_overrides.json`) that lists only the settings that differ from `datasets/defaults.json`, with the same nesting. Then tell the
pipeline where it is by entering its full path in the Study info pop-up, or as the `datasetName` input in `manualPreProc.m`,
`functionPreProc` or `preprocessStudy`. When you load the settings yourself, pass the path to `pipelineParams` (see
[How settings work](#how-settings-work)). `datasets/example_study/overrides.json` is a template:

```json
{
  "note": "My study: NIRSport2 cap with 8 short channels.",
  "ssr": { "doSSR": "auto" }
}
```

To change another setting, add it with the same nesting as `defaults.json`, and say why in the note. For example, a different band:
`"bandpass": { "hz": [0.01, 0.2] }` (read [Choosing a bandpass](#choosing-a-bandpass) first; the default keeps results comparable with fNIRSpreProcessing outputs).

Keys called `note` are ignored, so use them to say why each change was made. A file containing only `{ }` means "use the defaults in
`datasets/defaults.json`". Every other setting name must exist in `defaults.json`. If it does not, for example because it is misspelled,
the pipeline stops with an error that names it, rather than silently ignoring the setting. I (CH) recommend keeping the file under version
control with your study's code. The path of the file and the settings it produced are saved in every output
(`pipelineParamsUsed.provenance.files`).

To see every setting you can change, open `datasets/defaults.json`. `docs/PARAMETERS.md` says where each value comes from.

### How settings work

In fNIRSpreProcessing, settings such as the bandpass cutoffs and the bad-channel thresholds were typed into the scripts themselves, so
changing one meant finding every copy. Here every setting lives in `datasets/defaults.json`. Each study can change a few of them in
its own overrides file, kept in the study's own repo, and no function in `toolbox/` has a value of its own. The code reads the settings
with

```matlab
P = pipelineParams();                                         % the defaults in datasets/defaults.json
P = pipelineParams('/path/to/my_study/fnirs_overrides.json');  % defaults + that study's overrides
```

Every output `.mat` saves the full set of settings it was made with (`pipelineParamsUsed`), together with the git commit of the code
and whether the code had uncommitted changes. To check how a file was processed, load it and look at `pipelineParamsUsed`.

To try a different setting for one run, without editing any file, pass an override:

```matlab
P = pipelineParams('/path/to/my_study/fnirs_overrides.json', struct('bandpass', struct('hz', [0.005 0.15])));
```

or, for a cluster job, set an environment variable before starting MATLAB:

```bash
export FNIRS_PARAM_OVERRIDES='{"bandpass":{"hz":[0.005,0.15]}}'
```

The override is saved in the output too.

## Conversation studies

Talking changes the signal in ways that quiet tasks do not, so a few choices deserve attention when the data are conversations.

**Band.** Breathing follows the turns of a conversation (McFarland, 2001), and partners' breathing can line up around turn-taking
(Rochet-Capellan & Fuchs, 2014). I (CH) suggest the 0.005-0.15 Hz band for conversation studies, especially without short channels: its
low-pass sits below typical breathing rates (it is the band of the Leong lab's fNIRS ISC pipeline; Lyu et al., 2024). In CH's
conversation data the full bands gave similar partner effects, and the 0.15-0.2 Hz range that separates them carried little power and no
partner synchrony, so the choice matters less than it might seem. See [Choosing a bandpass](#choosing-a-bandpass).

**Breathing and CO2.** Speaking raises ventilation (Hoit & Lohmeier, 2000), which lowers CO2 in the blood and with it cerebral blood
flow, a change fNIRS can mistake for brain activity (Scholkmann et al., 2013). That change unfolds over tens of seconds, inside any band,
and it follows who is talking when. Short-channel regression removes part of it; the rest is a reason to control for speech in analyses
of moments in a conversation.

**Motion while talking.** People move more while they talk, so more samples are flagged as motion during talking than during listening
or video viewing. Wavelet correction handles most of it. Robust weighting of the correlation (`isc.robust`) made no difference in CH's
talking data, so it is off by default. Excluding flagged samples is better kept as a sensitivity analysis than used to drop
whole channels.

**Short channels.** Regress them out when the cap has them (`ssr.doSSR = "auto"`), and check how far each long channel is from the
short channel it uses (`ssrInfo.refDistMM`, QC report). With a sparse short-channel montage most long channels are far from any short
channel; see [Short channels and accelerometers](#short-channels-and-accelerometers).

**What counts as synchrony between partners.** Compare partners with non-partner pairs (one person from each of two different dyads,
same task segment). Part of the synchrony between partners comes from the shared task timeline, not the interaction, and the slowest
frequencies (below about 0.01 Hz) carry most of that shared part.

## Choosing a bandpass

The bandpass removes slow drift (high-pass cutoff) and fast physiological noise such as heartbeat (low-pass cutoff). The sources reviewed
here do not agree on one band for fNIRS. A review of 110 fNIRS papers found many different bands in use. The most common band-pass was
0.01-0.5 Hz, used by 18.4% of papers (Pinti et al., 2019). Best-practice guidance asks that whatever band is used be reported with its filter type,
order and cutoffs, rather than prescribing one (Yücel et al., 2021). For hyperscanning, the band of interest is usually chosen
arbitrarily (Zhou et al., 2026).

**The default, 0.008-0.2 Hz, is inherited, not a recommendation.** It is the band fNIRSpreProcessing has always used. I (CH) kept it as
the default so that new results stay comparable with results from that pipeline. The fNIRSpreProcessing code does not say where the
band came from. It is a reasonable choice for slow, shared signals. It keeps fluctuations with periods from about 5 s to about
2 minutes, removes the heartbeat (~1.3 Hz) completely, and removes breathing (~0.25 Hz) partly (Pinti et al., 2019).

**Alternatives actively used by other labs:**

| Band | Used by | Trade-offs |
|---|---|---|
| 0.01-0.5 Hz | The most common band in Pinti et al.'s (2019) review; the fNIRS pipeline of the [Social Connection Lab](https://www.socolab.org/) (SoCo Lab, University of Southern California); the fNIRS ISC study of Somech et al. (2022) | Keeps faster activity, and is closer to GLM guidance that the low-pass be "typically 0.5 Hz or higher" (Yücel et al., 2021). Lets more breathing-related signal through. |
| 0.005-0.15 Hz | The fNIRS pipeline of the [Computational Affective and Social Neuroscience Laboratory](https://mcnlab.uchicago.edu) (PI: YC Leong, University of Chicago), for example Lyu et al. (2024) | Keeps slower fluctuations (periods up to about 3 minutes), which matters if a stimulus drives changes that slow. Its low-pass sits below typical breathing rates (about 0.2-0.3 Hz), so it removes more respiratory signal than the default. **I (CH) suggest this band for conversation studies, especially without short-separation channels.** Breathing in conversation follows speaking turns, and partners' breathing can line up around turn changes (McFarland, 2001; Rochet-Capellan & Fuchs, 2014). Respiratory signal that gets through the filter could therefore look like neural synchrony. Its filter start-up artifact lasts longest of the three. |

Points that apply to any band:

- **The high-pass must stay below the slowest signal you care about.** A cutoff of 0.01 Hz removes trends slower than about 100 s, so
  activity sustained for longer than that needs a lower cutoff, or it is attenuated and can be missed (Pinti et al., 2019;
  Yücel et al., 2021).
- **Mayer waves (~0.1 Hz) fall inside every band above** and cannot be removed by filtering. Short-separation regression is the tool for
  that kind of systemic signal (Yücel et al., 2021). Zhou et al. (2026) set the upper edge near 0.1 Hz partly for this reason.
- **Filter the whole recording, then cut analysis windows**, and keep windows away from the recording's start and end. A filter's
  start-up artifact lasts tens of seconds, longer for lower high-pass cutoffs (`docs/METHOD_NOTES.md`).
- **For a GLM**, the low-pass is usually higher (Yücel et al., 2021), and slow drift and serially correlated noise are better
  modeled in the regression than removed by filtering (Huppert, 2016; Barker et al., 2013).
- **You can check a band on your own data.** Zhou et al. (2026) propose comparing synchrony in regular channels with synchrony in short
  channels across frequencies, and treating bands where regular channels exceed short ones as neural.
  `toolbox/5_qualityControl/iscBandDiagnostic.m` implements this comparison. Choosing the band and testing on the same data is
  circular, so confirm on held-out data.
- **Report a sensitivity analysis** with at least one alternative band.

To use another band for a run, pass it as an override (see [How settings work](#how-settings-work)), for example
`FNIRS_PARAM_OVERRIDES='{"bandpass":{"hz":[0.01,0.5]}}'`. The band is saved in every output file (`pipelineParamsUsed.bandpass.hz`).

**References**

- Luke R, et al. (2025). NIRS-BIDS: Brain Imaging Data Structure extended to near-infrared spectroscopy. *Scientific Data*. doi:10.1038/s41597-024-04136-9 (data organization)
- Barker JW, Aarabi A, Huppert TJ (2013). Autoregressive model based algorithm for correcting motion and serially correlated errors in fNIRS. *Biomedical Optics Express* 4(8):1366-1379. doi:10.1364/BOE.4.001366
- Huppert TJ (2016). Commentary on the statistical properties of noise and its implication on general linear models in functional near-infrared spectroscopy. *Neurophotonics* 3(1):010401. doi:10.1117/1.NPh.3.1.010401
- Lyu Y, Su Z, Neumann D, Meidenbauer KL, Leong YC (2024). Hostile attribution bias shapes neural synchrony in the left ventromedial prefrontal cortex during ambiguous social narratives. *Journal of Neuroscience* 44(9):e1252232024. doi:10.1523/JNEUROSCI.1252-23.2024
- McFarland DH (2001). Respiratory markers of conversational interaction. *Journal of Speech, Language, and Hearing Research* 44(1):128-143. doi:10.1044/1092-4388(2001/012)
- Pinti P, et al. (2019). Current status and issues regarding pre-processing of fNIRS neuroimaging data: an investigation of diverse signal filtering methods within a general linear model framework. *Frontiers in Human Neuroscience* 12:505. doi:10.3389/fnhum.2018.00505
- Rochet-Capellan A, Fuchs S (2014). Take a breath and take the turn: how breathing meets turns in spontaneous dialogue. *Philosophical Transactions of the Royal Society B* 369(1658):20130399. doi:10.1098/rstb.2013.0399
- Somech N, et al. (2022). Functional near-infrared spectroscopy imaging of the prefrontal cortex during a naturalistic comedy movie. *Frontiers in Neuroscience* 16:913540. doi:10.3389/fnins.2022.913540
- Yücel MA, et al. (2021). Best practices for fNIRS publications. *Neurophotonics* 8(1):012101. doi:10.1117/1.NPh.8.1.012101
- Zhou X, Ng FFY, Wong PCM (2026). Addressing arbitrary choices of frequency band of interest in fNIRS hyperscanning. *Scientific Reports* 16:19400. doi:10.1038/s41598-026-50540-z

## Reporting the preprocessing in a paper

`pipelineParamsUsed` in any output file has every value. A paragraph for the default settings, to adapt (bracketed parts depend on your
data and settings):

> fNIRS data were preprocessed in MATLAB with the fnirs-pipeline toolbox (commit [hash], adapted from fNIRSpreProcessing and
> Homer2; Huppert et al., 2009). Channels with saturation lasting 2 s or more, or with a spectral quality index (quartile coefficient of
> dispersion) below 0.6 − 0.03 × sampling rate, were excluded; shorter gaps were interpolated. Light intensity was converted to optical
> density, and motion artifacts were corrected with wavelet filtering (Daubechies 2 wavelet, coefficients beyond 1.5 × the interquartile
> range removed; Molavi & Dumont, 2012). Data were band-pass filtered at 0.008-0.2 Hz (zero-phase Butterworth; 5th-order high-pass,
> 3rd-order low-pass). [Motion measured by the accelerometers and gyroscopes was regressed out: each sensor channel and its motion energy,
> band-passed like the optical data, were reduced to at most 8 principal components (95% of variance).] [Each long channel was regressed
> on its nearest short-separation channel (< 15 mm) over the whole band-passed recording (Saager & Berger, 2005; Gagnon et al., 2012); long
> channels whose nearest short channel failed the channel screen used the nearest usable short channel.] Optical density
> was converted to oxy- and deoxyhemoglobin with the modified Beer-Lambert law (Delpy et al., 1988; partial pathlength factor 6;
> extinction coefficients from Prahl's compilation of Gratzer and Kollias) and z-scored over the whole recording. [Analysis windows were cut after filtering, at least 10 s from the
> recording edges.]

Full references are in `docs/PARAMETERS.md`. Report any setting you changed.

Two errors appear in published methods sections that describe this bad-channel screen, so check your wording against the code:

- **Direction of the QCoD rule.** A channel is excluded when its QCoD falls **below** the threshold (a low value means a noise-like
  spectrum). Several methods sections say channels were removed when QCoD "exceeded" the cutoff, which is the opposite of what the code
  does.
- **The 2-second clause.** "2 s or more" belongs to the saturation check (a run of saturated or missing samples that long). The QCoD
  screen has no duration: it is computed once over the whole recording. Some methods sections attach the 2 s to the QCoD criterion.

## Troubleshooting

| Message or symptom | What it means and what to do |
|---|---|
| `The folders do not match the design you specified` | A group has the wrong number of subjects, or a subject has the wrong number of scans. The message lists each one. Often a false start left an extra scan folder; delete or move it. If the difference is real (a missed session), set the `preprocessStudy` option `allowCountMismatch = true` in a script. |
| `No scans found` | Wrong data folder, or the prefix does not match the folder names (leave it blank to use every folder). |
| Scans reported as `exists` | Output from an earlier run is already there, so the scan was skipped; see **Rerunning** in [Running the pipeline](#running-the-pipeline). |
| Scans reported as `no data` | No raw files the pipeline recognizes in that folder (or the wrong device was chosen; use "Detect from the files"). |
| `Scan ... does not contain a probeInfo object` | NIRScout / NIRSport1 data need the `*_probeInfo.mat` file in the scan folder. |
| `number of data channels in hdr file does not match ... probeInfo` | The probeInfo file belongs to a different montage; copy the right one (from a scan recorded with the same cap) into the folder. |
| `SSR requested but no channels shorter than 15 mm` | Short-channel regression was set to "yes", but the probe has no short channels. Use "automatic" or "no". |
| A scan's status says `Recording too short` | The recording, after any trimming, is shorter than one cycle of the high-pass cutoff (125 s at 0.008 Hz), so the filter cannot work on it. Check that the file holds the full session. The rest of the run carries on. |
| MATLAB exits with `Xvfb was unable to start` on a cluster node | MATLAB could not open a figure because the node lacks its display libraries. Preprocessing itself draws no figures. Run the plotting scripts (`plotCheck`, `practiceProcess`) on your own computer or a graphical login, and set the environment variable `FNIRS_TEST_NO_FIGURES=1` to run `test_smoke` without them. |
| Very slow, or files not found, on Box | Files are only in the cloud: make the folder available offline or copy it. |
| Results differ from Homer3 | This is expected, mainly because of the extinction-coefficient table ([Requirements in detail](#requirements-in-detail); `docs/HOMER_COMPARISON.md`). Also make sure Homer2/3 are not ahead of this toolbox on the MATLAB path. |
| Compile fails on scan names | Avoid scan folder names like `scan_1`, `scan_2` (use `scan1`, `scan2`); fNIRSpreProcessing had the same rule. |
| `pipelineParamsUsed` has no git commit | You ran a downloaded copy without git history. Clone the repo with git if you need the commit recorded. |

## Helper scripts

`helperScripts/practiceProcess.m` is for learning. It preprocesses one scan with the same code as a full run, into a temporary folder.
It then shows which channels were removed and why, whether short-channel and accelerometer regression ran, how much of the scan was flagged
as motion, and the signal before and after the correction steps. Set the scan folder (or leave it blank to choose one) and run it section
by section. To use your corrected triggers, set `triggersFile` to the path of
the `triggers.csv` from the trigger check, and `scanId` to the scan's `scan_id` in `trigger_report.csv`.

The helper scripts kept from fNIRSpreProcessing still work: `5_qualityControl/testQCoD.m` (see which channels the QCoD screen marks bad, with their spectra),
`channelLossOnly.m`, `compileOnly.m` and `mniTableMaker.m`. Their descriptions are in the [fNIRSpreProcessing README](https://github.com/abinnquist/fNIRSpreProcessing).
`channelLossOnly.m` writes `QAreport_allsubj_channelskept.csv` (channels kept per subject and scan) and `QAreport_allch_channelskept.csv`
(how many subjects kept each channel). The channel-loss check in the Compile options pop-up counts the channels *removed* instead, in
`QAreport_allsubj_cleanchannels.csv` and `QAreport_allchans_cleanchannels.csv` (`_allchannels` when all channels are compiled).

## Glossary

| Term | Meaning |
|---|---|
| OD (optical density) | Light intensity converted to a log scale relative to the channel's mean; the space most corrections work in |
| HbO, HbR, HbT (`oxy`, `deoxy`, `totaloxy`) | Oxy-, deoxy- and total hemoglobin concentration changes |
| QCoD | Quartile coefficient of dispersion of a channel's spectrum; low values mean noise-like signal, and the channel is marked noisy |
| Saturation | The detector received too much light; long runs mark the channel noisy |
| Uncertain channel | A channel with large residual jumps after correction; this second check was removed on 2026-12-02 (see [Using the outputs](#using-the-outputs)), and only older output has `_nouncertainch` files |
| Wavelet correction | Motion correction that removes outlying wavelet coefficients (db2 wavelet, 1.5 × IQR) |
| Short channel, SSR | A channel ~8 mm long that measures mostly scalp; short-separation regression removes its signal from the long channels |
| aux | Auxiliary channels; here the accelerometer and gyroscope |
| `motionCorr` | Name of the motion-correction method (table in [Running the pipeline](#running-the-pipeline)) |
| ISC | Inter-subject correlation: how similar subjects' signals are over the same stimulus |
| Group, subject, scan | Group = dyad / triad recorded together (1 person for single-subject studies); scan = one recording |
| Prefix | Text all data folders start with, so other folders are ignored (optional) |
| BIDS, `sub-`, `ses-`, `task-`, `run-`, `desc-` | The standard data organization; the parts of a BIDS file name: subject, session, task, run, and (for outputs) a description |
| Derivatives | The BIDS folder for processed data |
| Trigger, segment | A marker sent during the recording; a stretch of the recording to analyze, defined from triggers |
| Source, detector, optode, channel | Sources emit light, detectors receive it (both are optodes); a channel is one source-detector pair |
| Long channel | A regular channel (about 3 cm), deep enough to reach the cortex |
| Z-score | Rescaling a signal to mean 0 and standard deviation 1 |
| GLM | General linear model: regression of the signal on the task design, giving a beta (effect size) per condition |
| IQR | Interquartile range: the spread of the middle half of the values |
| Mayer waves | Slow blood-pressure oscillations at about 0.1 Hz that appear in every channel |
| Systemic signal | Changes in blood flow from the body as a whole (heartbeat, breathing, blood pressure) rather than from brain activity |
| Modified Beer-Lambert law | The formula that converts changes in optical density into changes in HbO and HbR |
| Extinction coefficient | How strongly HbO or HbR absorbs light at a given wavelength; used in the conversion |
| PPF (partial pathlength factor) | How much longer than the source-detector distance the light's path through the head is; used in the conversion (6 here) |
| SCI (scalp coupling index) | How clearly the heartbeat shows in a channel; a check that the optode touches the skin |
| ROI | Region of interest: the channels you analyze together |
| LSL | Lab Streaming Layer: software that sends task markers to the recording |

## Reference

This part is for experts and for anyone maintaining the code.

### Requirements in detail

**MATLAB toolboxes.** Signal Processing, Statistics and Machine Learning, and Wavelet. `tests/check_dependencies.m` lists what each function uses.

**Homer2 and Homer3 are not required.** The Homer2 functions the pipeline uses are included in `toolbox/` (conversion to optical
density and to concentration, bandpass, motion detection, wavelet / PCA / CBSI motion correction, short-separation regression, the
extinction-coefficient table), together with `inpaint_nans` (John D'Errico) and the wavelet file `db2.mat`. A script that lists every
function the toolbox calls found none that is missing, so no separate Homer2 installation is needed. Homer3 used to be required
for `.snirf` files. Since 2026-10-29, `.snirf` files are read directly with MATLAB's own HDF5 functions, so Homer3 is not needed
either. If you do have Homer2 or Homer3 on your MATLAB path, put this toolbox **after** them or leave them off. Homer3 has files with
the same names (for example `GetExtinctions.m`), and whichever copy comes first on the path is the one MATLAB runs.

**Results will not exactly match Homer3.** One difference matters: this toolbox converts to HbO/HbR with a different default
extinction-coefficient table than Homer3 (Gratzer / Kollias, from Prahl's compilation, rather than Wray et al., 1988). At 760/850 nm the
conversion weights differ by 2-5%, so results won't exactly match Homer3's. I (CH) kept this table because fNIRSpreProcessing has always
used it. The other differences, step by step, are in `docs/HOMER_COMPARISON.md`.

#### Recordings the pipeline was tested on

| System | Software | Recordings | What was checked |
|---|---|---|---|
| NIRx NIRSport2 | Aurora 2023.9.3, 2023.9.6, 2025.2.3, 2025.2.4 | One and two sensor sets, accelerometer on and off | `.snirf` reader vs the `.nirs` file Aurora wrote beside it (data, time, channel order, triggers), short channels, accelerometers, triggers (`.snirf`, `_lsl.tri`), BIDS layout |
| NIRx NIRScoutX 64x32 | NIRStar 15.3 | With and without short channels | short detectors from the `.hdr` vs the probe geometry, triggers (`.evt` digital-input bits vs `.hdr` Events), segments from marker order, a full run from raw files to outputs |

These checks used recordings from CH's own studies, which are not part of this repo. The tests included here run on synthetic data.


### Trigger encodings on the two NIRx systems

| System | Where the triggers are | Encoding |
|---|---|---|
| NIRScout / NIRSport1 (NIRStar) | `.evt` (sample + digital-input lines DI1-DI8) and `.hdr` `[Markers] Events` (time, code, sample) | The code is the binary number on the input lines (DI1 = 1, DI2 = 2, DI3 = 4, DI4 = 8), so NIRScout codes are 1-15. Larger or combined meanings are sent as several pulses or by marker order; use `occurrence` in the spec. Both files are read and compared. |
| NIRSport2 (Aurora) | `.snirf` (one stim group per value), `_lsl.tri` (clock time; sample; value), `.nirs` (one column per value) | Integer values from LSL or the trigger port. The `.snirf` is used and compared with the `.tri`. A `.nirs` file alone does not store the values, so codes are then the column numbers. |

### Aurora versions

Aurora 2025.2 `.snirf` files store intensities 1000 times larger than the `.nirs` file
from the same recording (in 2023.9 they are equal). This does not change any result, because optical density divides each channel by its
mean and no step uses absolute intensity; only the mean intensity in the quality report reflects it.

### Removed scripts

These fNIRSpreProcessing scripts were removed on 2026-10-30. `prePREprocessing.m` was replaced by `checkStudy.m`. `triggerCheck.m`,
`triggerChangeManual.m` and `triggerDuplicate.m` were replaced by `triggerReport`, which reports the triggers of every scan.
Corrections, including copying a trigger that a partner's file has, now go in the manual-corrections file instead of being written
into the raw files. `reOrganizeFolders.m` was removed because a scan list (layout 3 in [Data organization](#data-organization)) handles
any folder organization without moving data. Also removed: `reduceMagChans.m`, which divided unusually large channels by a fixed factor, and `postReduction.m`, its comparison script.

### Parameters and their sources

Every setting and option is listed in **`docs/PARAMETERS.md`** with its value, what it does, the papers that describe the method or use a
comparable value, and where the value in this toolbox comes from. The 41 references were checked against Crossref, PubMed or the
publisher. In short:

- **Published methods:** wavelet motion correction (Molavi & Dumont, 2012), CBSI (Cui, Bray & Reiss, 2010), targeted PCA (Yücel et al.,
  2014), spatial PC filter (Zhang, Noah & Hirsch, 2016), short-separation regression (Saager & Berger, 2005; Gagnon et al., 2012), the
  modified Beer-Lambert law (Delpy et al., 1988), the scalp coupling index and its 0.8 threshold (Pollonini et al., 2014; Hernandez &
  Pollonini, 2020), and the ISC statistic with a circular-shift null (Nastase et al., 2019).
- **Homer defaults:** wavelet IQR 1.5 and the 15 mm short-channel cutoff (for comparison, Brigadoi & Cooper, 2015, give 8.4 mm as the
  optimal short-channel distance).
- **Inherited from the earlier pipelines** (Burns's preprocessingfNIRS and fNIRSpreProcessing): the QCoD bad-channel screen and its
  threshold, the 2 s saturation rule, the motion thresholds 5 / 2 / 1 s / 1 s (standard deviations / optical-density units / time window / mask; for comparison, Cooper et al., 2012, used 20 / 0.5 / 0.5 / 2 and
  Brigadoi et al., 2014, used 50 / 0.4 / 1 / 1), the 0.008-0.2 Hz band and filter orders, the partial pathlength factor [6 6] (consistent
  with adult values of about 6; Duncan et al., 1996), z-scoring, and baseline-volatility motion correction. The "uncertain channel" check was also inherited; it was removed on 2026-12-02.
- **This toolbox's own choices** (reasons in `docs/METHOD_NOTES.md`): the accelerometer regression design, the edge-handling protocol, and
  the ISC permutation count.

Report the values you used; `pipelineParamsUsed` in each output file has all of them.

### What changed from fNIRSpreProcessing

I (CH) kept fNIRSpreProcessing's setting for every parameter unless a bug, a measurement, or a published source justified a change.

**Unchanged.** The default bandpass is the same in both repos: **0.008-0.2 Hz**, zero-phase Butterworth, 5th-order high-pass and
3rd-order low-pass. Motion correction is still wavelet (db2, IQR 1.5) by default. The bad-channel screen is the same (saturation of 2 s or more;
QCoD threshold 0.6 - 0.03 x sampling rate). Also unchanged: Hb conversion with partial pathlength factors [6 6], z-scoring of the whole
recording, the 15 mm short-channel distance, the motion-detection thresholds (5 / 2 / 1 s / 1 s), and the first two output files (the third was removed on 2026-12-02; see below).
With the same settings, this repo reproduced data that fNIRSpreProcessing had processed exactly (maximum difference 0). A later check
on MATLAB R2026a compared new output with output made earlier by older commits of this code. The two were not byte-identical. The
largest difference was 1.5e-04 across three sample datasets, including z-scored values, and no channel changed between kept and
removed. That check does not separate the MATLAB version from the code.

**Bugs fixed.**

| Problem in the old code | Now |
|---|---|
| Short-channel regression did nothing: `hmrSSR` was called with its default "task" mode and no stimulus onsets, so it returned the data unchanged. Data preprocessed with short-channel regression before 2026-10-17 was not actually corrected. | Short-channel regression runs over the whole recording, using each long channel's nearest short channel. |
| Short channels already flagged as bad were still used as regressors. | Bad short channels are skipped; if none is usable, the regression is skipped and the reason is recorded in `ssrInfo`. |
| `removeBadChannels` looped over both wavelengths as if they were separate channels, so a gap in the second wavelength could flag the wrong channel. Another copy crashed on any missing value. | It loops over channels and checks both wavelengths. Results are identical on data without gaps. |
| Exact-zero light intensity (a detector dropout) became infinite optical density and crashed the wavelet step. | Exact zeros are treated as missing, like saturation. Small negative readings, which are normal noise in some files, are left alone. |
| NIRScout raw triggers ignored the marker code, so every column of `s` held every trigger and `events.tsv` had duplicate rows. Output from multi-code NIRScout recordings has the wrong `s`; recordings with one code, and corrected triggers from `triggerReport`, were not affected. | Each code has its own column, and `events.tsv` gives the code. |
| Probe positions in meters gave all-NaN output, and cm positions with no stated unit gave HbO and HbR 10 times too large. | Conversion uses the same unit check as short-channel detection. |
| A flat (constant-intensity) channel passed the QCoD screen, and a flat short channel then turned long channels into NaN. | Flat channels fail the screen and are never regressed on. |
| All-zero probe positions, or the spatial PC filter with fewer than 3 long channels left, finished as `processed` with unusable output. | A clear error; the scan is listed as failed at the end of the run. |
| A corrected trigger outside the recording landed on the first or last sample. | Skipped with a warning. |
| `.tri` onsets ignored a file clock that does not start at 0; `folderRename` could move a folder inside one with the target name; SNIRF stim arrays with as many triggers as columns could be read the wrong way round. | Onsets count from the first sample; `folderRename` stops before renaming anything; rising onsets settle the orientation in most of these cases. |
| macOS `._` metadata files next to the data were mistaken for the real files (`._rec_probeInfo.mat` sorts first), so the scan failed. | Hidden files are ignored wherever the pipeline looks for data files. |
| Wavelet correction crashed on a recording with fewer samples than data columns, and a very short recording with few channels finished as `processed` although the high-pass filter cannot work on it. | Fixed the crash; a recording shorter than one cycle of the high-pass cutoff stops with "Recording too short". |
| The spatial PC filter (`'spatialPC'`) did not match its paper (Zhang et al., 2016): a nearly flat kernel (`exp(-r^2/50)` on a unit sphere, rather than sigma = 50 degrees of arc), both wavelengths of optical density filtered together, and latitude and longitude swapped. It was also skipped without a message when the scan had no `probeInfo` coordinates, while the output still said `motionCorr` 2. | Rewritten from the paper: applied to HbO and HbR separately after conversion, sigma = 50 degrees (`motionCorrection.spatialPCSigmaDeg`), active long channels only, no Mapping Toolbox. Without coordinates it stops with a clear error. Analyses that used code 2 without coordinates as "no correction" get the same result from code 7. |
| The channel-loss check ran only when compile was also on, so turning on the check alone did nothing. | The check runs on its own and writes its two `.csv` reports; the data are compiled in memory for it, and `_compile.mat` is saved only when compile is on. |
| The channel-loss report only handled dyads, and compiling all channels (output choice 1) with the check on stopped with an error (no file name was set for that case). | The report covers groups of any size (a `Group` column instead of `Dyad` for groups larger than two) and has files for all three output choices. |
| Compiling groups with more members than scans per member stopped with an error (scan folders were looked up by subject number), and with fewer groups than members per group the compiled arrays had extra all-NaN groups. | Scan folders are looked up by scan number, and the compiled arrays have one entry per group. |
| A trim time of 0 in a trim `.mat` or spreadsheet crashed the scan; an empty cell did too, with an unclear message. | 0 means "do not trim this scan"; an empty cell is a clear error for that scan. |
| `channelLossOnly` wrote the per-channel "noisy" table into both output files, so the "clean and certain" per-channel report was a copy; it also added folders that no longer exist. | Each file gets its own table; the toolbox path is found from the script's location. |
| `plotCheck` with one panel per channel needed `tight_subplot`, which was never included. | It uses MATLAB's built-in `tiledlayout`. |
| `folderRename` renamed raw files in subject folders, failed after renaming a subject folder whose scans needed renaming, failed on short names, and renamed output folders. | Rewritten: folders only, output folders skipped, and it lists the renames before doing them. |
| The pop-up, manual and function scripts only found the toolbox when MATLAB's current folder was the toolbox folder. | They add the toolbox from their own location. |
| `testQCoD` used its own copy of the QCoD threshold and could only be pointed at a scan through a dialog. | It uses the pipeline's threshold, and takes an optional scan folder. |
| `.snirf` files written in row-major order (Aurora's writer, MNE and other C/C++/Python tools) with 3 or more triggers of one code were read as 3 triggers with wrong times; positions could be read transposed when the probe defined an optode no channel used; data stored with time as [start, step] were transposed into garbage. | Triggers are oriented by their known number of columns, positions by their coordinate dimension, and data by the number of channels before time is expanded. |
| Scan folders with the same name in different subject folders (`D1/alice/rest` and `D1/bob/rest`, or `S01/rest` and `S02/rest`) shared one id, so the trigger check merged their triggers and one subject could get another's. | Such scans are named `GROUP_SUBJECT_SCAN`, or `SUBJECT_SCAN` for single subjects. |
| Trigger times were on the file's own clock while the corrected triggers were placed from the first sample, so they landed late in files whose clock does not start at 0; after trimming, full-rate accelerometer data were shifted the same way. | Trigger times are measured from the first sample everywhere; the accelerometer shift uses the trimmed start. |
| With all-zero probe positions, every channel counted as short. The quality report also labelled short channels with its own rule (units from the file only, no NIRScout `.hdr` list), which could disagree with the regression. | All-zero positions mean "geometry unknown" (only listed short detectors count); the report uses the same rule as the regression. |
| Planning a BIDS dataset (`checkStudy`, `triggerReport`) wrote `derivatives/` into it. | Planning writes nothing. |
| Leaving the compile pop-up blank stopped the run with an unclear error (after every scan was processed), and a trim spreadsheet read its number of scans from that pop-up. | The compile pop-up has defaults (do not compile), blank answers count as 0, and the trim spreadsheet uses the scans per subject from the first pop-up. |
| The header of `runNIRSPreproc.m` described an older version (pop-up order, output names, functions and contacts that no longer exist). | It lists the current pop-ups with the answers for a first run. |

**Added.**

| Addition | Default |
|---|---|
| All settings in `datasets/defaults.json`, saved with every output together with the code's git commit | always on |
| Accelerometer / gyroscope regression where the recording has that data (`docs/METHOD_NOTES.md`) | on when data exist |
| Motion flags: the Homer motion detector at fNIRSpreProcessing's thresholds, run on unfiltered optical density, for quality control and sensitivity analyses only | on (flags only) |
| Per-scan quality report (`qcReport`) and a study-level summary (`compileQCReports`) | on |
| Targeted PCA motion correction (`'tpca'`, a corrected version of the old PCA option, which was removed) | available, not used |
| Robust correlation for ISC (`isc.robust`, AnalyzIR's `robust_corrcoef2`, ported exactly) | available, off |
| Motion censoring for ISC (`isc.motionCensor`, `motionCensorMask` + `iscCensored`; see [Sensitivity analysis: motion censoring](#sensitivity-analysis-motion-censoring)) | available, off |
| ISC diagnostics: band comparison (`iscBandDiagnostic`) and edge-handling checks (`iscEdgeSensitivity`, `dyadEdgeSensitivity`) | analysis tools |
| `.snirf` files read directly (no Homer3); every trigger kept (the old reader kept only the first, and only if it fell exactly on a sample time) | always |
| Short-channel regression setting: automatic / always / never, in the pop-up; units checked; NIRScout short detectors read from the `.hdr` | pop-up default: the study setting |
| Accelerometers found by channel name, any number of sensor units, any storage order; trimmed together with the optical data | on when data exist |
| One script for every design (`preprocessStudy`): number of subjects per group and scans per subject, checked against the folders before processing | replaces the four design scripts (`preprocessSoloSingle`, `preprocessSoloMulti`, `preprocessHyperSingle`, `preprocessHyperMulti`), which are removed |
| BIDS datasets (input and `derivatives/` output), a scan list for any other organization, and the device detected from the files | automatic |
| Trigger check (`triggerReport`): NIRScout and NIRSport2 triggers, expected counts, partner check, manual corrections, segmentation sheet | run before preprocessing |
| The preprocessing uses the corrected triggers from the trigger check (so `s` matches `segments.csv`), and writes a BIDS `events.tsv` for every scan | automatic when `trigger_check/triggers.csv` exists |
| Short-channel regression also with no motion correction (`'none'`) | when short-channel regression is on |
| Short-channel regression used by default whenever the cap has short channels (`ssr.doSSR = "auto"`; was off) | on |
| Stuck (constant) accelerometer channels ignored; channel names without a set number recognized | always |
| Short-channel regression: the short channel used by each long channel, and its distance, are saved; a long channel whose nearest short channel is unusable uses the nearest usable one (`ssr.fallbackToNextShort = true`; `false` leaves it uncorrected; decision weighed against Gagnon et al., 2012) | on |
| Short-channel regression rewritten as `shortSeparationRegression`, based on `hmrSSR.m` by NIRx Medical Technologies and the published formula (results identical; the unused block-by-block mode was dropped) | when short-channel regression is on |
| Tests on synthetic data (`tests/`) | run after any change |

**Bandpass.** The default band is unchanged (0.008-0.2 Hz); see [Choosing a bandpass](#choosing-a-bandpass) for why, and for the
alternatives other labs use.

**Tested but not adopted:** TDDR motion correction, scalp coupling index, removing the
bandpass entirely, AR pre-whitening, and robust weighting (robust weighting is available as the option `isc.robust`, off by default).
The old PCA option (`'legacyPCA'`) was removed: it changed the signal much more than the other methods and wrote corrected data back to
the wrong rows (`docs/METHOD_NOTES.md`). Old outputs made with it can be reproduced only with fNIRSpreProcessing.

**Removed: the uncertain-channel check** (2026-12-02). After correction and filtering, the old code replaced jumps larger than 3 SD
within 1 s by linear interpolation and removed a channel whose HbO correlated less than about 0.92 with the result (`_nouncertainch`).
It was redundant: in CH's conversation data (220 scans, two bands), every channel it flagged had already been removed by the
noisy-channel screen, probably because a jump within 1 s is rare in a signal already low-passed at 0.15-0.2 Hz. It also has no published precedent:
the original code does not explain its threshold table, and Homer2 and Homer3 have no channel-level check after correction (they
handle remaining motion by rejecting trials or segments). Choosing 3 for the compile output now stops with an error, and settings files
that still contain `qa` give a warning and are otherwise read normally.

### Folder structure

The stage folders are the same as in fNIRSpreProcessing, now inside `toolbox/`. Two folders are new: `config/` holds the code that
reads the settings (unnumbered, like `helperScripts/`, because it is not a pipeline stage), and `datasets/` holds the settings themselves.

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

### Tests

Run these from `tests/` after any change to `toolbox/`. All run on synthetic data: `test_params` (settings load correctly and no value is
typed into toolbox code), `test_designs` (every folder layout, the count check, trim times, compile), `test_formats` (probe units, short
channels, `.snirf` orientation), `test_triggers` (both trigger encodings, flags, manual corrections, segments), `test_layouts` (BIDS, scan
lists, corrected triggers), `test_ssr`, `test_spatial_pc`, `test_edge_inputs`, `test_aux`, `test_aux_native`, `test_zero_intensity`, `test_flag_motion`, `test_qc_report`,
`test_isc_band` and `test_edge_sensitivity`. `test_smoke` runs everything end to end: every motion-correction code, every trim option, the
pop-up, manual and function scripts (with stand-in dialogs from `tests/dialog_stubs`), and the helper scripts.

### Documents in docs/

| File | Contents |
|---|---|
| `PARAMETERS.md` | every parameter and option, with its source and where the value comes from |
| `METHOD_NOTES.md` | edge handling, motion detection and correction, accelerometers |
| `HOMER_COMPARISON.md` | how the included Homer2 functions compare with Homer3, step by step |

### Credit and license

Ashley Binnquist ([fNIRSpreProcessing](https://github.com/abinnquist/fNIRSpreProcessing)) and Shannon Burns
([preprocessingfNIRS](https://github.com/smburns47/preprocessingfNIRS)). The short-channel regression is based on `hmrSSR.m` by NIRx Medical Technologies. Released under the MIT license (`LICENSE`); included third-party
code is listed in `THIRD_PARTY_NOTICES.md`. This software is for research use; it is not approved for clinical use (see the Homer2 license in
`licenses/`). To cite this software, see `CITATION.cff`.

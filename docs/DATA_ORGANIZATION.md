# Data organization

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

NIRx software saves recordings by date, so they need sorting first ([Files the NIRx software writes](#files-the-nirx-software-writes)).
For recordings you already have, use nested folders (layout 2), because that layout only needs folders, not renamed files. BIDS
(layout 1) is worth the extra setup when you plan to share the data. A scan list (layout 3) handles any other organization without moving files.

You point the pipeline at the one folder that holds all your data. In scripts this folder is called `rawdir`. The pop-up version
asks you to pick this folder, and in the manual or function version you type its path (the three versions are described in
[Running the pipeline](RUNNING.md)). Everything is found from there. Three ways of organizing the data inside this folder work. BIDS
and nested folders are recognized automatically. A scan list has to be passed explicitly, so a scan list can only be used from a script that
calls `preprocessStudy` or `triggerReport`, not from the pop-up version.

![The same dyad study, two people with two scans each, organized three ways (as BIDS, as nested folders, and as folders in any order listed in a scan list), with each folder marked as a group, subject or scan, the contents of participants.tsv and scans.csv shown as tables, asterisks on the parts single-subject studies do not need, and the output folder of each layout](images/data_layouts.png)

In the figure, the label next to each folder or file shows what the pipeline reads that folder or file as. BIDS takes the group from `participants.tsv`, nested folders take the group, subject and scan from the folder levels, and a scan list takes all three from the CSV file, so the folders can be in any order.

## Files the NIRx software writes

NIRx software names files by date, not by participant. Before running the pipeline, sort the recordings into one of the three layouts
below. Only the folders need to be moved or renamed. For BIDS, the files are renamed too.

**NIRSport2 (Aurora).** In the recordings I checked (Aurora 2023.9 and 2025.2), Aurora makes one folder per day and, inside, one folder per recording,
numbered in the order they were recorded that day:

```
2026-03-10/
  2026-03-10_001/                     first recording of the day
    2026-03-10_001.snirf              data, triggers, and accelerometers if they were on
    2026-03-10_001.nirs               the same data in Homer format
    2026-03-10_001.wl1, .wl2          raw light levels, one file per wavelength
    2026-03-10_001_lsl.tri            triggers
    2026-03-10_001_probeInfo.mat      optode positions and channels
    2026-03-10_001_config.hdr, _config.json, _calibration.json, _description.json, .zip
    digpts.txt                        optode positions, used for MNI coordinates
  2026-03-10_002/                     second recording of the day
```

**NIRScout (NIRStar).** File names start with a prefix, then the date and the recording number: `NIRS-2026-03-10_001.hdr`, `.wl1`, `.wl2`,
`.evt` (triggers) and others, plus `_config.txt` and `_probeInfo.mat`. The prefix and the folder can be changed in NIRStar. In
hyperscanning mode, NIRStar saves each recording in two folders named `Subject1` and `Subject2` (NIRStar 14.1 manual, sections 13 and 19).
NIRStar does not always save the `_probeInfo.mat` file, which the pipeline needs. The file is saved when a predefined montage that has one is
selected, or when the data are plotted on the topographic display during the recording (section 13.4.7).

**To go from the NIRx folders to nested folders (layout 2):**

1. Copy the data first, and keep the original folders as a backup.
2. Use your session log to match each recording to a participant and scan. The folder names hold only the date and recording number. In
   Aurora files, anything typed in the subject field is in `_description.json`.
3. Rename each recording folder to the participant or scan, and move it into place. Leave the file names as they are.

| Folder from Aurora | Becomes |
|---|---|
| `2026-03-10/2026-03-10_001/` | `IPC_01/IPC_01_A/IPC_01_A_rest/` |
| `2026-03-10/2026-03-10_002/` | `IPC_01/IPC_01_A/IPC_01_A_task/` |

- **Keep one recording per folder.** If a folder holds two recordings, the pipeline reads only one of them, without a warning. If a recording was
  restarted, move the extra one outside the data folder.
- **Don't point the pipeline at the date folders.** The pipeline would treat each date as a participant and each recording as a scan.
- **To leave the folders as they are,** use a scan list (layout 3), with a row such as `,S01,rest,2026-03-10/2026-03-10_001`.

## 1. BIDS (optional; a standard for sharing data)

[BIDS (Brain Imaging Data Structure)](https://bids.neuroimaging.io/) is the organization fMRI and EEG data are shared in. Its fNIRS part is [NIRS-BIDS](https://bids-specification.readthedocs.io/en/stable/modality-specific-files/near-infrared-spectroscopy.html)
(Luke et al., 2025). Each scan is one file inside a `nirs` folder, named by its subject, optional session, task and optional run:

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

**How to read `participants.tsv`.** The file is a table with one row per person and the columns separated by tabs, not spaces. BIDS
itself has no level for dyads: every person is a subject with their own `sub-` folder, so the pipeline needs another way to know who
was recorded together. The `participant_id` column names each subject exactly as the `sub-` folder is named. The `group` column gives
each subject a label for the group the subject belongs to. Subjects with the same label are processed as one group. In the example,
`sub-01` and `sub-02` share the label `dyad-001`, so they are one dyad, and `sub-03` and `sub-04` are the second dyad.

- **The labels can be any text**, for example `dyad-001`, `D01` or `couple_7`. Only matching matters.
- **Each label needs as many subjects as you entered for subjects per group** (2 for dyads). A label with too few or too many subjects,
  or a subject missing from the file, is listed as a problem before anything is processed.
- **Within a group, subjects are taken in the order of their folder names**, so `sub-01` comes before `sub-02`.
- **Other columns are fine.** BIDS files often also hold age or sex, and the pipeline reads only `participant_id` and `group`. To
  use a column with another name, set the `groupColumn` option of `preprocessStudy`.
- **Single-subject studies don't need the `group` column**, and don't need `participants.tsv` for the pipeline.

The same naming covers each design:

| Design | Files | Output for one scan |
|---|---|---|
| Single subjects, one scan | `sub-01/nirs/sub-01_task-rest_nirs.snirf` | `derivatives/fnirs-pipeline/sub-01/nirs/sub-01_task-rest_desc-preprocessed_nirs.mat` |
| Single subjects, several scans | `sub-01/nirs/sub-01_task-rest_nirs.snirf` and `sub-01/nirs/sub-01_task-conv_nirs.snirf` (or one session folder per scan, `sub-01/ses-1/nirs/`) | `derivatives/fnirs-pipeline/sub-01/nirs/sub-01_task-rest_desc-preprocessed_nirs.mat` |
| Dyads, triads, ..., one scan | Files as for single subjects, plus a `group` column in `participants.tsv` | `derivatives/fnirs-pipeline/sub-01/nirs/sub-01_task-conv_desc-preprocessed_nirs.mat` |
| Dyads, triads, ..., several scans | Files as for single subjects with several scans, plus a `group` column in `participants.tsv` | `derivatives/fnirs-pipeline/sub-01/nirs/sub-01_task-rest_desc-preprocessed_nirs.mat` |

BIDS uses `.snirf` files. Aurora writes them, and NIRScout data can be converted. `_nirs.nirs` files and `_nirs` folders holding
NIRScout raw files (`sub-01_task-rest_nirs/`) are also accepted. Output goes to `rawdir/derivatives/fnirs-pipeline/` and mirrors the
input, for example `derivatives/fnirs-pipeline/sub-01/nirs/sub-01_task-rest_desc-preprocessed_nirs.mat` (and `desc-nonoisych`).
The raw files are never changed. A BIDS dataset is recognized by its `dataset_description.json` or `sub-*` folders.

## 2. Nested folders (as in fNIRSpreProcessing)

This layout has one folder per group, subject and scan, and the lowest folder holds all the files the recording software wrote:

| Design | Subjects per group | Layout | Example | Output for one scan |
|---|---|---|---|---|
| Single subjects, one scan | 1 | `rawdir/SUBJECT/raw files` | `rawdir/IPC_101/` | `PreProcessedFiles/IPC_101/` |
| Single subjects, several scans | 1 | `rawdir/SUBJECT/SCAN/raw files` | `rawdir/IPC_101/IPC_101_rest/` | `PreProcessedFiles/IPC_101/IPC_101_rest/` |
| Dyads, triads, ..., one scan | 2, 3, ... | `rawdir/GROUP/SUBJECT/raw files` | `rawdir/IPC_01/IPC_01_A/` | `PreProcessedFiles/IPC_01/IPC_01_A/` |
| Dyads, triads, ..., several scans | 2, 3, ... | `rawdir/GROUP/SUBJECT/SCAN/raw files` | `rawdir/IPC_01/IPC_01_A/IPC_01_A_rest/` | `PreProcessedFiles/IPC_01/IPC_01_A/IPC_01_A_rest/` |

For example, a dyad study with two scans looks like this:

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
same study prefix (such as `IPC`), and folders without the prefix were skipped. Leave the prefix blank and every folder is used (except hidden
folders and `PreProcessedFiles`). The prefix is still useful when the data folder also holds non-data folders (for example `probes/` or
`QC/`), because then only folders that start with the prefix are treated as data. The optional compile step (combining all scans into one
`.mat`) still needs a prefix.

## 3. Scan list for any other organization

Use a scan list when your folders follow neither layout above, for example when each dyad folder holds one folder per scan and the
subject folders sit inside the scan folders (`DYAD/fNIRS/SCAN/SUBJECT/`). Nothing has to be moved or renamed. Instead, you write a CSV
file with one row per scan. Each row gives the scan's group, subject and scan names, and the path to the folder (or file) that holds
the scan's raw files. The pipeline takes the group, subject and scan from the row rather than from the folder names, so the folders can
be in any order.

For the dyad study in the figure, the scan list has four rows, one for each person's rest and conversation scans:

```
group,subject,scan,path
D01,SubjectA,rest,D01/fNIRS/rest/SubjectA
D01,SubjectB,rest,D01/fNIRS/rest/SubjectB
D01,SubjectA,conv,D01/fNIRS/conv/SubjectA
D01,SubjectB,conv,D01/fNIRS/conv/SubjectB
```

Paths can be relative to `rawdir` or absolute. As with the other layouts, the pipeline checks the list against the number of subjects per
group and scans per subject you give, and stops if a path does not exist. Pass the file as `scanList` to `preprocessStudy` or
`triggerReport` from a script (see [Running the pipeline](RUNNING.md)), because the pop-up version does not read scan lists.

The rows and output for each design look like this:

| Design | Rows in the scan list | Output for one scan |
|---|---|---|
| Single subjects, one scan | `,S01,rest,S01` (`group` left empty) | `PreProcessedFiles/S01/rest/S01_rest_preprocessed.mat` |
| Single subjects, several scans | `,S01,rest,rest/S01` and `,S01,task,task/S01` | `PreProcessedFiles/S01/rest/S01_rest_preprocessed.mat` |
| Dyads, triads, ..., one scan | `D01,SubjectA,conv,D01/SubjectA` and `D01,SubjectB,conv,D01/SubjectB` | `PreProcessedFiles/D01/SubjectA/conv/D01_SubjectA_conv_preprocessed.mat` |
| Dyads, triads, ..., several scans | One row per person and scan, as in the example above | `PreProcessedFiles/D01/SubjectA/rest/D01_SubjectA_rest_preprocessed.mat` |

## Notes for all three layouts

**File names inside a scan folder do not matter.** The raw files keep whatever names the recording software gave them (for example
`2026-05-19_002.snirf` or `NIRS.wl1`).

**The recording system is detected from the files.** You can also set the system yourself in the Device pop-up or with the `device` option,
which numbers the file types:

| Files in the scan folder | Read as |
|---|---|
| NIRScout / NIRSport1 raw files (`.hdr`, `.wl1`, `.wl2`), plus the `*_probeInfo.mat` file | device 1 |
| `.nirs` | device 2. A `.snirf` file beside the `.nirs` file supplies the accelerometer data at their full sampling rate. |
| `.snirf` alone | device 3 |

If a `digpts.txt` file is present, the pipeline uses that file to write channel MNI coordinates. The `digpts.txt` file that comes with a NIRx montage describes the planned layout, so the
coordinates are the same for every participant. If you measured positions for each participant (for example, with a digitizer), save them in the same format in that participant's scan folder to get individual coordinates.
[Channel numbers and positions](REPORTING.md#channel-numbers-and-positions) says where to find the coordinates and how to report them.

**The folders are checked before anything is processed.** You tell the pipeline how many subjects are in each group and how many scans
each subject has. If a group has the wrong number of subjects, or a subject has the wrong number of scans, the pipeline stops and lists every
mismatch, so a misnamed or missing folder is caught at the start rather than halfway through. If the mismatches are expected (for example,
a participant who missed a session), set the `preprocessStudy` option `allowCountMismatch = true` in a script to process what is there
(see [From your own script](RUNNING.md)).

## Tools for checking the data (`toolbox/0_checkData/`)

None of these tools change your raw files, except `folderRename` when you tell `folderRename` to rename folders.

| Tool | Description | Usage |
|---|---|---|
| `checkStudy.m` | Lists every scan the pipeline would process, any group or subject that does not match the design, and the results of the trigger check described in [Triggers](TRIGGERS.md). Running `checkStudy.m` is the usual first step. | Open the script, fill in the inputs at the top (data folder, prefix, subjects per group, scans per subject, and optionally a spec and a manual-corrections file), and run the script section by section. |
| `triggerReport` | Runs the trigger check, which covers the report, corrections and segmentation sheet. | See [Checking triggers](TRIGGERS.md). |
| `makeTriggerSpec` | Builds a trigger spec by asking questions in pop-ups. | `makeTriggerSpec`. See [Writing a trigger spec](TRIGGER_SPEC.md). |
| `readTriggers` | Reads one scan's triggers, whatever the system, and is used by `triggerReport`. | `T = readTriggers('/path/to/scan_folder', 0)` returns a table of code, label, onset (s) and sample. The second argument is the device code, and 0 means detect the device from the files. |
| `folderRename` | Adds the prefix to data folders that lack one (`PREFIX_<old name>`). Only folders are renamed, never files. | `folderRename(rawdir, 'IPC', hyperscan, multiscan)` lists the folders that would be renamed. Set `hyperscan` to 1 if the folders are grouped (dyads, triads) and 0 otherwise, and `multiscan` to 1 if subjects have several scan folders. Add `true` as a fifth argument to rename. You only need a prefix for the compile step or when the data folder also holds other folders. |
| `countScans` | Counts the scans of each subject and is used by the compile step and `compileOnly`. | `countScans` is not run directly. |

<details><summary><b>References</b></summary>

- NIRx Medical Technologies. File formats supported by NIRx. https://nirx.net/file-formats
- NIRx Medical Technologies (2015). NIRStar 14.1 user manual. https://www.manualslib.com/manual/2211331/Nirx-Nirsport.html
- Luke R, et al. (2025). NIRS-BIDS: Brain Imaging Data Structure extended to near-infrared spectroscopy. *Scientific Data*. doi:10.1038/s41597-024-04136-9

</details>

---

**← Return to the [list of pages](../README.md#pages)**

**Continue to [Checking triggers and building a segmentation sheet](TRIGGERS.md) →**

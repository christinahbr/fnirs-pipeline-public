# Data organization

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

For recordings you already have, use nested folders (layout 2), because that layout only needs folders, not renamed files. BIDS
(layout 1) is worth the extra setup when you plan to share the data. A scan list (layout 3) handles any other organization without moving files.

You point the pipeline at the one folder that holds all your data. In scripts this folder is called `rawdir`. The pop-up version
asks you to pick this folder, and in the manual or function version you type its path (the three versions are described in
[Running the pipeline](RUNNING.md)). Everything is found from there. Three ways of organizing the data inside this folder work. BIDS
and nested folders are recognized automatically. A scan list has to be passed explicitly, so a scan list can only be used from a script that
calls `preprocessStudy` or `triggerReport`, not from the pop-up version.

![The same dyad study, two people with two scans each, organized three ways: as BIDS, as nested folders, and as any other folders listed in a scan list, with the output folder of each](images/data_layouts.png)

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

BIDS uses `.snirf` files. Aurora writes them, and NIRScout data can be converted. `_nirs.nirs` files and `_nirs` folders holding
NIRScout raw files (`sub-01_task-rest_nirs/`) are also accepted. Output goes to `rawdir/derivatives/fnirs-pipeline/` and mirrors the
input, for example `derivatives/fnirs-pipeline/sub-01/nirs/sub-01_task-rest_desc-preprocessed_nirs.mat` (and `desc-nonoisych`).
The raw files are never changed. A BIDS dataset is recognized by its `dataset_description.json` or `sub-*` folders.

## 2. Nested folders (as in fNIRSpreProcessing)

This layout has one folder per group, subject and scan, and the lowest folder holds all the files the recording software wrote:

| Design | Subjects per group | Layout | Example |
|---|---|---|---|
| Single subjects, one scan | 1 | `rawdir/SUBJECT/raw files` | `rawdir/IPC_101/` |
| Single subjects, several scans | 1 | `rawdir/SUBJECT/SCAN/raw files` | `rawdir/IPC_101/IPC_101_rest/` |
| Dyads, triads, ..., one scan | 2, 3, ... | `rawdir/GROUP/SUBJECT/raw files` | `rawdir/IPC_01/IPC_01_A/` |
| Dyads, triads, ..., several scans | 2, 3, ... | `rawdir/GROUP/SUBJECT/SCAN/raw files` | `rawdir/IPC_01/IPC_01_A/IPC_01_A_rest/` |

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

If your folders are organized some other way, list the scans in a CSV file and pass the file as `scanList` to `preprocessStudy` or
`triggerReport` (see [Running the pipeline](RUNNING.md)). For example, for data stored as
`DYAD/fNIRS/SCAN/SubjectN/`, the list looks like this:

```
group,subject,scan,path
101,Subject1,conversation,101/fNIRS/conversation/Subject1
101,Subject2,conversation,101/fNIRS/conversation/Subject2
101,Subject1,rewatch,101/fNIRS/rewatch/Subject1
...
```

Paths are relative to `rawdir`, or absolute. Leave `group` empty for single-subject studies. Output goes to
`rawdir/PreProcessedFiles/GROUP/SUBJECT/SCAN/`.

## Notes for all three layouts

**File names inside a scan folder do not matter.** The raw files keep whatever names the recording software gave them (for example
`2026-05-19_002.snirf` or `NIRS.wl1`).

**The recording system is detected from the files.** You can also set the system yourself in the Device pop-up or with the `device` option,
which numbers the file types. A folder with a `.nirs` file is read as device 2. A `.snirf` file beside the `.nirs` file then supplies the
accelerometer data at their full sampling rate. A `.snirf` file alone is read as device 3. NIRScout / NIRSport1 raw files (`.hdr`,
`.wl1`, `.wl2`) are device 1, which also needs the `*_probeInfo.mat` file. If a `digpts.txt` file is present, the pipeline uses that file to write
channel MNI coordinates.

**The folders are checked before anything is processed.** You tell the pipeline how many subjects are in each group and how many scans
each subject has. If a group has the wrong number of subjects, or a subject has the wrong number of scans, the pipeline stops and lists every
mismatch, so a misnamed or missing folder is caught at the start rather than halfway through. If the mismatches are expected (for example,
a participant who missed a session), set the `preprocessStudy` option `allowCountMismatch = true` in a script to process what is there
(see [From your own script](RUNNING.md)).

## Tools for checking the data (`toolbox/0_checkData/`)

None of these tools change your raw files, except `folderRename` when you tell `folderRename` to rename folders.

| Tool | What the tool does | How to use the tool |
|---|---|---|
| `checkStudy.m` | Lists every scan the pipeline would process, any group or subject that does not match the design, and the results of the trigger check described in [Triggers](TRIGGERS.md). Running `checkStudy.m` is the usual first step. | Open the script, fill in the inputs at the top (data folder, prefix, subjects per group, scans per subject, and optionally a spec and a manual-corrections file), and run the script section by section. |
| `triggerReport` | Runs the trigger check, which covers the report, corrections and segmentation sheet. | See [Checking triggers](TRIGGERS.md). |
| `readTriggers` | Reads one scan's triggers, whatever the system, and is used by `triggerReport`. | `T = readTriggers('/path/to/scan_folder', 0)` returns a table of code, label, onset (s) and sample. The second argument is the device code, and 0 means detect the device from the files. |
| `folderRename` | Adds the prefix to data folders that lack one (`PREFIX_<old name>`). Only folders are renamed, never files. | `folderRename(rawdir, 'IPC', hyperscan, multiscan)` lists the folders that would be renamed. Set `hyperscan` to 1 if the folders are grouped (dyads, triads) and 0 otherwise, and `multiscan` to 1 if subjects have several scan folders. Add `true` as a fifth argument to rename. You only need a prefix for the compile step or when the data folder also holds other folders. |
| `countScans` | Counts the scans of each subject and is used by the compile step and `compileOnly`. | `countScans` is not run directly. |

---

**← Return to the [list of pages](../README.md#pages)**

**Continue to [Checking triggers and building a segmentation sheet](TRIGGERS.md) →**

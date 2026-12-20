# fnirs-pipeline

This repo holds MATLAB code that preprocesses fNIRS data recorded with NIRx systems (NIRSport2 with Aurora, NIRScout or NIRSport1
with NIRStar). It takes the raw recordings of a whole study, removes bad channels, motion artifacts and noise, and gives you oxy- and
deoxyhemoglobin time series ready for analysis, with a quality report for every scan. It continues the Social Cognitive Neuroscience
(SCN) Lab's [fNIRSpreProcessing](https://github.com/abinnquist/fNIRSpreProcessing) pipeline by Ashley Binnquist, which built on Shannon
Burns's [preprocessingfNIRS](https://github.com/smburns47/preprocessingfNIRS). Most of the code and the step-based layout come from
those repos.

The pipeline was developed and tested on naturalistic hyperscanning and inter-subject correlation (ISC) data, namely conversations
between partners (NIRScout and NIRSport2) and video viewing. It works for any NIRx recording, but some choices matter more when people
talk. Those choices are collected in [Conversation studies](docs/CONVERSATION_STUDIES.md).

If you are new to fNIRS preprocessing, read [Preprocessing steps](#preprocessing-steps) first and look up unfamiliar terms in the
[Glossary](docs/GLOSSARY.md). Then follow the Quick start. Material for experts and for maintaining the code is collected on
the [Reference](docs/REFERENCE.md) page.

## Quick start

1. Make sure MATLAB has the Signal Processing, Statistics and Machine Learning, and Wavelet toolboxes installed. The pipeline was tested
   on R2026a. Homer2 and Homer3 are not needed.
2. Download or clone this repo. If your data are in cloud storage (such as Box), make the data folder available offline or copy it to
   your computer. The pipeline reads every file, and files that are only in the cloud make it slow or make it fail.
3. If you already have NIRx recordings, put each recording's folder (all the files the recording software wrote) at
   `DATA/SUBJECT/SCAN/`, or at `DATA/GROUP/SUBJECT/SCAN/` for dyads. See [Data organization](docs/DATA_ORGANIZATION.md) for details. The file
   names inside do not matter. BIDS is also supported but optional.
4. I (CH) recommend making a settings file for every study. Copy `datasets/example_study/overrides.json` into your study's folder (for
   example `my_study/fnirs_overrides.json`). You will enter its full path in the first pop-up of step 8. As copied, the file changes
   nothing. Its one setting says that short-channel regression is used whenever the cap has short channels, which is already the
   default in `datasets/defaults.json`. The file is where you record any setting your study changes, so that every run of the study
   uses the same settings ([Setting up a new study](docs/NEW_STUDY.md)).
5. In MATLAB, add the toolbox to the path with `addpath(genpath('/path/to/fnirs-pipeline/toolbox'))`.
6. I (CH) recommend trying one scan before a full run. Open `toolbox/helperScripts/practiceProcess.m`, set `scanfolder` to one scan's
   folder (and `overridesFile` to your file from step 4), and run it section by section. It shows what each step did to that scan.
7. Check the folders and triggers. Open `toolbox/0_checkData/checkStudy.m`, fill in the inputs at the top (data folder, subjects per
   group, scans per subject) and run it. It lists every scan it found and any trigger problems. Fix what it flags. If you will cut
   analysis windows from triggers, also give it a trigger spec. A trigger spec is a CSV file that says which triggers each scan should
   have and which windows to cut from them ([a one-line example](docs/TRIGGERS.md)).
8. Run the preprocessing. Open `toolbox/runNIRSPreproc.m`, press Run, and answer the pop-ups as follows:

   | Pop-up | Answer for a first run |
   |---|---|
   | Study info | prefix blank; subjects per group (1, or 2 for dyads); scans per subject; auxiliary inputs 0; the path of your overrides file from step 4 (or blank) |
   | Motion correction | Wavelet (preselected) |
   | Short-channel regression | Use the study setting (preselected) |
   | Device | Detect from the files (preselected) |
   | Compile data info | leave the defaults (0 = do not compile) |
   | Trim | No trim (preselected) |
   | Folder | the folder that holds all your data |

9. Check what the run printed. It prints `Preprocessing N scans`, one line per scan, a summary such as `Done: 40 processed, 2 no data`,
   and a table of every scan's status. A scan that fails is listed with its error, and the others are still processed.
10. Check quality. Running `T = compileQCReports('/path/to/data/PreProcessedFiles'); disp(T)` puts every scan's quality summary in one
    table. Then check what is left in the channels you will analyze ([Removed channels and ROIs](docs/OUTPUTS.md#removed-channels-and-rois)).
11. For analysis, load the `_preprocessed_nonoisych.mat` files ([Using the outputs](docs/OUTPUTS.md)).

## Preprocessing steps

An fNIRS system shines near-infrared light into the head from **sources** and measures how much comes back at **detectors** a few
centimeters away. Each source-detector pair is a **channel**, measured at two wavelengths of light. Changes in the returning light follow
changes in blood oxygenation in the tissue under the channel, which is what you want. But the raw signal also contains slow drift, the
heartbeat, breathing, slow blood-pressure waves (Mayer waves), blood flow in the scalp, and artifacts from movement. Preprocessing removes
as much of that as it can and converts light into hemoglobin. This pipeline runs the following steps, in this order:

1. It reads the recording and its triggers (markers sent during the task), whatever the system and file type.
2. It removes bad channels. A channel is set aside if its detector was saturated (received too much light) for 2 s or more, or if its
   signal looks like noise rather than physiology. The noise test is QCoD, which uses the fact that a clean channel's power is
   concentrated at low frequencies. Shorter gaps are filled in.
3. It converts the signal to optical density, which is the log of each channel's light relative to its own average. This puts all
   channels on one scale, and the corrections below work on it.
4. It corrects motion. Head movement shifts the optodes against the skin and creates spikes and steps. The default, wavelet correction,
   removes sudden outlying changes while keeping slower ones.
5. It band-pass filters the signal (0.008-0.2 Hz by default). This removes slow drift below the band and fast noise, such as the
   heartbeat, above it.
6. In NIRSport2 recordings with accelerometers, it removes measured motion by regressing out the part of the signal that follows the
   accelerometer and gyroscope.
7. In caps with short channels, when this step is turned on, it removes scalp signal. Short channels (about 8 mm) see mostly the scalp,
   so their signal is regressed out of each nearby regular channel.
8. It converts to hemoglobin with the modified Beer-Lambert law, giving oxyhemoglobin (HbO), deoxyhemoglobin (HbR) and their sum (HbT).
9. It also z-scores each channel (scales it to mean 0, SD 1) in a separate copy. (A second channel check after correction, the
   "uncertain channel" check, was removed on 2026-12-02; see [Using the outputs](docs/OUTPUTS.md).)
10. It saves two versions of each scan (one with all channels and one with noisy channels removed), a quality report, and the triggers
    as an `events.tsv`.

Every setting is in `datasets/defaults.json`, and `docs/PARAMETERS.md` gives the source of each value. To see these steps on one of
your own scans, run `toolbox/helperScripts/practiceProcess.m`.

## Pages

The rest of the guide is split into the pages below, in the order a new user would need them.

| Page | Contents |
|---|---|
| [Data organization](docs/DATA_ORGANIZATION.md) | It explains the three supported folder layouts and the tools for checking the data. |
| [Checking triggers and building a segmentation sheet](docs/TRIGGERS.md) | It explains how to check triggers and build a segmentation sheet. |
| [Running the pipeline](docs/RUNNING.md) | It explains the pop-ups, the run options, trimming and the helper scripts. |
| [Short channels and accelerometers](docs/SHORT_CHANNELS_AND_ACCELEROMETERS.md) | It explains how short channels and accelerometers are used. |
| [Using the outputs](docs/OUTPUTS.md) | It describes the output files and how to analyze them. |
| [Setting up a new study](docs/NEW_STUDY.md) | It explains how to set up a new study and how settings and overrides work. |
| [Conversation studies](docs/CONVERSATION_STUDIES.md) | It covers the choices that matter more when people talk. |
| [Choosing a bandpass](docs/CHOOSING_A_BANDPASS.md) | It explains how to choose a bandpass. |
| [Reporting preprocessing in a paper](docs/REPORTING.md) | It gives text for describing the preprocessing in a paper. |
| [Troubleshooting](docs/TROUBLESHOOTING.md) | It lists common problems and their fixes. |
| [Glossary](docs/GLOSSARY.md) | It defines the terms used in this guide. |
| [Reference](docs/REFERENCE.md) | It collects material for experts and for maintaining the code. |

`docs/PARAMETERS.md`, `docs/METHOD_NOTES.md` and `docs/HOMER_COMPARISON.md` give the sources for every setting, the reasons behind some steps and a comparison with Homer3.

## Credit and license

This pipeline builds on code by Ashley Binnquist ([fNIRSpreProcessing](https://github.com/abinnquist/fNIRSpreProcessing)) and Shannon Burns
([preprocessingfNIRS](https://github.com/smburns47/preprocessingfNIRS)). The short-channel regression is based on `hmrSSR.m` by NIRx Medical Technologies. The code is released under the MIT license (`LICENSE`). Included third-party
code is listed in `THIRD_PARTY_NOTICES.md`. This software is for research use and is not approved for clinical use (see the Homer2 license in
`licenses/`). To cite this software, see `CITATION.cff`.

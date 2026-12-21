# fnirs-pipeline

This repo holds MATLAB code that preprocesses fNIRS data recorded with NIRx systems (NIRSport2 with Aurora, NIRScout or NIRSport1
with NIRStar). The code takes the raw recordings of a whole study, removes bad channels, motion artifacts and noise, and gives you oxy- and
deoxyhemoglobin time series ready for analysis, with a quality report for every scan. The pipeline continues the Social Cognitive Neuroscience
(SCN) Lab's [fNIRSpreProcessing](https://github.com/abinnquist/fNIRSpreProcessing) pipeline by Ashley Binnquist, which built on Shannon
Burns's [preprocessingfNIRS](https://github.com/smburns47/preprocessingfNIRS). Most of the code and the step-based layout come from
those repos.

The pipeline was developed and tested on naturalistic hyperscanning and inter-subject correlation (ISC) data, namely conversations
between partners (NIRScout and NIRSport2) and video viewing. **Only these two NIRx systems have been tested.** The code also reads NIRSport1
recordings, which have not been tested. Some choices matter more when people talk. Those choices are collected in [Conversation studies](docs/CONVERSATION_STUDIES.md).

If you are new to fNIRS preprocessing, read [Preprocessing steps](#preprocessing-steps) first and look up unfamiliar terms in the
[Glossary](docs/GLOSSARY.md). Then follow the Quick start. Material for experts and for maintaining the code is collected on
the [Reference](docs/REFERENCE.md) page.

## Quick start

1. Make sure MATLAB has the [Signal Processing](https://www.mathworks.com/products/signal.html),
   [Statistics and Machine Learning](https://www.mathworks.com/products/statistics.html) and
   [Wavelet](https://www.mathworks.com/products/wavelet.html) toolboxes installed. The pipeline was tested on R2026a. Homer2 and Homer3
   are not needed.

   <details>
   <summary>How to check for and install the toolboxes</summary>

   To check which of the three toolboxes are installed, run this line in the MATLAB Command Window. Three 1s mean all three are
   installed, and a 0 marks a missing toolbox.

   ```matlab
   v = ver; ismember({'Signal Processing Toolbox', 'Statistics and Machine Learning Toolbox', 'Wavelet Toolbox'}, {v.Name})
   ```

   To install a missing toolbox, click **Add-Ons** on the Home tab (in R2025a and later, the Add-Ons panel is also in the left
   sidebar), search for the toolbox by name, and click **Install**. Installing needs an internet connection and a license that includes
   the toolbox. MATLAB adds the toolbox to the path, so nothing else needs to be set up. MathWorks describes the steps in
   [Get and Manage Add-Ons](https://www.mathworks.com/help/matlab/matlab_env/get-add-ons.html). If the toolbox cannot be installed,
   your license may not include the toolbox, and your institution's MATLAB license administrator can help.

   </details>

2. Download or clone this repo. **If your data are in cloud storage (such as Box), make the data folder available offline or copy the folder to
   your computer.** The pipeline reads every file, and files that are only in the cloud slow the run down or make the run fail.
3. If you already have NIRx recordings, put each recording's folder (all the files the recording software wrote) at
   `DATA/SUBJECT/SCAN/`, or at `DATA/GROUP/SUBJECT/SCAN/` for dyads. See [Data organization](docs/DATA_ORGANIZATION.md) for details. The file
   names inside do not matter. [BIDS (Brain Imaging Data Structure)](https://bids.neuroimaging.io/) is also supported but optional.
4. I recommend making a settings file for every study. Copy `datasets/example_study/overrides.json` into your study's folder (for
   example `my_study/fnirs_overrides.json`). You will enter its full path in the first pop-up of step 8. As copied, the file changes
   nothing, because the file lists every setting at its default value from `datasets/defaults.json`, with a note on the options for each
   section. The file is where you record any setting your study changes, so that every run of the study
   uses the same settings ([Setting up a new study](docs/NEW_STUDY.md)).
5. In MATLAB, add the toolbox to the path with `addpath(genpath('/path/to/fnirs-pipeline/toolbox'))`.
6. I recommend trying one scan before a full run. Open `toolbox/helperScripts/practiceProcess.m`, set `scanfolder` to one scan's
   folder (and `overridesFile` to your file from step 4), and run the script section by section. The script shows what each step did to that scan.
7. Check the folders and triggers. Open `toolbox/0_checkData/checkStudy.m`, fill in the inputs at the top (data folder, subjects per
   group, scans per subject) and run the script. The script lists every scan found and any trigger problems. Fix the flagged problems. If you will cut
   analysis windows from triggers, also give the script a trigger spec. A trigger spec is a CSV file that says which triggers each scan should
   have and which windows to cut from them ([a one-line example](docs/TRIGGER_SPEC.md)).
8. Run the preprocessing. **The pipeline has only been tested on two NIRx systems, NIRScout and NIRSport2.** For any other system, I suggest
   checking the output of one scan closely before a full run (step 6). Open `toolbox/runNIRSPreproc.m` and press Run. Seven pop-ups open one after another. The table shows each pop-up's
   question, its default and the suggested choice for a first run, and the notes under the table say when another choice helps. Pressing Cancel in any pop-up stops the run before
   anything is processed.

   | Pop-up | Question | Default | Suggested choice |
   |---|---|---|---|
   | Study Info | Four fields: a folder prefix, subjects per group, scans per subject, and the path of your study's overrides file | blank, 1, 1, blank | Enter subjects per group (1 for single subjects, 2 for dyads) and scans per subject for your study, and the path of the overrides file from step 4. Leave the prefix blank to use every folder. |
   | Motion correction | Which motion-correction method to use | Wavelet | Keep Wavelet. The other methods are described in [Motion detection and correction](docs/MOTION.md#motion-correction-options). |
   | Short channels | Whether to remove the scalp signal recorded by short channels | Use the study setting | Keep "Use the study setting". Unless your overrides file changes the setting, short channels are used whenever the cap has them. |
   | Device | Which system or file type made the recordings | Detect from the files | Keep "Detect from the files". |
   | Compile data info | Whether to combine all scans into one `.mat` file, and whether to write a report of removed channels | 0 (no) for both | Keep the defaults. You can do either later with `compileOnly.m` or `channelLossOnly.m`. |
   | Trimming | Whether to cut the start of each recording | No trim | Keep "No trim", and cut your analysis windows after preprocessing. |
   | Folder window | Where your data are | nothing | Pick the folder that holds all your data. |

   When to choose something else:

   - **Study Info:** A prefix helps when the data folder also holds folders that are not data (for example `probes/` or `QC/`). The compile step also needs a prefix.
   - **Motion correction:** Targeted PCA changes the data only inside motion-flagged segments. The spatial PC filter removes the part of the signal shared across the whole head, and needs channel coordinates and wide head coverage. No correction gives an uncorrected version to compare against. See [Comparing motion-correction methods](docs/MOTION.md#comparing-motion-correction-methods).
   - **Short channels:** Choose No when the montage defines short channels but the short-channel optodes were not attached. Choose Yes when every scan should have short channels, so a scan without them stops the run instead of being processed without the regression.
   - **Device:** Choosing a system yourself makes the pipeline use one reader, for example `.snirf` only when a folder also holds a `.nirs` file.
   - **Compile data info:** Compiling puts every scan into one file for group analyses. The channel report shows how many channels each subject lost.
   - **Trimming:** Trimming helps when a long stretch before the task (for example a recording left running for minutes before the task started) is unlike the rest, because several steps use the whole recording. Leave at least 10 s before the first trigger ([Trimming](docs/RUNNING.md#trimming)).

9. Check whether every scan was processed. The Command Window shows `Preprocessing N scans`, one line per scan, a summary such as `Done: 40 processed, 2 no data`,
   and a table of every scan's status. A scan that fails is listed with its error, and the others are still processed.
10. Check quality. Running `T = compileQCReports('/path/to/data/PreProcessedFiles'); disp(T)` puts every scan's quality summary in one
    table. Then check what is left in the channels you will analyze ([Removed channels and ROIs](docs/OUTPUTS.md#removed-channels-and-rois)).
11. For analysis, load the `_preprocessed_nonoisych.mat` files ([Using the outputs](docs/OUTPUTS.md)).

## Preprocessing steps

An fNIRS system shines near-infrared light into the head from **sources** and measures how much comes back at **detectors** a few
centimeters away. Each source-detector pair is a **channel**, measured at two wavelengths of light. Changes in the returning light follow
changes in blood oxygenation in the tissue under the channel, which is what you want. But the raw signal also contains slow drift, the
heartbeat, breathing, slow blood-pressure waves (Mayer waves), blood flow in the scalp, and artifacts from movement. Preprocessing removes
as much of that as possible and converts light into hemoglobin. This pipeline runs the following steps, in this order:

![Ten preprocessing steps in order: 1 read the recording, 2 remove bad channels, 3 optical density, 4 motion correction, 5 bandpass filter, 6 accelerometer regression (some recordings only), 7 short-channel regression (some recordings only), 8 conversion to HbO and HbR, 9 z-scored copy, 10 save. The figure lists the default and the other options for motion correction (default wavelet), the bandpass (default 0.008-0.2 Hz), accelerometer regression and short-channel regression.](docs/images/preprocessing_steps.png)

<details>
<summary>The steps in text</summary>

1. Reads the recording and its triggers (markers sent during the task), whatever the system and file type.
2. Removes bad channels. A channel is set aside if its detector was saturated (received too much light) for 2 s or more, or if its
   signal looks like noise rather than physiology. The noise test is QCoD, which uses the fact that a clean channel's power is
   concentrated at low frequencies. Shorter gaps are filled in.
3. Converts the signal to optical density, which is the log of each channel's light relative to its own average. This puts all
   channels on one scale, and the corrections below work on the optical density.
4. Corrects motion. Head movement shifts the optodes against the skin and creates spikes and steps. The default, wavelet correction,
   removes sudden outlying changes while keeping slower ones.
5. Bandpass filters the signal (0.008-0.2 Hz by default). The filter removes slow drift below the band and fast noise, such as the
   heartbeat, above the band.
6. Removes measured motion in NIRSport2 recordings with accelerometers, by regressing out the part of the signal that follows the
   accelerometer and gyroscope.
7. Removes scalp signal in caps with short channels, when this step is turned on. Short channels (about 8 mm) see mostly the scalp,
   so their signal is regressed out of each nearby regular channel.
8. Converts optical density to changes in hemoglobin. Oxygenated and deoxygenated blood absorb the two wavelengths of light by different
   amounts, so comparing the two wavelengths shows how much each kind of hemoglobin changed (the modified Beer-Lambert law). The result is
   oxyhemoglobin (HbO), deoxyhemoglobin (HbR) and their sum (HbT). These are changes relative to the recording's average, not absolute amounts.
9. Also z-scores each channel (scales each channel to mean 0, SD 1) in a separate copy.
10. Saves two versions of each scan (one with all channels and one with noisy channels removed), a quality report, and the triggers
    as an `events.tsv`.

</details>

Every setting is in `datasets/defaults.json`, and [Parameters, options and sources](docs/PARAMETERS.md) gives the source of each value. To see these steps on one of
your own scans, run `toolbox/helperScripts/practiceProcess.m`.

## Pages

The rest of the guide is split into the pages below, in the order a new user would need them.

| Page | Contents |
|---|---|
| [Data organization](docs/DATA_ORGANIZATION.md) | Explains the three supported folder layouts and the tools for checking the data. |
| [Checking triggers and building a segmentation sheet](docs/TRIGGERS.md) | Explains how to check triggers and build a segmentation sheet. |
| [Writing a trigger spec](docs/TRIGGER_SPEC.md) | Gives the format of the file that lists expected triggers and defines segments. |
| [Running the pipeline](docs/RUNNING.md) | Explains the pop-ups, the run options, trimming and the helper scripts. |
| [Short channels and accelerometers](docs/SHORT_CHANNELS_AND_ACCELEROMETERS.md) | Explains how short channels and accelerometers are used. |
| [Using the outputs](docs/OUTPUTS.md) | Describes the output files and how to analyze them. |
| [Setting up a new study](docs/NEW_STUDY.md) | Explains how to set up a new study and how settings and overrides work. |
| [Conversation studies](docs/CONVERSATION_STUDIES.md) | Covers the choices that matter more when people talk. |
| [Choosing a bandpass](docs/CHOOSING_A_BANDPASS.md) | Explains how to choose a bandpass. |
| [Reporting preprocessing in a paper](docs/REPORTING.md) | Gives text for describing the preprocessing in a paper. |
| [Troubleshooting](docs/TROUBLESHOOTING.md) | Lists common problems and their fixes. |
| [Glossary](docs/GLOSSARY.md) | Defines the terms used in this guide. |
| [Reference](docs/REFERENCE.md) | Collects material for experts and for maintaining the code. |
| [Bug fixes and changes](docs/CHANGES.md) | Lists the bug fixes, added features and removed options since the lab's earlier code. |
| [Parameters, options and sources](docs/PARAMETERS.md) | Gives the value and source of every setting. |
| [Optional ISC checks](docs/OPTIONAL_ISC_CHECKS.md) | Lists the optional tools for checking an ISC or partner-coupling result, none of which run during preprocessing. |
| [Method notes](docs/METHOD_NOTES.md) | Gives the reasons behind edge handling and the accelerometer regression. |
| [Motion detection and correction](docs/MOTION.md) | Describes motion detection and the correction options, and compares the methods on real data. |
| [Comparison with Homer2, Homer3 and AnalyzIR](docs/TOOLBOX_COMPARISON.md) | Explains how the logic and default settings of the four differ, and why this pipeline cleans the signal before computing synchrony. |

## Credit and license

This pipeline builds on code by Ashley Binnquist ([fNIRSpreProcessing](https://github.com/abinnquist/fNIRSpreProcessing)) and Shannon Burns
([preprocessingfNIRS](https://github.com/smburns47/preprocessingfNIRS)). The short-channel regression is based on `hmrSSR.m` by NIRx Medical Technologies. The code is released under the MIT license (`LICENSE`). Included third-party
code is listed in `THIRD_PARTY_NOTICES.md`. This software is for research use and is not approved for clinical use (see the Homer2 license in
`licenses/`). To cite this software, see `CITATION.cff`.

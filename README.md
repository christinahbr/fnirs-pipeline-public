# fNIRS Preprocessing Pipeline for NIRx Data

This repo holds MATLAB code that preprocesses fNIRS data recorded with NIRx systems (NIRSport2 with Aurora, NIRScout or NIRSport1
with NIRStar). The code takes the raw recordings of a whole study, removes bad channels, motion artifacts and noise, and gives you oxy- and
deoxyhemoglobin time series ready for analysis, with a quality report for every scan. The pipeline continues the Social Cognitive Neuroscience
(SCN) Lab's [fNIRSpreProcessing](https://github.com/abinnquist/fNIRSpreProcessing) pipeline by Ashley Binnquist, which built on Shannon
Burns's [preprocessingfNIRS](https://github.com/smburns47/preprocessingfNIRS). Most of the code and the step-based layout come from
those repos.

![Features of the updated pipeline, each with a small illustration. Built-in short-channel and accelerometer regression: scalp signal is regressed out by default when the montage lists short channels, and head movement measured by NIRSport2 accelerometers and gyroscopes is also regressed out, after wavelet motion correction. More quality control features: a quality report is saved for every scan, with a summary table for the whole study, and triggers are compared with the ones you expect and corrected if needed. Greater convenience and flexibility: one script runs every step for single subjects, dyads and larger groups, with one or more scans each. Broader support for file types: NIRx recordings, .snirf files and BIDS datasets are read directly. A record of how each scan was processed: the settings used for each scan are saved in its preprocessed .mat file, as pipelineParamsUsed.](docs/images/pipeline_features.png)

[Short channels and accelerometers](docs/SHORT_CHANNELS_AND_ACCELEROMETERS.md) explains how the pipeline uses both.

The pipeline was developed and tested on naturalistic hyperscanning and inter-subject correlation (ISC) data, namely conversations
between partners (NIRScout and NIRSport2) and video viewing. **Only these two NIRx systems have been tested.** The code also reads NIRSport1
recordings, which have not been tested. Talking changes breathing, blood flow and head movement, which can
look like brain activity or synchrony. [Conversation studies](docs/CONVERSATION_STUDIES.md) explains how to choose the filter band, short-channel and motion settings for conversation data.

**One script, [`toolbox/runNIRSPreproc.m`](toolbox/runNIRSPreproc.m), runs the full preprocessing pipeline.** Open the script in MATLAB, press Run and answer the
pop-ups. The script then runs every preprocessing step on every scan in your study. The other scripts in the Quick start help you prepare
for the run and check the results, and you can skip them.

If you are new to fNIRS preprocessing, read [Preprocessing steps](#preprocessing-steps) first and look up unfamiliar terms in the
[Glossary](docs/GLOSSARY.md). Then follow the Quick start. Material for experts and for maintaining the code is collected on
the [Reference](docs/REFERENCE.md) page.

## Requirements

The pipeline needs three MATLAB toolboxes:

- [Signal Processing Toolbox](https://www.mathworks.com/products/signal.html)
- [Statistics and Machine Learning Toolbox](https://www.mathworks.com/products/statistics.html)
- [Wavelet Toolbox](https://www.mathworks.com/products/wavelet.html)

The three spline motion corrections (`'spline'`, `'splineWavelet'` and `'splineSG'`) also need the [Curve Fitting Toolbox](https://www.mathworks.com/products/curvefitting.html). No other step uses it.

## Quick start

Steps you can skip are marked **Recommended** or **Optional**.

1. **Install MATLAB and three toolboxes.** Make sure MATLAB has the three toolboxes listed above. The pipeline was tested on R2026a. Homer2 and Homer3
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

2. **Download the pipeline.** Download or clone this repo. **If your data are in cloud storage (such as Box), make the data folder available offline or copy the folder to
   your computer.** The pipeline reads every file, and files that are only in the cloud slow the run down or make the run fail.
3. **Organize your recordings.** If you already have NIRx recordings, put each recording's folder (all the files the recording software wrote) at
   `DATA/SUBJECT/SCAN/`, or at `DATA/GROUP/SUBJECT/SCAN/` for dyads. See [Data organization](docs/DATA_ORGANIZATION.md) for details. The file
   names inside do not matter. [BIDS (Brain Imaging Data Structure)](https://bids.neuroimaging.io/) is also supported. BIDS is optional, and recommended if you plan to share the data.
4. **Recommended: Make a settings file.** I recommend making a settings file for every study, for three reasons. Every scan in the study is processed with the same settings,
   even if you run the pipeline again months later or someone else runs it. The settings your study changed from the defaults are written down in one place, which helps when you
   describe the preprocessing in a paper. Your study's settings also stay the same if the pipeline's defaults change in a later version.

   To make the file, copy `settings/example_study/overrides.json` into your study's folder (for example `my_study/fnirs_overrides.json`).
   You will enter its full path in the first pop-up of step 9. The copy lists every setting at its default value from
   `settings/defaults.json`, with a note on the options for each section, so nothing changes until you edit a value
   ([Setting up a new study](docs/NEW_STUDY.md)).
5. **Add the toolbox to the MATLAB path.** In MATLAB, add the toolbox to the path with `addpath(genpath('/path/to/fnirs-pipeline/toolbox'))`.
6. **Optional: Try one scan first.** To see how each step changes your data, try one scan before a full run. Open `toolbox/helperScripts/practiceProcess.m`, set `scanfolder` to one scan's
   folder (and `overridesFile` to your file from step 4), and run the script section by section.
7. **Optional: Write a trigger spec.** Write a trigger spec if you will cut analysis windows from triggers. A trigger spec is a CSV file that says which triggers
   each scan should have and which windows to cut from them. In MATLAB, run `makeTriggerSpec`, which builds the file by asking questions in pop-ups
   ([Writing a trigger spec](docs/TRIGGER_SPEC.md)). You can also write one later, because preprocessing does not need triggers.
8. **Recommended: Check the folders.** Open `toolbox/0_checkData/checkStudy.m`, fill in the inputs at the top (data folder, subjects per
   group, scans per subject, and the path of your trigger spec if you wrote one) and run the script. The script lists every scan found and any trigger
   problems. Fix any folder problems before you run the preprocessing. Trigger problems can wait if you are not using triggers yet.
9. **Run the full pipeline with `runNIRSPreproc.m`.** Open `toolbox/runNIRSPreproc.m` and press Run. This one script runs every preprocessing step on every scan.
   The pipeline has **only been tested on two NIRx systems, NIRScout and NIRSport2.** For any other system, I suggest
   checking the output of one scan closely before a full run (step 6).

   When you press Run, up to ten pop-ups open one after another. The first option in each list reads "Default (...)", with the value the run uses if you keep it. The values come from `settings/defaults.json`, or from your overrides file if it changes them. The table shows each pop-up's
   question, its default and the suggested choice for a first run, and the notes under the table say when another choice helps. Pressing Cancel in any pop-up stops the run before
   anything is processed.

   | Pop-up | Question | Default | Suggested choice |
   |---|---|---|---|
   | Study Info | Four fields: a folder prefix, subjects per group, scans per subject, and the path of your study's overrides file | blank, 1, 1, blank | Enter subjects per group (1 for single subjects, 2 for dyads) and scans per subject for your study, and the path of the overrides file from step 4. Leave the prefix blank to use every folder. |
   | Motion correction | Which motion-correction method to use | Default (Wavelet) | Keep the default. The other methods are described in [Motion detection and correction](docs/MOTION.md#motion-correction-options). |
   | Bandpass | Which frequencies to keep | Default (0.008-0.2 Hz) | Keep the default. The list also offers 0.005-0.15 Hz and 0.01-0.5 Hz, and you can type in another band ([Choosing a bandpass](docs/CHOOSING_A_BANDPASS.md)). |
   | Short channels | Whether to remove the scalp signal recorded by short channels | Default (Automatic) | Keep the default. Unless your overrides file changes the setting, short channels are used whenever the montage selected in the recording software lists them. **The pipeline cannot tell whether they were plugged in.** If your montage lists short channels but they were not plugged in, choose No. |
   | Short-channel method | How the scalp signal is built from the short channels (not asked when short-channel regression is off) | Default (Nearest short channel) | Keep the default. The last option writes three versions side by side (nearest, average and principal components), each in its own subfolder of the output folder. |
   | Accelerometers | Whether to regress accelerometer and gyroscope motion out of the signal | Default (Yes, when the recording has accelerometer data) | Keep the default. |
   | Device | Which system or file type made the recordings | Default (Detect from the files) | Keep the default. |
   | Compile data info | Whether to combine all scans into one `.mat` file, and whether to write a report of removed channels | 0 (no) for both | Keep the defaults. You can do either later with `compileOnly.m` or `channelLossOnly.m`. |
   | Trimming | Whether to cut the start of each recording | Default (No trim) | Keep the default, and cut your analysis windows after preprocessing. |
   | Folder window | Where your data are | nothing | Pick the folder that holds all your data. |

   <details>
   <summary>Here are some reasons you might change a default</summary>

   - **Study Info:** A prefix helps when the data folder also holds folders that are not data (for example `probes/` or `QC/`). The compile step also needs a prefix.
   - **Motion correction:** Targeted PCA changes the data only inside motion-flagged segments. The spatial PC filter removes the part of the signal shared across the whole head, and needs channel coordinates and wide head coverage. No correction gives an uncorrected version to compare against. See [Comparing motion-correction methods](docs/MOTION.md#comparing-motion-correction-methods).
   - **Short channels:** I recommend recording and using short channels whenever possible ([Short channels and accelerometers](docs/SHORT_CHANNELS_AND_ACCELEROMETERS.md)). Choose No when the montage defines short channels but the short-channel optodes were not attached. Choose Yes when every scan should have short channels. A scan without them is then not processed: the scan gets an error, no output is saved for that scan, and the other scans continue. The error appears in the Command Window during the run, and the scan is listed again under `Scans with errors` at the end. With Automatic, such a scan is processed without the regression, with no error, and the reason is recorded in the scan's `ssrInfo`.
   - **Bandpass:** The 0.01-0.5 Hz band is the most common in published fNIRS work, and the 0.005-0.15 Hz band keeps slower signals. Running a second band as a sensitivity check is one option, because the choice changes how much slow drift and fast noise stay in the data ([Choosing a bandpass](docs/CHOOSING_A_BANDPASS.md)).
   - **Short-channel method:** The published options are compared in [Short channels and accelerometers](docs/SHORT_CHANNELS_AND_ACCELEROMETERS.md). The side-by-side option takes three times as long.
   - **Accelerometers:** No gives a version without accelerometer regression to compare against.
   - **Device:** Choosing a system yourself makes the pipeline use one reader, for example `.snirf` only when a folder also holds a `.nirs` file.
   - **Compile data info:** Compiling puts every scan into one file for group analyses. The channel report shows how many channels each subject lost.
   - **Trimming:** Trimming helps when a long stretch before the task (for example a recording left running for minutes before the task started) is unlike the rest, because several steps use the whole recording. Leave at least 10 s before the first trigger ([Trimming](docs/RUNNING.md#trimming)).

   </details>

10. **Recommended: Check whether every scan was processed.** The Command Window shows `Preprocessing N scans`, one line per scan, a summary such as `Done: 40 processed, 2 no data`,
    and a table of every scan's status. A scan that fails is listed with its error, and the others are still processed.
11. **Recommended: Check the quality.** Running `T = compileQCReports('/path/to/data/PreProcessedFiles'); disp(T)` puts every scan's quality summary in one
    table. Then check what is left in the channels you will analyze ([Removed channels and ROIs](docs/OUTPUTS.md#removed-channels-and-rois)).
12. To analyze the data, load the `_preprocessed_nonoisych.mat` files ([Using the outputs](docs/OUTPUTS.md)).

## Preprocessing steps

An fNIRS system shines near-infrared light into the head from **sources** and measures how much comes back at **detectors** a few
centimeters away. Each source-detector pair is a **channel**, measured at two wavelengths of light. Changes in the returning light follow
changes in blood oxygenation in the tissue under the channel, which is what you want. But the raw signal also contains slow drift, the
heartbeat, breathing, slow blood-pressure waves (Mayer waves), blood flow in the scalp, and artifacts from movement. Preprocessing removes
as much of that as possible and converts light into hemoglobin. This pipeline runs the following steps, in this order. All of them run
automatically during step 9 of the Quick start:

![Ten preprocessing steps in order: read the recording, remove bad channels, optical density, motion correction, bandpass filter, accelerometer regression (some recordings only), short-channel regression (some recordings only), conversion to HbO and HbR, z-scored copy, save. The figure lists the default and the other options for motion correction (default wavelet), the bandpass (default 0.008-0.2 Hz), accelerometer regression and short-channel regression.](docs/images/preprocessing_steps.png)

**Script for each step.** [`runNIRSPreproc`](toolbox/runNIRSPreproc.m) runs all of these steps in order. To read or change the code for a step, open the script listed in the table.
`runNIRSPreproc` opens the pop-ups and calls [`preprocessStudy`](toolbox/1_design_extract/preprocessStudy.m), which finds the scans and runs [`preprocessScan`](toolbox/1_design_extract/preprocessScan.m)
on each one. [`fNIRSFilterPipeline`](toolbox/4_filtering/fNIRSFilterPipeline.m) runs the steps from the conversion to optical density through the z-scored copy.

| Step | Script |
|---|---|
| Read the recording | [`extractNIRxData`](toolbox/1_design_extract/extractFuncs/extractNIRxData.m) (NIRScout), [`extractTechEnData`](toolbox/1_design_extract/extractFuncs/extractTechEnData.m) (`.nirs`), [`snirfExtract`](toolbox/1_design_extract/extractFuncs/snirfExtract.m) (`.snirf`) |
| Remove bad channels | [`removeBadChannels`](toolbox/3_removeNoisy/removeBadChannels.m) |
| Convert to optical density | [`hmrIntensity2OD`](toolbox/4_filtering/raw_OD_concentration/hmrIntensity2OD.m) |
| Correct motion | [`hmrMotionCorrectWavelet`](toolbox/4_filtering/motionCorrs/hmrMotionCorrectWavelet.m) (default). The other methods are in [Motion detection and correction](docs/MOTION.md#motion-correction-options). |
| Bandpass filter | [`hmrBandpassFilt`](toolbox/4_filtering/motionCorrs/hmrBandpassFilt.m) |
| Regress out accelerometers | [`auxMotionRegressors`](toolbox/4_filtering/motionCorrs/auxMotionRegressors.m), [`hmrAuxRegress`](toolbox/4_filtering/motionCorrs/hmrAuxRegress.m) |
| Regress out short channels | [`findShortChannels`](toolbox/4_filtering/findShortChannels.m), [`shortSeparationRegression`](toolbox/4_filtering/motionCorrs/shortSeparationRegression.m) |
| Convert to HbO and HbR | [`hmrOD2Conc`](toolbox/4_filtering/raw_OD_concentration/hmrOD2Conc.m) |
| Make a z-scored copy | [`fNIRSFilterPipeline`](toolbox/4_filtering/fNIRSFilterPipeline.m) |
| Save the outputs and the quality report | [`preprocessScan`](toolbox/1_design_extract/preprocessScan.m), [`fnirsQualityReport`](toolbox/5_qualityControl/fnirsQualityReport.m) |

<details>
<summary>The steps in text</summary>

- Reads the recording and its triggers (markers sent during the task), whatever the system and file type.
- Removes bad channels. A channel is set aside if its detector was saturated (received too much light) for 2 s or more, or if its
  signal looks like noise rather than physiology. The noise test is QCoD, which uses the fact that a clean channel's power is
  concentrated at low frequencies. Shorter gaps are filled in.
- Converts the signal to optical density, which is the log of each channel's light relative to its own average. This puts all
  channels on one scale, and the corrections below work on the optical density.
- Corrects motion. Head movement shifts the optodes against the skin and creates spikes and steps. The default, wavelet correction,
  removes sudden outlying changes while keeping slower ones.
- Bandpass filters the signal (0.008-0.2 Hz by default). The filter removes slow drift below the band and fast noise, such as the
  heartbeat, above the band.
- Removes measured motion in NIRSport2 recordings with accelerometers, by regressing out the part of the signal that follows the
  accelerometer and gyroscope.
- Removes scalp signal when the montage has short channels, unless this step is turned off. Short channels (about 8 mm) see mostly the scalp,
  so their signal is regressed out of each nearby regular channel.
- Converts optical density to changes in hemoglobin. Oxygenated and deoxygenated blood absorb the two wavelengths of light by different
  amounts, so comparing the two wavelengths shows how much each kind of hemoglobin changed (the modified Beer-Lambert law). The result is
  oxyhemoglobin (HbO), deoxyhemoglobin (HbR) and their sum (HbT). These are changes relative to the recording's average, not absolute amounts.
- Also z-scores each channel (scales each channel to mean 0, SD 1) in a separate copy.
- Saves two versions of each scan (one with all channels and one with noisy channels removed), a quality report, and the triggers
  as an `events.tsv`.

</details>

Every setting is in `settings/defaults.json`, and [Parameters, options and sources](docs/PARAMETERS.md) gives the source of each value. To see these steps on one of
your own scans, run `toolbox/helperScripts/practiceProcess.m`.

## Pages

The rest of the guide is grouped by task. The first three groups are in the order a new user would need them.

### Prepare the data and run the pipeline

| Page | Contents |
|---|---|
| [Data organization](docs/DATA_ORGANIZATION.md) | Explains the three supported folder layouts and the tools for checking the data. |
| [Checking triggers and building a segmentation sheet](docs/TRIGGERS.md) | Explains how to check triggers and build a segmentation sheet. Optional if you are not using triggers yet. |
| [Writing a trigger spec](docs/TRIGGER_SPEC.md) | Gives the format of the file that lists expected triggers and defines segments, and explains the pop-ups that build the file. Optional. |
| [Running the pipeline](docs/RUNNING.md) | Explains the pop-ups, the run options, trimming and the helper scripts. |
| [Using the outputs](docs/OUTPUTS.md) | Describes the output files and how to analyze them. |
| [Troubleshooting](docs/TROUBLESHOOTING.md) | Lists common problems and their fixes. |

### Choose settings for a study

| Page | Contents |
|---|---|
| [Setting up a new study](docs/NEW_STUDY.md) | Explains how to set up a new study and how settings and overrides work. |
| [Short channels and accelerometers](docs/SHORT_CHANNELS_AND_ACCELEROMETERS.md) | Explains how short channels and accelerometers are used. |
| [Motion detection and correction](docs/MOTION.md) | Describes motion detection and the correction options, and compares the methods on real data. |
| [Choosing a bandpass](docs/CHOOSING_A_BANDPASS.md) | Explains how to choose a bandpass. |
| [Conversation studies](docs/CONVERSATION_STUDIES.md) | Covers the choices that matter more when people talk. |

### Check and report results

| Page | Contents |
|---|---|
| [Optional ISC checks](docs/OPTIONAL_ISC_CHECKS.md) | Lists the optional tools for checking an ISC or partner-coupling result, none of which run during preprocessing. |
| [Reporting preprocessing in a paper](docs/REPORTING.md) | Gives text for describing the preprocessing in a paper, and says where to find channel numbers and positions. |

### Look up details

| Page | Contents |
|---|---|
| [Glossary](docs/GLOSSARY.md) | Defines the terms used in this guide. |
| [Parameters, options and sources](docs/PARAMETERS.md) | Gives the value and source of every setting. |
| [Method notes](docs/METHOD_NOTES.md) | Gives the reasons behind edge handling and the accelerometer regression. |
| [Comparison with Homer2, Homer3 and AnalyzIR](docs/TOOLBOX_COMPARISON.md) | Explains how the logic and default settings of the four differ, and why this pipeline cleans the signal before computing synchrony. |
| [Bug fixes and changes](docs/CHANGES.md) | Lists the bug fixes, added features and removed options since the lab's earlier code. |
| [Reference](docs/REFERENCE.md) | Collects material for experts and for maintaining the code. |

## Credit and license

This pipeline builds on code by Ashley Binnquist ([fNIRSpreProcessing](https://github.com/abinnquist/fNIRSpreProcessing)) and Shannon Burns
([preprocessingfNIRS](https://github.com/smburns47/preprocessingfNIRS)). The short-channel regression is based on `hmrSSR.m` by NIRx Medical Technologies. The code is released under the MIT license (`LICENSE`). Included third-party
code is listed in `THIRD_PARTY_NOTICES.md`. This software is for research use and is not approved for clinical use (see the Homer2 license in
`licenses/`). To cite this software, see `CITATION.cff`.

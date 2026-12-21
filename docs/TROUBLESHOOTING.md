# Troubleshooting

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

| Message or symptom | Meaning and fix |
|---|---|
| `The folders do not match the design you specified` | A group has the wrong number of subjects, or a subject has the wrong number of scans. The message lists each one. Often a false start left an extra scan folder, so delete or move that folder. If the difference is real (a missed session), set the `preprocessStudy` option `allowCountMismatch = true` in a script. |
| `No scans found` | The data folder is wrong, or the prefix does not match the folder names. Leave the prefix blank to use every folder. |
| Scans reported as `exists` | Output from an earlier run is already there, so the scan was skipped. See the paragraph on rerunning in [Running the pipeline](RUNNING.md). |
| Scans reported as `no data` | The folder has no raw files the pipeline recognizes, or the wrong device was chosen. Use "Detect from the files". |
| `Scan ... does not contain a probeInfo object` | NIRScout / NIRSport1 data need the `*_probeInfo.mat` file in the scan folder. |
| `number of data channels in hdr file does not match ... probeInfo` | The probeInfo file belongs to a different montage. Copy the right one (from a scan recorded with the same cap) into the folder. |
| `SSR requested but no channels shorter than 15 mm` | Short-channel regression was set to "yes", but the probe has no short channels. This scan was not processed, and the other scans were not affected. Use "automatic" or "no" to process the scan without the regression. |
| A scan's status says `Recording too short` | The recording, after any trimming, is shorter than one cycle of the high-pass cutoff (125 s at 0.008 Hz), so the filter cannot be applied. Check that the file holds the full session. The rest of the run carries on. |
| MATLAB exits with `Xvfb was unable to start` on a cluster node | MATLAB could not open a figure because the node lacks its display libraries. Preprocessing itself draws no figures. Run the plotting scripts (`plotCheck`, `practiceProcess`) on your own computer or a graphical login, and set the environment variable `FNIRS_TEST_NO_FIGURES=1` to run `test_smoke` without them. |
| Very slow, or files not found, on Box | The files are only in the cloud. Make the folder available offline or copy the folder to your computer. |
| Results differ from Homer3 | This is expected, mainly because of the extinction-coefficient table ([Requirements in detail](REFERENCE.md#requirements-in-detail); [Comparison with Homer2, Homer3 and AnalyzIR](TOOLBOX_COMPARISON.md)). Also make sure Homer2/3 are not ahead of this toolbox on the MATLAB path. |
| Compile fails on scan names | Avoid scan folder names like `scan_1`, `scan_2` (use `scan1`, `scan2`). fNIRSpreProcessing had the same rule. |
| `pipelineParamsUsed` has no git commit | You ran a downloaded copy without git history. Clone the repo with git if you need the commit recorded. |

---

**← Return to [Using the outputs](OUTPUTS.md)**

**Continue to [Setting up a new study](NEW_STUDY.md) →**

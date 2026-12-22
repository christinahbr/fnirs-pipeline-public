# Glossary

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

| Term | Meaning |
|---|---|
| OD (optical density) | Light intensity converted to a log scale relative to the channel's mean. Most corrections work on this scale. |
| HbO, HbR, HbT (`oxy`, `deoxy`, `totaloxy`) | Oxy-, deoxy- and total hemoglobin concentration changes. |
| QCoD | The quartile coefficient of dispersion of a channel's spectrum. Low values mean a noise-like signal, and the channel is marked noisy. |
| Saturation | The detector received too much light. Long runs of saturation mark the channel noisy. |
| Uncertain channel | A channel with large residual jumps after correction. This second check was removed on 2026-12-02 (see [Bug fixes and changes](CHANGES.md)), and only older output has `_nouncertainch` files. |
| Wavelet correction | Motion correction that removes outlying wavelet coefficients (db2 wavelet, 1.5 × IQR). |
| Short channel, SSR | A short channel is about 8 mm long and measures mostly scalp. Short-channel regression (SSR) removes its signal from the long channels. |
| aux | Auxiliary channels; here, the accelerometer and gyroscope. |
| `motionCorr` | The name of the motion-correction method (see the table in [Running the pipeline](RUNNING.md)). |
| ISC | Inter-subject correlation measures how similar subjects' signals are over the same stimulus. |
| Group, subject, scan | A group is a dyad / triad recorded together (1 person for single-subject studies), and a scan is one recording. |
| Prefix | Optional text that all data folders start with, so other folders are ignored. |
| BIDS, `sub-`, `ses-`, `task-`, `run-`, `desc-` | [BIDS (Brain Imaging Data Structure)](https://bids.neuroimaging.io/) is the standard data organization. The other entries are the parts of a BIDS file name, which are subject, session, task, run, and (for outputs) a description. |
| Derivatives | The BIDS folder for processed data. |
| Trigger, segment | A trigger is a marker sent during the recording. A segment is a stretch of the recording to analyze, defined from triggers. |
| Source, detector, optode, channel | Sources emit light and detectors receive the light, and both are optodes. A channel is one source-detector pair. |
| Long channel | A regular channel (about 3 cm), deep enough to reach the cortex. |
| Z-score | Rescaling a signal to mean 0 and standard deviation 1. |
| GLM | A general linear model regresses the signal on the task design and gives a beta (effect size) per condition. |
| IQR | The interquartile range is the spread of the middle half of the values. |
| Mayer waves | Slow blood-pressure oscillations at about 0.1 Hz that appear in every channel. |
| Systemic signal | A change in blood flow from the body as a whole (heartbeat, breathing, blood pressure) rather than from brain activity. |
| Modified Beer-Lambert law | The formula that converts changes in optical density into changes in HbO and HbR. |
| Extinction coefficient | How strongly HbO or HbR absorbs light at a given wavelength. The conversion uses this value. |
| PPF (partial pathlength factor) | How much longer than the source-detector distance the light's path is inside the region where absorption changes. The partial pathlength factor equals the DPF (differential pathlength factor, the same ratio for all the tissue the light passes through) times a partial-volume factor. The conversion uses 6, which is an adult DPF with the partial-volume factor set to 1 ([Parameters](PARAMETERS.md)). |
| SCI (scalp coupling index) | Measures how clearly the heartbeat shows in a channel, as a check that the optode touches the skin. |
| ROI | A region of interest is the set of channels you analyze together. |
| LSL | Lab Streaming Layer is software that sends task markers to the recording. |

---

**← Return to [the list of pages](../README.md#pages)**

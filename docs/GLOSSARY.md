# Glossary

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

| Term | Meaning |
|---|---|
| OD (optical density) | It is light intensity converted to a log scale relative to the channel's mean. Most corrections work on this scale. |
| HbO, HbR, HbT (`oxy`, `deoxy`, `totaloxy`) | These are oxy-, deoxy- and total hemoglobin concentration changes. |
| QCoD | It is the quartile coefficient of dispersion of a channel's spectrum. Low values mean a noise-like signal, and the channel is marked noisy. |
| Saturation | It means the detector received too much light. Long runs of it mark the channel noisy. |
| Uncertain channel | It was a channel with large residual jumps after correction. This second check was removed on 2026-12-02 (see [Using the outputs](OUTPUTS.md)), and only older output has `_nouncertainch` files. |
| Wavelet correction | It is motion correction that removes outlying wavelet coefficients (db2 wavelet, 1.5 × IQR). |
| Short channel, SSR | A short channel is about 8 mm long and measures mostly scalp. Short-separation regression (SSR) removes its signal from the long channels. |
| aux | These are auxiliary channels, which here are the accelerometer and gyroscope. |
| `motionCorr` | It is the name of the motion-correction method (see the table in [Running the pipeline](RUNNING.md)). |
| ISC | Inter-subject correlation measures how similar subjects' signals are over the same stimulus. |
| Group, subject, scan | A group is a dyad / triad recorded together (1 person for single-subject studies), and a scan is one recording. |
| Prefix | It is optional text that all data folders start with, so other folders are ignored. |
| BIDS, `sub-`, `ses-`, `task-`, `run-`, `desc-` | BIDS is the standard data organization. The other entries are the parts of a BIDS file name, which are subject, session, task, run, and (for outputs) a description. |
| Derivatives | It is the BIDS folder for processed data. |
| Trigger, segment | A trigger is a marker sent during the recording. A segment is a stretch of the recording to analyze, defined from triggers. |
| Source, detector, optode, channel | Sources emit light and detectors receive it, and both are optodes. A channel is one source-detector pair. |
| Long channel | It is a regular channel (about 3 cm), deep enough to reach the cortex. |
| Z-score | It means rescaling a signal to mean 0 and standard deviation 1. |
| GLM | A general linear model regresses the signal on the task design and gives a beta (effect size) per condition. |
| IQR | The interquartile range is the spread of the middle half of the values. |
| Mayer waves | They are slow blood-pressure oscillations at about 0.1 Hz that appear in every channel. |
| Systemic signal | It is a change in blood flow from the body as a whole (heartbeat, breathing, blood pressure) rather than from brain activity. |
| Modified Beer-Lambert law | It is the formula that converts changes in optical density into changes in HbO and HbR. |
| Extinction coefficient | It says how strongly HbO or HbR absorbs light at a given wavelength, and it is used in the conversion. |
| PPF (partial pathlength factor) | It says how much longer than the source-detector distance the light's path through the head is. It is used in the conversion (6 here). |
| SCI (scalp coupling index) | It measures how clearly the heartbeat shows in a channel, as a check that the optode touches the skin. |
| ROI | A region of interest is the set of channels you analyze together. |
| LSL | Lab Streaming Layer is software that sends task markers to the recording. |

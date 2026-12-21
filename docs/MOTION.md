# Motion detection and correction

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

Every value named here is a setting in `settings/defaults.json`; sources are in [Parameters, options and sources](PARAMETERS.md).

## Choosing a motion-correction method

![When to consider each motion-correction method, with spikes left (SD) and shared signal removed (ISC). Wavelet, the default: most analyses, including ISC and partner synchrony; 4.4 and .031. Targeted PCA: motion comes in a few clear bursts and the rest of the signal should stay unchanged; 19.2 and .010. TDDR: checking that a result does not depend on wavelet correction; 16.9 and .060. CBSI: HbO is the only outcome, and motion moves HbO and HbR in the same direction; 16.4 and .110. Spatial PC filter: the cap has no short channels and the signal of interest is limited to a few regions; 24.5 and .228. None: showing how much correction changes a result; 20.8 and 0.](images/motion_choice.png)

## Motion detection (flags, not correction)

`flagMotionWindows` marks samples where the optical density jumps, using Homer's detector (`hmrMotionArtifactByChannel`; Huppert et al., 2009). A jump is a change, within `tMotion` seconds, larger than `stdThresh` times the SD of the sample-to-sample difference, or larger than `ampThresh` in optical-density units. The `tMask` seconds around each jump are flagged too. The settings are in the `motionDetection` section of `settings/defaults.json`. Flags are used for quality control, for sensitivity analyses and to tell targeted PCA where to work. Flagging itself corrects nothing.

- The default thresholds (5 SD, 2 OD units, and 1 s for both tMotion and tMask) are the values inherited from preprocessingfNIRS and fNIRSpreProcessing, the two pipelines this toolbox grew out of. Homer3's documentation gives typical ranges of 0.1-0.5 s for tMotion, 0.5-1 s for tMask, 5-20 for the SD criterion and 0.01-0.3 for the amplitude criterion. An amplitude of 2 OD units is a roughly 7-fold change in intensity, so that criterion is rarely reached and detection is driven by the SD criterion. If you want the amplitude criterion to take effect, I suggest setting `motionDetection.ampThresh` within Homer's range.
- **Detection runs on unfiltered optical density.** The thresholds are relative to the SD of the sample-to-sample difference. A low-pass filter shrinks that SD, so many more samples would cross the threshold after filtering.

## Motion correction options

Methods are chosen by name, in the pop-up or as `motionCorrection.method` (since 2026-12-07; numbers are not accepted).

- **Wavelet (`'wavelet'`)** is the default. Wavelet correction removes wavelet coefficients beyond 1.5 × the interquartile range (db2; Molavi & Dumont, 2012).
- **Targeted PCA (`'tpca'`)** runs PCA on the motion segments in optical density (Yücel et al., 2014). Motion is detected on the same data, and each channel is corrected inside its own motion windows.
- **TDDR (`'tddr'`)** repairs the temporal derivative of the optical density (Fishburn et al., 2019). The signal below 0.5 Hz is differentiated, samples whose derivative is an outlier are down-weighted with Tukey's biweight, and the corrected derivative is integrated back; the part above 0.5 Hz is added back unchanged. The method has no settings and runs on every channel in use, using the authors' reference code unchanged (`toolbox/4_filtering/motionCorrs/TDDR/`).
- **CBSI (`'cbsi'`)** uses the negative correlation of HbO and HbR to remove motion (Cui, Bray & Reiss, 2010) and has no free parameters.
- **Short-channel regression only (`'ssrOnly'`)** runs short-channel regression without other correction.
- **None (`'none'`)** skips the motion-correction step. Short-channel and accelerometer regression still follow their own settings.
- **Spatial PC filter (`'spatialPC'`)** is not a motion correction as such. The filter removes the global part of the signal, the part shared across the whole head (Zhang, Noah & Hirsch, 2016). The filter runs after conversion, on HbO and HbR separately, over the active long channels. The spatial pattern of each principal component is smoothed with a Gaussian (sigma = 50 degrees of arc on a sphere centered at the anterior commissure), and the signal rebuilt from the smoothed patterns is subtracted. The paper does not state the kernel's scaling; here each channel's weights sum to 1. The filter needs wide head coverage, at least 3 long channels left after screening, and channel coordinates from a probeInfo file (the NIRx file that describes the probe layout). Distances are measured from the coordinate origin, which the paper places at the anterior commissure. In the NIRx probeInfo files checked, the channel coordinates (`coords_c3`) are in cm and track the MNI coordinates closely (r of 0.99-1 per axis), differing by about 1 cm on average. Because the MNI origin is the anterior commissure, the origin of these files is a close approximation to the paper's origin rather than an exact match.

## Removed legacy options

These two methods were options in earlier versions and **can no longer be chosen**. Choosing either one stops the run with an error.
They are described here so that older outputs can be understood.

- **Legacy PCA (`'legacyPCA'`), removed 2026-11-24.** Legacy PCA had been kept only to reproduce old output. The method ran on raw intensity, pooled the motion segments of all channels, and then put the corrected data back into each channel's own motion windows, using row positions in the pooled data. For a channel flagged in only some of the motion events, those positions pointed to the wrong rows.
- **Baseline volatility (`'baselineVolatility'`), removed 2026-12-20.** The method rescaled each flagged segment to the whole-channel SD and
  re-leveled the segment to the mean of all earlier data, then shifted the following data (from Burns's `BaselineVolatilityCorrection.m`). Burns (2020)
  describes the step in her dissertation. The code found the flagged
  segments the same way as Homer's spline correction (Scholkmann et al., 2010), which also re-levels each corrected segment to the data
  before it. The method ran on raw intensity, so short-channel and accelerometer regression were skipped with it, and the method was never
  measured on real data. Old outputs made with this option can be reproduced only with fNIRSpreProcessing.

## Comparing motion-correction methods

I ran every method on the same recordings to see how many motion spikes each one leaves and how much shared signal each one removes.

**The data**

- 80 undergraduates, recorded between Fall 2024 and Fall 2025, each watching the same seven videos (about 4.5 to 6 minutes each; 79 or 80 people per video)
- NIRSport2, about 5 samples per second, 40 regular and 8 short channels
- HbO in the regular channels, in the default 0.008-0.2 Hz band
- No short-channel or accelerometer regression, so the differences come from the motion correction alone

**The two measures**

- **Spikes left:** the largest jump between neighboring samples, in SDs of that channel's jumps. The value is the median over channels, averaged over people, and measured before the 0.008-0.2 Hz band is applied (0.004-1.2 Hz).
- **Shared signal removed:** the ISC (leave-one-out, averaged over videos) of the part a method takes out, meaning the uncorrected signal minus the corrected signal. People move at different times, so removed artifacts should not correlate across people. A correction that removed only artifacts would sit at 0.

![Spikes left after correction against shared signal removed. Wavelet leaves the fewest spikes (4.4 SD) and removes little shared signal (0.031). Targeted PCA (19.2 SD, 0.010), TDDR (16.9 SD, 0.060) and CBSI (16.4 SD, 0.110) leave more spikes. The spatial PC filter leaves the most spikes (24.5 SD) and removes the most shared signal (0.228). No correction is at 20.8 SD and 0.](images/motion_methods_measured.png)

**Why the spatial PC filter can leave more spikes than no correction.** The largest jump was 24.5 SD after the filter and 20.8 SD without correction, and was larger after the filter in 68 of the 80 scans. The filter does not look for motion. Two effects could explain the increase:

- **Spikes can spread between channels.** The filter subtracts a weighted average of all channels from each channel. A spike in one channel is part of that average, so the subtraction can leave a smaller, inverted copy of the spike in the other channels.
- **The same spike can look larger.** Spikes are measured in SDs of each channel's own jumps. Removing the signal shared across the head can make ordinary jumps smaller, so a spike that stays is larger relative to them.

This test does not show how much each effect contributes.

| Method | Spikes left (SD) | ISC of the removed part | Videos with p < .05 | ISC after correction |
|---|---|---|---|---|
| None | 20.8 | - | - | 0.175 |
| Wavelet (default) | 4.4 | 0.031 | 7 of 7 | 0.195 |
| Targeted PCA | 19.2 | 0.010 | 4 of 7 | 0.180 |
| TDDR | 16.9 | 0.060 | 7 of 7 | 0.207 |
| CBSI | 16.4 | 0.110 | 7 of 7 | 0.199 |
| Spatial PC filter | 24.5 | 0.228 | 7 of 7 | 0.089 |

The p values are one-sided, from 100 circular shifts, and count videos in which the removed part is more similar across people than chance.

**Reading the results**

- **Shared signal is not always brain signal.** Scalp blood flow and breathing can also be shared by people watching the same video. The spatial PC filter is designed to remove signal that is widespread across the head, so a high value is expected. This test cannot say how much of the removed signal came from the brain.
- **A higher ISC after correction is not proof of a better correction.** ISC can rise because noise was removed or because the method makes signals more alike.
- **This is one dataset**, with people sitting still and watching videos. The order could differ for conversations, where people move and talk.
- **TDDR was run with a port of AnalyzIR's version**, which differs slightly from the authors' reference code included here.

The next figure groups the methods by the part of the recording each one changes, according to its source paper or code. The order is approximate.

![Methods grouped by the part of the recording each one changes: only flagged segments (targeted PCA), outlying parts of the whole recording (wavelet, TDDR), or every sample (spatial PC filter, CBSI)](images/motion_methods_design.png)

---

**← Return to [Short channels and accelerometers](SHORT_CHANNELS_AND_ACCELEROMETERS.md)**

**Continue to [Choosing a bandpass](CHOOSING_A_BANDPASS.md) →**

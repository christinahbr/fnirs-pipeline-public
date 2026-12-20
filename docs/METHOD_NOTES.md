# Method notes

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

This document explains why some steps work the way they do. Every value named here is a setting in `datasets/defaults.json`; sources are in [Parameters, options and sources](PARAMETERS.md).

## Handling recording edges

A filter has no data before the first sample or after the last, so the first and last stretch of a filtered recording are distorted. In a Monte Carlo test with white noise through this pipeline's default filter (300 runs), variance relative to the interior was 1.77 in the first 10 s, 1.27 at 10-20 s, 1.15 at 20-30 s and 1.06 at 30-40 s, then about 1. Real data with drift may take longer. Nastase et al. (2019) recommend removing the first 10 s of each epoch and warn that transients may last considerably longer. Lower high-pass cutoffs give longer transients.

For ISC (inter-subject correlation) and partner-coupling analyses, I recommend this protocol:

1. **Filter the whole recording, then cut the analysis window.** Never filter a cut window on its own. A filter needs data on both sides of each sample, so filtering is better done on continuous than on cut data, especially for high-pass filters (Widmann et al., 2015; [Parameters, options and sources](PARAMETERS.md) [45]).
2. **Do not add custom padding.** `filtfilt`'s default padding is used.
3. **Trim at most 10 s** at each end of an analysis window (`isc.edgeSec`).
4. **Report results at several trims.** Use the chosen trim plus 0, 5 and 10 s (`isc.edgeTrimSensitivitySec`).
5. **Repeat the analysis without windows that start within 10 s of the recording start** (`isc.nearStartExcludeSec`), and list the excluded scans.

The [edge checks](OPTIONAL_ISC_CHECKS.md#edge-checks-iscedgesensitivity-and-dyadedgesensitivity) run items 1, 3, 4 and 5 for group ISC and partner coupling.

## Motion detection (flags, not correction)

`flagMotionWindows` marks samples where the optical density jumps, using Homer's detector (`hmrMotionArtifactByChannel`; Huppert et al., 2009). A jump is a change, within `tMotion` seconds, larger than `stdThresh` times the SD of the sample-to-sample difference, or larger than `ampThresh` in optical-density units. The `tMask` seconds around each jump are flagged too. The settings are in the `motionDetection` section of `datasets/defaults.json`. Flags are used for quality control, for sensitivity analyses and to tell targeted PCA where to work. Flagging itself corrects nothing.

- The default thresholds (5 SD, 2 OD units, and 1 s for both tMotion and tMask) are the values inherited from preprocessingfNIRS and fNIRSpreProcessing, the two pipelines this toolbox grew out of. Homer3's documentation gives typical ranges of 0.1-0.5 s for tMotion, 0.5-1 s for tMask, 5-20 for the SD criterion and 0.01-0.3 for the amplitude criterion. An amplitude of 2 OD units is a roughly 7-fold change in intensity, so that criterion is rarely reached and detection is driven by the SD criterion. If you want the amplitude criterion to take effect, I suggest setting `motionDetection.ampThresh` within Homer's range.
- **Detection runs on unfiltered optical density.** The thresholds are relative to the SD of the sample-to-sample difference. A low-pass filter shrinks that SD, so many more samples would cross the threshold after filtering.

## Motion correction options

Methods are chosen by name, in the pop-up or as `motionCorrection.method` (since 2026-12-07; numbers are not accepted).

- **Wavelet (`'wavelet'`)** is the default. Wavelet correction removes wavelet coefficients beyond 1.5 × the interquartile range (db2; Molavi & Dumont, 2012).
- **Targeted PCA (`'tpca'`)** runs PCA on the motion segments in optical density (Yücel et al., 2014). Motion is detected on the same data, and each channel is corrected inside its own motion windows.
- **TDDR (`'tddr'`)** repairs the temporal derivative of the optical density (Fishburn et al., 2019). The signal below 0.5 Hz is differentiated, samples whose derivative is an outlier are down-weighted with Tukey's biweight, and the corrected derivative is integrated back; the part above 0.5 Hz is added back unchanged. The method has no settings and runs on every channel in use, using the authors' reference code unchanged (`toolbox/4_filtering/motionCorrs/TDDR/`).
- **Legacy PCA (`'legacyPCA'`)** has been removed. Legacy PCA was kept only to reproduce old output. The method runs on raw intensity, pools the motion segments of all channels, and then puts the corrected data back into each channel's own motion windows, using row positions in the pooled data. For a channel flagged in only some of the motion events, those positions point to the wrong rows.
- **Baseline volatility (`'baselineVolatility'`)** was removed on 2026-12-20. The method rescaled each flagged segment to the whole-channel SD and
  re-leveled the segment to the mean of all earlier data, then shifted the following data (from Burns's `BaselineVolatilityCorrection.m`). Burns (2020)
  describes the step in her dissertation without citing a source, and no published paper describes the method. The code found the flagged
  segments the same way as Homer's spline correction (Scholkmann et al., 2010), which also re-levels each corrected segment to the data
  before it. The method ran on raw intensity, so short-channel and accelerometer regression were skipped with it, and the method was never
  measured on real data. Old outputs made with this option can be reproduced only with fNIRSpreProcessing.
- **CBSI (`'cbsi'`)** uses the negative correlation of HbO and HbR to remove motion (Cui, Bray & Reiss, 2010) and has no free parameters.
- **Short-channel regression only (`'ssrOnly'`)** runs short-channel regression without other correction.
- **None (`'none'`)** skips the motion-correction step. Short-channel and accelerometer regression still follow their own settings.
- **Spatial PC filter (`'spatialPC'`)** is not a motion correction as such. The filter removes the global part of the signal, the part shared across the whole head (Zhang, Noah & Hirsch, 2016). The filter runs after conversion, on HbO and HbR separately, over the active long channels. The spatial pattern of each principal component is smoothed with a Gaussian (sigma = 50 degrees of arc on a sphere centered at the anterior commissure), and the signal rebuilt from the smoothed patterns is subtracted. The paper does not state the kernel's scaling; here each channel's weights sum to 1. The filter needs wide head coverage, at least 3 long channels left after screening, and channel coordinates from a probeInfo file (the NIRx file that describes the probe layout). Distances are measured from the coordinate origin, which the paper places at the anterior commissure. In the NIRx probeInfo files checked, the channel coordinates (`coords_c3`) are in cm and track the MNI coordinates closely (r of 0.99-1 per axis), differing by about 1 cm on average. Because the MNI origin is the anterior commissure, the origin of these files is a close approximation to the paper's origin rather than an exact match.

### How conservative or liberal the methods are

The first figure compares the methods that were run on one dataset (29 video-viewing scans). Each method is placed by how many spikes remain after correction and by how much shared signal the correction removed. Shared signal is the part of the removed signal that is still correlated across people, so a correction that removed only artifacts would sit at 0.

![Spikes left after correction against shared signal removed, for no correction, targeted PCA, wavelet and TDDR](images/motion_methods_measured.png)

The spatial PC filter and CBSI were not run on these data. The second figure places every method by which part of the recording the method changes, according to its source paper or code. The order is approximate.

![Methods grouped by what each one changes: only flagged segments, outlying parts of the whole recording, or every sample](images/motion_methods_design.png)

## Accelerometers and gyroscopes

The regression uses every working sensor channel plus one motion-energy series per sensor (the norm of the first difference) as regressors. They are z-scored, bandpass-filtered like the optical data, and reduced by PCA to at most 8 components (95% of the variance). They are fitted by ordinary least squares to each measurement (one channel at one wavelength) in optical density. This happens after the bandpass and before short-channel regression, so the short channels are cleaned of motion too. The regression is skipped when sensor data are missing, all zero or the wrong length, or when the motion correction is `'cbsi'`; the reason is recorded in the output variable `auxInfo`. To turn the regression off, set the run option `useAux = false` (see `preprocessStudy`).

NIRSport2 / Aurora files (Aurora 2023.9 and 2025.2) store the sensors as follows:

- Channel names are `ACCEL_X_1` ... `GYRO_Z_2`, `ACCEL_X` ... `GYRO_Z` with no set number (read as set 1), or the older `accelerometer_1_x`. Channels are matched by name, whatever the Aurora version.
- One sensor set gives 6 channels and two give 12. With the accelerometer off (`use_accelerometer: false` in `*_config.json`), there are no sensor groups in the `.snirf` and a zero `aux` vector in the `.nirs`.
- Recordings with two sets still report `ndevices: 1`. The two sets run on separate clocks of about 100 Hz.
- The `.nirs` copy is resampled to the optical rate (samples × 4 × 3: accelerometer 1, gyroscope 1, accelerometer 2, gyroscope 2). Resampling smooths brief rotations, so when a recording has both files, the sensor channels are read from the `.snirf` file.

A sensor set that is absent, constant or all NaN is ignored, which gives the same regressors as a recording with one set. A sensor that records only noise cannot be detected automatically, so I recommend checking the sensors by hand ([Short channels and accelerometers](SHORT_CHANNELS_AND_ACCELEROMETERS.md)).

---

**← Return to [Reference](REFERENCE.md)**

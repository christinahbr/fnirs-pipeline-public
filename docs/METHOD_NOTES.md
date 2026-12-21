# Method notes

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

This document explains why some steps work the way they do. Every value named here is a setting in `settings/defaults.json`; sources are in [Parameters, options and sources](PARAMETERS.md).

## Handling recording edges

A filter has no data before the first sample or after the last, so the first and last stretch of a filtered recording are distorted. In a Monte Carlo test with white noise through this pipeline's default filter (300 runs), variance relative to the interior was 1.77 in the first 10 s, 1.27 at 10-20 s, 1.15 at 20-30 s and 1.06 at 30-40 s, then about 1. Real data with drift may take longer. Nastase et al. (2019) recommend removing the first 10 s of each epoch and warn that transients may last considerably longer. Lower high-pass cutoffs give longer transients.

![Two orders of filtering and cutting. When the whole recording is filtered first, the distorted edges stay outside the analysis windows. When windows are cut first and then filtered, the distorted edges fall inside each window.](images/filter_then_cut.png)

For ISC (inter-subject correlation) and partner-coupling analyses, I recommend this protocol:

1. **Filter the whole recording, then cut the analysis window.** Never filter a cut window on its own. A filter needs data on both sides of each sample, so filtering is better done on continuous than on cut data, especially for high-pass filters (Widmann et al., 2015; [Parameters, options and sources](PARAMETERS.md) [45]).
2. **Do not add custom padding.** `filtfilt`'s default padding is used.
3. **Trim at most 10 s** at each end of an analysis window (`isc.edgeSec`).
4. **Report results at several trims.** Use the chosen trim plus 0, 5 and 10 s (`isc.edgeTrimSensitivitySec`).
5. **Repeat the analysis without windows that start within 10 s of the recording start** (`isc.nearStartExcludeSec`), and list the excluded scans.

The [edge checks](OPTIONAL_ISC_CHECKS.md#edge-checks-iscedgesensitivity-and-dyadedgesensitivity) run items 1, 3, 4 and 5 for group ISC and partner coupling.

## Motion detection and correction

Motion detection, the correction options, the removed options and a comparison of the methods are on their own page, [Motion detection and correction](MOTION.md).

## Accelerometers and gyroscopes

The regression uses every working sensor channel plus one motion-energy series per sensor (the norm of the first difference) as regressors. They are z-scored, bandpass-filtered like the optical data, and reduced by PCA to at most 8 components (95% of the variance). They are fitted by ordinary least squares to each measurement (one channel at one wavelength) in optical density. This happens after the bandpass and before short-channel regression, so the short channels are cleaned of motion too. The regression is skipped when sensor data are missing, all zero or the wrong length, or when the motion correction is `'cbsi'`; the reason is recorded in the output variable `auxInfo`. To turn the regression off, set the run option `useAux = false` (see `preprocessStudy`).

NIRSport2 / Aurora files (Aurora 2023.9 and 2025.2) store the sensors as follows:

- Channel names are `ACCEL_X_1` ... `GYRO_Z_2`, `ACCEL_X` ... `GYRO_Z` with no set number (read as set 1), or the older `accelerometer_1_x`. Channels are matched by name, whatever the Aurora version.
- One sensor set gives 6 channels and two give 12. With the accelerometer off (`use_accelerometer: false` in `*_config.json`), there are no sensor groups in the `.snirf` and a zero `aux` vector in the `.nirs`.
- Recordings with two sets still report `ndevices: 1`. The two sets run on separate clocks of about 100 Hz.
- The `.nirs` copy is resampled to the optical rate (samples × 4 × 3: accelerometer 1, gyroscope 1, accelerometer 2, gyroscope 2). Resampling smooths brief rotations, so when a recording has both files, the sensor channels are read from the `.snirf` file.

A sensor set that is absent, constant or all NaN is ignored, which gives the same regressors as a recording with one set. A sensor that records only noise cannot be detected automatically, so I recommend checking the sensors by hand ([Short channels and accelerometers](SHORT_CHANNELS_AND_ACCELEROMETERS.md)).

---

**← Return to [the list of pages](../README.md#pages)**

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

## Order of the steps

The pipeline corrects motion in optical density, then filters the optical density, then regresses out accelerometer and short-channel
signals, and only then converts to HbO and HbR. Published studies differ on two points:

- **Motion correction before filtering.** Cooper et al. (2012), Brigadoi et al. (2014), Yücel et al. (2014) and Di Lorenzo et al.
  (2019) corrected motion before the bandpass filter, as this pipeline does. Fishburn et al. (2019) ran TDDR on optical density before
  conversion. Al-Omairi et al. (2023) also corrected motion in optical density first.
- **Filtering before or after conversion to HbO and HbR.** Cooper et al. (2012), Brigadoi et al. (2014) and Di Lorenzo et al. (2019)
  filtered optical density and then converted, as this pipeline does. Al-Omairi et al. (2023) converted first and filtered the
  concentrations, and the processing figure in Yücel et al. (2021, Fig. 3) also places the conversion before filtering. Conversion is a
  linear combination of the two wavelengths of the same channel, and Pinti et al. (2019) found no significant difference between
  filtering optical density and filtering concentrations.
- **Short-channel regression in optical density.** Yücel et al. (2015), Gagnon et al. (2012) and von Lühmann et al. (2020) regressed
  short channels from HbO and HbR, inside a GLM. This pipeline regresses each wavelength's optical density on the same wavelength of the
  short channel before conversion, because the analyses are not GLMs. None of these papers compared the two.
- **CBSI** works on HbO and HbR, so with `'cbsi'` the pipeline converts first (with the bandpass inside the conversion) and then
  corrects. Brigadoi et al. (2014) used the same order. Al-Omairi et al. (2023) ran CBSI on unfiltered concentrations and filtered
  afterwards.

Full references are in [Parameters, options and sources](PARAMETERS.md#references-all-checked-doi-resolved-on-crossref-unless-noted)
and on the [Motion detection and correction](MOTION.md) page.

## Removing the global signal

The global signal is the part of the signal shared across the montage. The pipeline offers one way to remove it, the spatial PC filter (`'spatialPC'`; Zhang, Noah & Hirsch, 2016), and the filter is not on by default. A second way, regressing the mean of all channels out of each channel, is not offered. Three checks shaped these choices.

- **Conversation data with short channels.** In hyperscanning recordings of conversations, the spatial PC filter removed far more of the HbO signal than short-channel regression did. The channels that lost the most to the filter were mostly not the channels that lost the most to short-channel regression, so most of what the filter removed was not the scalp signal that the short channels measure. Partner-synchrony maps agreed closely with and without short-channel regression, and much less closely with and without the global filter. The short channels themselves showed no synchrony specific to conversation partners. In these data, then, the global component carried signal shared between partners that the scalp signal did not explain.
- **Video-watching data.** In the comparison of motion-correction methods ([Comparing motion-correction methods](MOTION.md#comparing-motion-correction-methods)), the part the spatial PC filter removed was the most correlated across viewers of any method, and ISC after the filter was about half of ISC with no correction. A part removed only because of artifacts should not correlate across people, who move at different times. As noted there, this test cannot say how much of the removed signal came from the brain.
- **Published comparisons.** Klein et al. (2023) found that correction methods without short channels, the montage mean and a global-component filter, "tended to overcorrect the data", leaving negative correlations and negative responses in channels without activity. Both still improved on no correction. Yücel et al. (2021) note that removing a global component carries "the risk of removing brain activity".
- **Montage-mean regression.** A montage that covers only part of the head, such as prefrontal and parietal cortex, does not record a whole-head signal, so the mean of its channels is not a global signal in the sense used for fMRI. Where short channels were recorded, scalp physiology is already removed by short-channel regression, and the mean of the remaining channels contains shared brain signal. Regressing the mean out would therefore remove part of the synchrony being measured. An effect that appears in channels across the montage can be described as not specific to one region.

The spatial PC filter stays available for montages with wide head coverage. For data without short channels, one option these checks point to is reporting HbO without global removal, with HbR as a sensitivity analysis.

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

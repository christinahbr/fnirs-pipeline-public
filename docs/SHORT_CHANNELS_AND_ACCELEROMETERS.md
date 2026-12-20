# Short channels and accelerometers

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

**Short channels** (source-detector distance of about 8 mm) measure scalp blood flow rather than brain activity, and their signal can be
regressed out of the long channels (short-separation regression).

<table align="center"><tr><td align="center">
<img src="images/nirx_short_detector_clips.png" alt="A bundle of eight short detector clips that split from one standard detector cable" width="380"><br>
<sub>One standard detector is split into 8 short detector clips, allowing for 8 short-distance channels.<br>Image: NIRx.</sub>
</td></tr></table>

**By default the pipeline uses short channels whenever the cap has them** (`"ssr": {"doSSR": "auto"}`), as recommended for fNIRS
studies that record them (Yücel et al., 2021). Caps without short channels are processed without short-channel regression, and
`ssrInfo` says why.

> [!WARNING]
> **Check that the short-channel optodes were attached.** The pipeline decides which channels are short from the montage (probe) file
> selected in the recording software, not from what was on the cap. If a montage with short channels is selected, the recording contains
> data for the short channels even when no short-channel optodes were attached. This happened in one of my datasets. The short channels
> were not used, and the signals recorded for them were spurious, the result of how the detector that serves the short channels was
> handled. Regressing the long channels on signals like these removes something unrelated to the scalp. So when short-channel
> regression is on by default (`"auto"`), the run prints a notice after the first scan. The notice lists the short channels the montage
> defines and the ones being regressed out, and asks you to confirm the optodes were attached.
>
> - **Not attached:** stop the run and set `"ssr": {"doSSR": false}` in your study's overrides file.
> - **Attached:** set `"doSSR": true` to record that they were, and the notice is not shown.

At the end of the run, `short_channel_summary.csv` (in the output folder) lists every short channel across scans, with the share of scans
in which the short channel passed the channel screen, its median scalp-coupling index (heartbeat), and its median light level relative to the long
channels. If more than half of the short-channel recordings failed the screen, MATLAB warns that the montage may not match the
hardware. Passing the screen does not confirm that a short channel was attached.

The pop-up asks whether to do this:

- **Use the study setting** (the pop-up's default) follows whatever your study's overrides file says (`ssr.doSSR`). Without an
  overrides file, the default in `datasets/defaults.json` is used, which is automatic. Set the option once in the overrides file so every run of
  the study does the same.
- **Automatic** regresses them out when the probe has short channels. Recordings without short channels are processed without the regression, and `ssrInfo`
  records why.
- **Yes** always regresses them out. A scan with no short channels stops the run, so a probe problem is not missed.
- **No** never regresses them out.

In scripts this is `shortChannels = '' | 'auto' | 'yes' | 'no'` (`''` means the study setting, the default everywhere), or `ssr.doSSR`
(`true`, `false` or `"auto"`) in the overrides file. Choosing anything other than the study setting overrides the file for that run,
and the choice is recorded in `pipelineParamsUsed`.

The pipeline finds short channels in two ways:

- The first is the probe geometry. Any channel shorter than 15 mm (`ssr.shortThreshMM`) counts as short. Files store positions in
  different units (Aurora `.nirs` and `.snirf` files in mm, NIRx probeInfo files in cm, and the SNIRF standard also allows m). So the
  unit is read from the file and checked against the channel lengths. If the unit is missing or clearly wrong, the pipeline infers the unit from the
  channel lengths and shows a warning.
- The second is the NIRScout `.hdr` file, which lists the short detectors (`ShortBundles`, `ShortDetIndex`). Every channel on those
  detectors is treated as short whatever its stored position.

On the recordings this was tested on, both ways find the same channels. Short-separation regression runs only with the
motion-correction methods that work in optical density, which are `'spatialPC'`, `'wavelet'`, `'ssrOnly'`, `'none'` and `'tpca'`.
Wavelet, the default, is one of them, and `'none'` means no motion-correction step.

**Short channels are regressed out before the ISC rather than inside a model.** Studies that use short channels as regressors (for
example Santosa et al., 2020) do so inside a general linear model (GLM) that estimates task responses, so the model's statistics
account for them. ISC has no GLM, because ISC is a correlation of continuous signals. The equivalent is to regress the short channels out of each
long channel first and compute ISC on the cleaned data, as AnalyzIR's own short-channel prefilter (`ShortDistanceFilter`) does and as
Lanka, Bortfeld & Huppert (2022) recommend for connectivity. The permutation nulls (circular shifts, non-partner pairs) are built from
the same cleaned data as the real pairs, so the prefilter does not bias the test.

Each long channel is regressed on its nearest short channel, fitted over the whole recording after the bandpass. If that nearest short
channel is unusable (the short channel failed the channel screen, or is flat), the long channel uses the nearest usable short channel instead
(`ssr.fallbackToNextShort = true`, the default). This was a judgment call. The argument against the fallback is that Gagnon et al.
(2012) found that a short channel helps less the farther the short channel is from the long channel, with a practical benefit only within about
1.5 cm, and on a 40-long / 8-short NIRSport2 montage every fallback is more than 15 mm away (median about 70 mm in one of my studies).
The arguments for the fallback are that without a fallback about 6% of long channels keep all of their scalp signal, that scalp hemodynamics are
largely shared across the head (short channels correlate 0.69-0.92; Wyser et al., 2020), so a distant short channel still removes the
shared part, and that Homer3's nearest-channel option falls back the same way. Set `ssr.fallbackToNextShort` to `false` to leave those
channels uncorrected instead. The short channel each long channel used, and its distance, are saved in `ssrInfo` (`refShort`,
`refDistMM`; `skippedLong` lists any uncorrected channels) and in the `ssr_role` column of the QC report. Check these distances for your
montage. With sparse short channels, most long channels are more than 15 mm from any short channel even when all of them are good.

**Accelerometers and gyroscopes** (NIRSport2) are used automatically whenever the recording has them, to regress motion out of the
signal ([Method notes](METHOD_NOTES.md)). You do not need to enter them as auxiliary inputs.

- Each sensor set is one accelerometer plus one gyroscope (x, y, z, about 100 Hz). Recordings contain one set or two (named `_1` and
  `_2`). In every NIRSport2 recording the pipeline was tested on, the file lists only one device even when two sensor sets were
  recorded, so the files do not say where each set sits (for example, on which part of the cap). Check your hardware setup for that.
  The sensor channels are found by channel name (`ACCEL_X_1`, `ACCEL_X`, or the older `accelerometer_1_x`), whatever the Aurora version.
- **One set is usually enough.** If a recording has one set, or the second is stuck, empty or all zero, the regression uses the set that
  works.
- The accelerometer regression runs only with the motion-correction methods that work in optical density, which are `'spatialPC'`,
  `'wavelet'`, `'ssrOnly'`, `'none'` and `'tpca'`. Wavelet, the default, is one of them. `'none'` means "no motion-correction step".
  Both the accelerometer and the short-channel regression still run with `'none'` unless you turn them off with `useAux = false` and short
  channels "no". Short-channel regression runs with the same options. With `'baselineVolatility'` and `'cbsi'`, both regressions are
  skipped. `auxInfo` records the reason, and `ssrInfo.method` says `ssr_skipped_method`. If short channels
  were set to "yes", MATLAB also warns that the data were not short-channel corrected.
- **I recommend checking the accelerometer output by hand for every study.** The regression can remove a large share of the signal, and part of the removed signal may
  be brain activity when movement is tied to the task (speaking, nodding). Look at `<scan>_qc_aux.csv` and `auxInfo` for each scan and
  plot the sensor channels of scans that stand out (a flat, clipped or pure-noise sensor, two sets that disagree, a much higher
  `medianR2` than the other scans). A connected sensor that records only noise cannot be detected automatically. If in doubt, compare
  results with `useAux = false`.
- **When a recording has both files, the sensor channels are read from the `.snirf` file.** The copy in the `.nirs` file is resampled
  to the optical sampling rate, which smooths brief rotations.

---

**← Return to [Running the pipeline](RUNNING.md)**

**Continue to [Using the outputs](OUTPUTS.md) →**

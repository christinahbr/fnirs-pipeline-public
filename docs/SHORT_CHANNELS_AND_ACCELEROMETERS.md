# Short channels and accelerometers

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

**Short channels** (source-detector distance of about 8 mm) measure scalp blood flow rather than brain activity, and their signal can be
regressed out of the long channels (short-channel regression).

**I recommend recording and using short channels whenever possible.** Regular channels also pick up blood flow in the scalp, and a bandpass filter
cannot fully remove that signal because the frequencies overlap with brain activity. Published best practices recommend short channels
for the same reason (Yücel et al., 2021).

<table align="center"><tr><td align="center">
<img src="images/nirx_short_detector_clips.png" alt="A bundle of eight short detector clips that split from one standard detector cable" width="380"><br>
<sub>One standard detector is split into 8 short detector clips, allowing for 8 short-distance channels.<br>Image: NIRx.</sub>
</td></tr></table>

**By default the pipeline uses short channels whenever the montage lists them, even if they were not plugged in** (`"ssr": {"doSSR": "auto"}`), as recommended for fNIRS
studies that record them (Yücel et al., 2021). Recordings whose montage has no short channels are processed without short-channel regression, and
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

![Decision chart for short channels. If the montage defines none, use Automatic. If the optodes were not on the cap, use No. Otherwise use Yes when a scan without short channels should be left out with an error, and Automatic when such a scan should be processed without the regression. Below, the four options for ssr.regressor: nearest (default), the nearest short channel; correlated, the short channel most correlated with the long channel; mean, the average of all usable short channels; pca, up to 6 principal components of all usable short channels.](images/short_channel_choice.png)

- **Default** (the pop-up's first option, shown with its value, for example "Default (Automatic)") follows whatever your study's overrides file says (`ssr.doSSR`). Without an
  overrides file, the default in `settings/defaults.json` is used, which is automatic. Set the option once in the overrides file so every run of
  the study does the same.
- **Automatic** regresses them out when the montage lists short channels, whether or not they were plugged in. Recordings without short channels are processed without the regression, and `ssrInfo`
  records why.
- **Yes** always regresses them out. A scan with no short channels is not processed, so a probe problem is not missed. The scan
  gets the error `SSR requested but no channels shorter than 15 mm in SD`, no output is saved for that scan, and the other scans continue. The
  error appears in the Command Window, and the scan is listed again under `Scans with errors` at the end of the run.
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

On the recordings this was tested on, both ways find the same channels.

**Short channels are regressed out before the ISC rather than inside a model.** Studies that use short channels as regressors (for
example Santosa et al., 2020) do so inside a general linear model (GLM) that estimates task responses, so the model's statistics
account for them. ISC has no GLM, because ISC is a correlation of continuous signals. The equivalent is to regress the short channels out of each
long channel first and compute ISC on the cleaned data, as AnalyzIR's own short-channel prefilter (`ShortDistanceFilter`) does and as
Lanka, Bortfeld & Huppert (2022) recommend for connectivity. The permutation nulls (circular shifts, non-partner pairs) are built from
the same cleaned data as the real pairs, so the prefilter does not bias the test.

**There are five ways to build the scalp signal** (`ssr.regressor` in the overrides file). Each one is used by a published toolbox:

| Option | Signal regressed out of each long channel | Also used by |
|---|---|---|
| `"nearest"` (default) | The nearest short channel | Homer3 (an option), MNE-NIRS (`short_channel_regression`) |
| `"correlated"` | The short channel most correlated with the long channel | Homer3 (its default) |
| `"mean"` | The average of all usable short channels | Homer3 (an option), Luke et al. (2021) |
| `"pca"` | Up to 6 principal components of all usable short channels, entered together | AnalyzIR (`ShortDistanceFilter`, which its connectivity module also uses) |
| `"tcca"` | Regressors from temporally embedded CCA of the short channels and the accelerometer, learned from a rest recording or a window of the same recording (von Lühmann et al., 2020) | Homer3 (`hmrR_tCCA`) |

Labs differ in the approach they use. When 38 teams analyzed the same fNIRS data, 46% of the teams that used a GLM entered individual short
channels as single regressors, 39% entered several regressors at once (raw short channels or their principal components), and 6% used the first principal component (Yücel et
al., 2025, as summarized by Lemaire et al., 2026). Several comparisons favor using all short channels over only the nearest one:

- Santosa et al. (2020) found that adding all short channels improved detection of task responses.
- Luke et al. (2021) found similar detection with all components, the average, or all individual short channels, and lower detection with only the first one or two
  components.
- Lemaire et al. (2026) found that pooling all short channels outperformed the nearest or the most correlated one, and that principal
  components outperformed the average.
- Klein et al. (2023) compared correction methods in older adults, with simulated responses added to rest recordings (23 people) and a real
  motor task (24 people). Regression on the nearest short channel "performed poorest" of the methods that used short channels and "in some
  cases performed worse than methods without SDCs", while a GLM with all 8 short channels performed best. The authors suggest that "the closest
  SDC is not necessarily the best choice".

These studies tested task responses in a GLM, not ISC, and Lemaire et al. tested 16 people. The same four options (nearest, most correlated, average, principal components) are listed in preregistration guidance (Schroeder et al., 2023) and in a review (Klein, 2024), neither of which names one as best. Wyser et al. (2020) argue for keeping local information as well, because scalp
blood flow differs across the head. The default stays with the nearest short channel so that results remain comparable with earlier output. I suggest reporting
which option was used, and `"pca"` or `"mean"` is a reasonable sensitivity check. Full citations are in
[Parameters](PARAMETERS.md).

To make the sensitivity check in one run, set `ssrVersions` when you start the run, for example
`cfg.ssrVersions = {'nearest','mean','pca'}`. The study is then preprocessed once per regressor, and each version goes to its own
subfolder of the output folder (`ssr-nearest`, `ssr-mean`, `ssr-pca`), with the same settings otherwise ([Running the pipeline](RUNNING.md)).
A scan without usable short channels gets the same output in every version.

**With `"nearest"`,** each long channel is regressed on its nearest short channel, fitted over the whole recording after the bandpass. If that nearest short
channel is unusable (the short channel failed the channel screen, or is flat), the long channel uses the nearest usable short channel instead
(`ssr.fallbackToNextShort = true`, the default). This was a judgment call. The argument against the fallback is that Gagnon et al.
(2012) found that a short channel helps less the farther the short channel is from the long channel, with a practical benefit only within about
1.5 cm. They also found that slow scalp fluctuations (around 0.1 Hz, the range synchrony analyses use) are less uniform across the head than cardiac ones, so a distant short channel matches a long channel's slow scalp signal less well. On a 40-long / 8-short NIRSport2 montage every fallback is more than 15 mm away (median about 70 mm in one of my studies).
The arguments for the fallback are that without a fallback about 6% of long channels keep all of their scalp signal, that scalp hemodynamics are
largely shared across the head (short channels correlate 0.69-0.92; Wyser et al., 2020), so a distant short channel still removes the
shared part, and that Homer3's nearest-channel option (`flagNuisanceRMethod` 0) falls back the same way. Homer3's default (1) picks the most
correlated active short channel regardless of distance. I chose to correct every channel with the best short channel available and to
report each channel's distance, so readers can judge how local the correction was. Set `ssr.fallbackToNextShort` to `false` to leave those
channels uncorrected instead. The short channel each long channel used, and its distance, are saved in `ssrInfo` (`refShort`,
`refDistMM`; `skippedLong` lists any uncorrected channels) and in the `ssr_role` column of the QC report. Check these distances for your
montage. With sparse short channels, most long channels are more than 15 mm from any short channel even when all of them are good.

**Both regressions depend on the motion-correction method.** The short-channel and the accelerometer regression run only with the
motion-correction methods that work in optical density:

| Motion correction | Accelerometer regression | Short-channel regression |
|---|---|---|
| `'wavelet'` (default), `'tpca'`, `'tddr'`, `'spline'`, `'splineSG'`, `'splineWavelet'`, `'spatialPC'`, `'ssrOnly'`, `'none'` | runs | runs |
| `'cbsi'` | skipped | skipped |

- `'none'` means no motion-correction step. Both regressions still run with `'none'` unless you turn them off with `useAux = false`
  and short channels "no".
- When the regressions are skipped, `auxInfo` records the reason, and `ssrInfo.method` says `ssr_skipped_method`. If short channels
  were set to "yes", MATLAB also warns that the data were not short-channel corrected.

**Accelerometers and gyroscopes** (NIRSport2) are used automatically whenever the recording has them, to regress motion out of the
signal ([Method notes](METHOD_NOTES.md)). You do not need to enter them as auxiliary inputs.

> [!NOTE]
> **Accelerometers were not found automatically in fNIRSpreProcessing.** With `.snirf` files, the sensors were read only if you entered a
> number of auxiliary inputs above 0. Even then, a loop error saved the last channel of each sensor set in place of all the others. The
> data were only saved, not used to correct motion, so the preprocessed brain data were not affected. If you plan to use
> accelerometer data saved by that code, I suggest reading the sensors again from the raw files ([Bug fixes and changes](CHANGES.md)).

- Each sensor set is one accelerometer plus one gyroscope (x, y, z, about 100 Hz), and recordings contain one set or two. The files
  do not say where each set sits (for example, on which part of the cap), so check your hardware setup for that. How the files store
  the sensors, and how the pipeline finds them, is in [Method notes](METHOD_NOTES.md#accelerometers-and-gyroscopes).
- **One set is usually enough.** If a recording has one set, or the second is stuck, empty or all zero, the regression uses the set that
  works.
- The regression runs only with some motion-correction methods (see the table above).
- **I recommend checking the accelerometer output by hand for every study.** The regression can remove a large share of the signal, and part of the removed signal may
  be brain activity when movement is tied to the task (speaking, nodding). Look at `<scan>_qc_aux.csv` and `auxInfo` for each scan and
  plot the sensor channels of scans that stand out (a flat, clipped or pure-noise sensor, two sets that disagree, a much higher
  `medianR2` than the other scans). A connected sensor that records only noise cannot be detected automatically. If in doubt, compare
  results with `useAux = false`.

---

**← Return to [Setting up a new study](NEW_STUDY.md)**

**Continue to [Motion detection and correction](MOTION.md) →**

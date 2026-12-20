# Reporting preprocessing in a paper

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

`pipelineParamsUsed` in any output file has every value. Below is a paragraph for the default settings that you can adapt. The
highlighted parts depend on your data and settings. Each highlighted part has a number, and the numbered notes under the paragraph say where the value is saved and give the wording for each option.

> <mark>**<sup>1</sup>[Data were recorded with a NIRSport2 system (NIRx Medical Technologies) at 760 and 850 nm and a sampling rate of 5.09 Hz. The
> cap held 16 sources and 16 detectors, forming 40 long channels (source-detector distance about 3 cm) and 8 short channels (about 8 mm).]**</mark>
> fNIRS data were preprocessed in MATLAB with the fnirs-pipeline toolbox (https://github.com/christinahbr/fnirs-pipeline-public), which includes functions from Homer2 (Huppert et al., 2009). Before any correction, the raw light intensity of each channel was screened: channels with saturation lasting <mark>**<sup>2</sup>[2 s]**</mark> or more, or with a spectral quality index (quartile coefficient of
> dispersion) below <mark>**<sup>2</sup>[0.6 − 0.03 × sampling rate]**</mark>, were excluded; shorter gaps were interpolated. <mark>**<sup>3</sup>[On average, N of M long channels per scan were kept (range N-N), and each channel was kept for N-N of N participants.]**</mark> Light intensity was converted to optical
> density, and <mark>**<sup>4</sup>[motion artifacts were corrected with wavelet filtering (Daubechies 2 wavelet, coefficients beyond 1.5 × the interquartile
> range removed; Molavi & Dumont, 2012)]**</mark>. Data were band-pass filtered at <mark>**<sup>5</sup>[0.008-0.2 Hz]**</mark> (zero-phase Butterworth; <mark>**<sup>6</sup>[5th]**</mark>-order high-pass,
> <mark>**<sup>6</sup>[3rd]**</mark>-order low-pass). <mark>**<sup>7</sup>[Motion measured by the accelerometers and gyroscopes was regressed out: each sensor channel and its motion energy,
> band-passed like the optical data, were reduced to at most 8 principal components (95% of variance).]**</mark> <mark>**<sup>8</sup>[Each long channel was regressed
> on its nearest short-separation channel (< 15 mm) over the whole band-passed recording (Saager & Berger, 2005; Gagnon et al., 2012); long
> channels whose nearest short channel failed the channel screen used the nearest usable short channel.]**</mark> Optical density
> was converted to changes in oxy- and deoxyhemoglobin concentration (mol/L) with the modified Beer-Lambert law (Delpy et al., 1988; partial pathlength factor <mark>**<sup>9</sup>[6]**</mark>;
> extinction coefficients from Prahl's compilation of Gratzer and Kollias) and z-scored over the whole recording. <mark>**<sup>10</sup>[Analysis windows were cut after filtering, at least 10 s from the
> recording edges.]**</mark> <mark>**<sup>11</sup>[Analyses used oxyhemoglobin (HbO), which correlates slightly more strongly with the fMRI BOLD signal than deoxyhemoglobin (HbR) does (Strangman et al., 2002; Cui et al., 2011).]**</mark>

1. **Device.** The values come from your recording software's files (the probe or montage file and the recording header). The example
   sentence describes one NIRSport2 cap. Replace the system, wavelengths, sampling rate, numbers of sources, detectors and channels, and
   both distances with your own. Yücel et al. (2021) call these device details "mandatory". Without short channels, end the sentence
   after the long channels.
2. **Saturation and QCoD thresholds** (`badChannels`). The defaults are 2 s and 0.6 − 0.03 × sampling rate. Report your own values if
   your overrides file changes them.
3. **Channels kept.** Fill in the numbers from `QAreport_allsubj_channelskept.csv` (channels kept per subject and scan) and
   `QAreport_allch_channelskept.csv` (how many subjects kept each channel), both written by `channelLossOnly.m`. Yücel et al. (2021) ask
   for the number of participants remaining for each channel. If whole scans or participants were excluded for losing too many
   channels, give the rule and the count.
4. **Motion correction** (`motionCorrection.method`). The wording for each method:
   - **wavelet** (default): the text above.
   - **tpca**: "motion artifacts were corrected with targeted principal component analysis within motion-flagged segments (Yücel et al.,
     2014), removing components that explained up to 90% of the variance; segments were flagged on unfiltered optical density (5 SD or
     2 optical-density units within 1 s, with 1 s around each artifact)".
   - **tddr**: "motion artifacts were corrected with temporal derivative distribution repair on unfiltered optical density (Fishburn
     et al., 2019), using the authors' reference implementation".
   - **spatialPC**: "the global component was removed with a principal component spatial filter (Zhang, Noah & Hirsch, 2016; Gaussian
     kernel, sigma = 50 degrees of arc), applied after conversion to HbO and HbR".
   - **cbsi**: "motion artifacts were corrected with correlation-based signal improvement (Cui, Bray & Reiss, 2010) after conversion to
     HbO and HbR".
   - **baselineVolatility**: "within each motion-flagged segment, the data were rescaled to the standard deviation of the whole channel
     and re-leveled to the mean of all earlier data". No published paper describes this method, so cite the code and Burns (2020).
   - **none** or **ssrOnly**: "no motion correction was applied".

   For **cbsi** and **baselineVolatility**, the band-pass is applied to concentration, so move the band-pass sentence after the
   conversion sentence.
5. **Band** (`bandpass.hz`). The pipeline offers **0.008-0.2 Hz** (SCN lab precedent and the default), **0.005-0.15 Hz** and
   **0.01-0.5 Hz**. If you report results for more than one band, name the main band here and the others where the results are
   reported. See [Choosing a bandpass](CHOOSING_A_BANDPASS.md).
6. **Filter orders** (`bandpass.highpassOrder`, `bandpass.lowpassOrder`). The defaults are 5 and 3.
7. **Accelerometer regression** (`auxInfo` in each output file). Keep the sentence if the recordings had accelerometer data and the
   regression ran. Drop the sentence if the recordings had no accelerometer data, if `useAux = false`, or for **cbsi** and
   **baselineVolatility**, which skip the regression.
8. **Short-channel regression** (`ssrInfo` in each output file). Keep the sentence if short channels were used. Without short channels
   (none on the cap, or `ssr.doSSR` false), replace the sentence with "No short-separation channels were available, so scalp and
   systemic signals were reduced only by the band-pass filter" (or "were not used", with the reason). Yücel et al. (2021) ask which
   methods reduced these signals and how the limitations are discussed, so name the limitation in the Discussion.
9. **Partial pathlength factor and units** (`ppf`). The default is 6 for both wavelengths. The `oxy` and `deoxy` outputs are
   concentration changes in mol/L, because Prahl's extinction coefficients are per cm per mol/L and the code uses the probe's distance
   unit. Multiply by 10^6 to report µM. Yücel et al. (2021) ask for units to be stated.
10. **Analysis windows** (your own analysis). Keep the sentence only if you cut windows from the preprocessed recording, and give your
    own distance from the edges.
11. **HbO only** (your own analysis). Keep the sentence if your analyses use HbO only. Yücel et al. (2021) ask for both HbO and HbR, or
    a reason for reporting one, and the sentence gives that reason. In Cui et al. (2011), the advantage was small (mean correlation with
    BOLD .26 for HbO and .23 for HbR), and HbO and HbR did not differ in contrast-to-noise ratio, so the sentence does not claim a better
    signal-to-noise ratio for HbO. Every output also holds HbR (`deoxy`, `z_deoxy`). If you report HbR results, say where, for example
    "Results for deoxyhemoglobin (HbR) are in the Supplement."

<details><summary><b>References for the HbO sentence</b></summary>

Full references for the other citations are in [Parameters, options and sources](PARAMETERS.md#references-all-checked-doi-resolved-on-crossref-unless-noted).

- Strangman, G., Culver, J. P., Thompson, J. H., & Boas, D. A. (2002). A quantitative comparison of simultaneous BOLD fMRI and NIRS recordings during functional brain activation. *NeuroImage, 17*(2), 719-731. https://doi.org/10.1006/nimg.2002.1227
- Cui, X., Bray, S., Bryant, D. M., Glover, G. H., & Reiss, A. L. (2011). A quantitative comparison of NIRS and fMRI across multiple cognitive tasks. *NeuroImage, 54*(4), 2808-2821. https://doi.org/10.1016/j.neuroimage.2010.10.069

</details>

Report any setting you changed.

> [!CAUTION]
> Two errors appear in published methods sections that describe this bad-channel screen, so check your wording against the code:
>
> - The first error is the direction of the QCoD rule. A channel is excluded when its QCoD falls **below** the threshold (a low value
>   means a noise-like spectrum). Several methods sections say channels were removed when QCoD "exceeded" the cutoff, which is the
>   opposite of what the code does.
> - The second error is the 2-second clause. "2 s or more" belongs to the saturation check (a run of saturated or missing samples that
>   long). The QCoD screen has no duration, because QCoD is computed once over the whole recording. Some methods sections attach the 2 s to
>   the QCoD criterion.

---

**← Return to [Choosing a bandpass](CHOOSING_A_BANDPASS.md)**

**Continue to [Troubleshooting](TROUBLESHOOTING.md) →**

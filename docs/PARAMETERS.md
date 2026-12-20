# Parameters, options and sources

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

This list was compiled on 2026-10-29 from `datasets/defaults.json` (the authoritative list of values), from the code where each value is used, and from the docs in `docs/`. Every reference in the list at the end was checked against Crossref (authors, year, journal, DOI), PubMed, or the publisher or repository page. Where a value was checked against the paper's own text, the table says so. Where published studies used other values, they are listed for comparison.

The last column uses four labels:

- **Lab precedent** means the value comes from Shannon Burns's preprocessingfNIRS code (github.com/smburns47/preprocessingfNIRS) or from Ashley Binnquist's fNIRSpreProcessing. This toolbox grew out of those two pipelines and kept their values.
- **Homer default** means the value is the default in the Homer2/Homer3 source code.
- **Toolbox choice** means I chose the value for this repo. The reasons are in [Method notes](METHOD_NOTES.md).
- **Published method** and **Published value** mean the method or value is taken from the paper cited in the Source column.

Parameter names such as `badChannels.satlength_s` are the setting names in `datasets/defaults.json` (section, then key). A study's own overrides file can change any of them (see [Setting up a new study](NEW_STUDY.md)). The tables use these abbreviations: OD (optical density), SD (standard deviation), PCA (principal component analysis), SSR (short-separation, or short-channel, regression), OLS (ordinary least squares), ISC (inter-subject correlation) and QC (quality control).

## Table

### Bad channels (`removeBadChannels.m`, `qcodThreshold.m`)
| Parameter | Value | What the setting does | Source | Where the value comes from |
|---|---|---|---|---|
| `badChannels.satlength_s` | 2 s | A run of NaN or zero intensity this long on either wavelength flags the channel. Shorter gaps are filled with `inpaint_nans`. | Burns's code. `inpaint_nans` is by J. D'Errico (MATLAB File Exchange, software). | Lab precedent. The code comment explains that "<8 points at 4 Hz can be filled with reasonable confidence". |
| QCoD spectral screen (the method itself) | on | For each wavelength, the screen sums the Welch power spectrum over the lowest quarter (Q1) and the highest quarter (Q4) of the frequency range and computes QCoD = (Q1 - Q4)/(Q1 + Q4). A low value means a white-noise-like spectrum, and a channel below the threshold fails. | The method is Burns's adaptation of the quartile coefficient of dispersion. Her repo's README links to its Wikipedia definition. | Lab precedent. The method comes from Burns's code. |
| `badChannels.qcodIntercept`, `qcodSlopePerHz` | 0.6, 0.03 (threshold = 0.6 - 0.03 x fs, where fs is the sampling rate in Hz) | These two values set the QCoD pass threshold as a function of sampling rate. | The values come from Burns's code, whose comment says they are "based on simulations ... (preprint in prep)". Burns's original README gives a different default (0.1). | Lab precedent. |

If you describe this screen in a paper, check your wording against the two common errors listed in
[Reporting preprocessing in a paper](REPORTING.md).

### Motion detection (`flagMotionWindows`, `hmrMotionArtifactByChannel`)
| Parameter | Value | What the setting does | Source | Where the value comes from |
|---|---|---|---|---|
| Detection algorithm | Homer `hmrMotionArtifactByChannel` | The detector flags samples where OD changes, within `tMotion_s`, by more than `stdThresh` times the SD of the sample-to-sample difference, or by more than `ampThresh`. The detector also flags `tMask_s` on either side of each hit. | Huppert et al. 2009 [1] (HomER). Homer3 [2]. | Published method. |
| `motionDetection.stdThresh` | 5 | The SD multiple that counts as a jump. | Burns's code calls `hmrMotionArtifactByChannel(..., 1, 1, 5, 2)`. For comparison, Cooper et al. 2012 [3] give "SDThresh = 20, AMPThresh = 0.5, tMotion = 0.5 s, tMask = 2 s" (they used 12-20). In the same order (SD, AMP, tMotion, tMask), Brigadoi et al. 2014 [4] used 50 / 0.4 / 1 / 1, and the Homer3 defaults are 50 / 5 / 0.5 / 1. | Lab precedent. The value is lower than the published values listed. |
| `motionDetection.ampThresh` | 2 (OD units) | The absolute OD jump that counts as motion. | Burns's code. For comparison, published values are 0.4 [4] and 0.5 [3], and the Homer3 wiki's typical range is 0.01-0.3. | Lab precedent. At 2 OD the criterion is effectively inactive ([Method notes](METHOD_NOTES.md)). |
| `motionDetection.tMotion_s` | 1 s | The time window in which a jump is measured. | Burns's code. Brigadoi et al. 2014 [4] also used 1 s, and Cooper 2012 [3] used 0.5 s. | Lab precedent. Brigadoi 2014 used the same value, with different SD and AMP thresholds. |
| `motionDetection.tMask_s` | 1 s | The margin flagged around each hit. | Burns's code. Brigadoi et al. 2014 [4] and the Homer3 default use the same value. | Lab precedent. The value matches Brigadoi 2014 and Homer3. |
| `motionDetection.bandpassHz` | [] (detection on unfiltered OD) | This band-pass is applied to the OD before detection. An empty value means no filtering. | docs/METHOD_NOTES.md. | Toolbox choice. Filtering shrinks the SD that the threshold is relative to ([Method notes](METHOD_NOTES.md)). |

### Motion correction (`motionCorrection.method`, `fNIRSFilterPipeline.m`)
Since 2026-12-07, the motion-correction method is chosen by name, in the pop-up or as `motionCorrection.method`. Numbers are not accepted.

| Parameter | Value | What the setting does | Source | Where the value comes from |
|---|---|---|---|---|
| `motionCorrection.method` | `'wavelet'` | This setting selects the motion-correction method by name (since 2026-12-07; `motionCorrMethod`). Numbers are not accepted. | - | Names make settings files and saved outputs readable, and removing a method cannot shift the others. |
| `'baselineVolatility'`, baseline volatility correction | option | Within each flagged segment, the method rescales the data to the whole-channel SD and re-levels them to the preceding mean. The method then shifts the following data. | Burns's `BaselineVolatilityCorrection.m`. The file cites no paper. | Lab precedent. The method comes from Burns's code. |
| `'spatialPC'`, spatial PC filter | option | The filter removes the spatially smoothed (global) part of the principal components of HbO and of HbR, using a Gaussian kernel on arc length. | Zhang, Noah & Hirsch 2016 [5], which builds on eigenvector-based spatial filtering (Zhang et al. 2005 [6]). | Published method. The filter needs channel coordinates (probeInfo) and wide head coverage. |
| `motionCorrection.spatialPCSigmaDeg` | 50 | The width of that kernel, in degrees of arc. | Zhang, Noah & Hirsch 2016 [5]. They chose the value from pilot data. | Published value. |
| `'legacyPCA'`, PCA by channel (legacy) | **removed** (choosing this method is an error) | The method ran PCA on stacked motion segments of raw intensity. | The approach came from Homer2 PCA [1]. | Removed. The lab implementation wrote corrected data back to the wrong rows and changed the signal much more than other methods did ([Method notes](METHOD_NOTES.md)). Use `'wavelet'` or `'tpca'` (targeted PCA) instead. |
| `'cbsi'`, CBSI | option, no parameters | CBSI uses the negative HbO-HbR correlation to remove motion. | Cui, Bray & Reiss 2010 [7]. The code header cites this paper. | Published method. CBSI has no free parameters. |
| `'wavelet'` (**default**, `motionCorrection.method`) | db2, `waveletIQR` 1.5 | The method zeroes wavelet detail coefficients outside 1.5 x the interquartile range (IQR). | Molavi & Dumont 2012 [8]. The code header says the code "follows in part" this paper. Brigadoi 2014 [4] and Cooper 2012 [3] compared correction methods, and Brigadoi found wavelet best on real cognitive data. | Published method. The IQR multiple of 1.5 is the Homer2/Homer3 default (`hmrR_MotionCorrectWavelet`, "iqr: 1.50"; Tukey's outlier fence). Molavi & Dumont, Cooper 2012 and Brigadoi 2014 used a probability threshold α = 0.1 instead, and Brigadoi used db5. db2 is the Homer implementation's choice. |
| `'ssrOnly'`, SSR only | option | This option runs short-channel regression without other correction. | See Short channels. | See Short channels. |
| `'none'` | option | This option applies no correction. | - | - |
| `'tpca'`, targeted PCA | option; `tpca.variance` 0.9, `mode` "channel", `rule` "upto" | Targeted PCA runs PCA only on motion-flagged segments in OD. | Yücel, Selb, Cooper & Boas 2014 [9]. | Toolbox choice. The toolbox runs a single pass at 0.9. Homer3's `hmrR_MotionCorrectPCArecurse` repeats the correction (up to 5 times, maxIter 5) and notes "Yucel et al uses nSV=0.97". `rule` "upto" follows Homer. `mode` "channel" (each channel is corrected only inside its own motion windows) is this toolbox's variant, while Homer corrects all channels together. |
| TDDR | not in toolbox (tested, not adopted) | TDDR robustly re-weights the signal's temporal derivative. | Fishburn et al. 2019 [10]. | - |

### Filtering (`hmrBandpassFilt`)
| Parameter | Value | What the setting does | Source | Where the value comes from |
|---|---|---|---|---|
| `bandpass.hz` | [0.008, 0.2] Hz | A zero-phase band-pass is applied to OD (to concentration instead for `'baselineVolatility'` and `'cbsi'`). | Burns's code calls `hmrBandpassFilt(dod, samprate, 0.008, 0.2)`. For context, see Pinti et al. 2019 [11] and Yücel et al. 2021 [12]. | Lab precedent. For comparison, Pinti 2019's most common band is 0.01-0.5 Hz, and Yücel 2021 says the low-pass is "typically 0.5 Hz or higher" (GLM). |
| `bandpass.alternativeBandsHz` | [0.005, 0.15]; [0.01, 0.5] | Alternative bands. | The 0.01-0.5 Hz band comes from Pinti 2019 [11] (most common, 18.4%), Somech et al. 2022 [13], and Cooper 2012 / Brigadoi 2014 [3, 4]. The 0.005-0.15 Hz band comes from the fNIRS pipeline of the Computational Affective and Social Neuroscience Laboratory (PI: YC Leong), University of Chicago (https://mcnlab.uchicago.edu), and Lyu et al. 2024 [42] is a published study that used this band. | The 0.01-0.5 Hz band is common practice in the cited papers. The 0.005-0.15 Hz band is another lab's practice, and its low-pass sits below typical breathing rates. I suggest the 0.005-0.15 Hz band for conversation studies, especially without short channels, for the reasons in [Conversation studies](CONVERSATION_STUDIES.md) [43, 44]. |
| `bandpass.highpassOrder` / `lowpassOrder` | 5 / 3 Butterworth, `filtfilt` | The filter orders. | Burns's `hmrBandpassFilt` hard-codes them. In Pinti 2019 [11], a 5th-order Butterworth performed comparably to a 1000th-order FIR. Yücel 2021 [12] uses a 3rd-order zero-phase Butterworth as its example and says to report type and order. Homer3 `hmrR_BandpassFilt` uses order 3. | Lab precedent. The orders are within those reported in the cited papers. |
| Band choice from data | `iscBandDiagnostic.m` | This diagnostic compares long- and short-channel ISC across frequencies (see [Band check](OPTIONAL_ISC_CHECKS.md#band-check-iscbanddiagnostic)). | Zhou, Ng & Wong 2026 [14]. | Published method, ported to this toolbox. |
| `nyquistFraction` | 0.95 | This caps any filter's upper edge at 0.95 x the Nyquist frequency. The cap applies to the QC cardiac band and the ISC band diagnostic. | The cap is a numerical safeguard. | Toolbox choice. |

### Short channels (`shortSeparationRegression`, `findShortChannels`)
| Parameter | Value | What the setting does | Source | Where the value comes from |
|---|---|---|---|---|
| SSR method | nearest short channel, OLS in OD | SSR regresses each long channel on a short (scalp) channel. | Saager & Berger 2005 [15]. The `shortSeparationRegression` header also cites Scholkmann et al. 2014 [16]. The source for using the nearest short channel is Gagnon et al. 2012 [17]; see also Gagnon et al. 2011 [18] and Yücel et al. 2015 [19]. Yücel 2021 [12] describes best practice. | Published method. |
| `ssr.doSSR` | "auto" (default since 2026-11-01; false before) | This turns SSR on or off. With "auto", SSR runs when the probe has short channels. With true, SSR always runs, and the run stops if a scan has none. With false, SSR never runs. | Short-separation regression is recommended when short channels are recorded (Yücel et al., 2021). | The default "auto" follows that recommendation, and each study records its own value. |
| `ssr.shortThreshMM` | 15 mm | Channels shorter than this count as short. | Homer3 default (`hmrR_GLM` `rhoSD_ssThresh: 15.0`). For comparison, Brigadoi & Cooper 2015 [20] give an *optimal* short-channel distance of 8.4 mm (adult) and 2.15 mm (term infant), at a 5% brain-sensitivity criterion. | Homer default. The 15 mm value is a classification cutoff, not an optimal distance, so any detector below 15 mm (e.g. NIRx 8 mm) qualifies. |
| `ssr.excludeBadShort` | true | Bad short channels are not used as regressors. | This setting fixes a bug in which earlier versions still used short channels already flagged as bad. The setting is consistent with Homer3's GLM, which uses only active short channels (`mlAct==1`). | Toolbox choice. |
| `ssr.fallbackToNextShort` | true (decided 2026-12-07) | If a long channel's nearest short channel is unusable, the nearest usable short channel is used instead. With false, the long channel is left uncorrected. | Gagnon et al. 2012 [17]; Wyser et al. 2020 [46]; Homer3 [2]. The arguments for and against are in [Short channels and accelerometers](SHORT_CHANNELS_AND_ACCELEROMETERS.md). | Toolbox choice. Each channel's distance is saved (`ssrInfo.refDistMM`). |

### Accelerometers (`auxMotionRegressors`, `auxNativeFeatures`, `hmrAuxRegress`)
| Parameter | Value | What the setting does | Source | Where the value comes from |
|---|---|---|---|---|
| Accelerometer regression (method) | on when the recording has accelerometer data (aux) and the motion correction works in OD (methods listed in [Short channels and accelerometers](SHORT_CHANNELS_AND_ACCELEROMETERS.md)) | The step builds regressors from the band-passed accelerometer and gyroscope channels plus a motion-energy series per sensor, reduces them with PCA, and removes them from the OD by OLS. | Related published approaches are Virtanen et al. 2011 [21] (accelerometer-based baseline correction), Metz et al. 2015 [22] (acceleration-based artifact removal) and von Lühmann et al. 2020 [23] (accelerometer as auxiliary regressors in GLM with tCCA). | Toolbox choice. This feature set, the PCA and the whole-series OLS were designed for this repo and differ from the cited procedures. The docs mark the status as "Tentative". |
| `aux.maxComponents` | 8 | The maximum number of PCA components kept. | This repo. | Toolbox choice. |
| `aux.varExplained` | 0.95 | The share of variance that PCA keeps. | This repo. | Toolbox choice. |
| `aux.nativeDetrendSec` | 1 s | The moving-average window that removes gravity before accelerometer energy is computed at the native rate. | This repo. | Toolbox choice. |

### Hb conversion (`hmrOD2Conc`, `GetExtinctions`)
| Parameter | Value | What the setting does | Source | Where the value comes from |
|---|---|---|---|---|
| Modified Beer-Lambert law | in use | The law converts OD to HbO and HbR. | Delpy et al. 1988 [24]. Scholkmann et al. 2014 [25] is a review. | Published method. |
| `ppf` | [6, 6] | The partial pathlength factor for each wavelength. | Burns's code (`ppf = [6 6]`). The Homer2 docstring says "Typical value is ~6 for each wavelength". Duncan et al. 1995 [26] and 1996 [27] report an adult-head DPF of about 6. Scholkmann & Wolf 2013 [28] give a wavelength- and age-dependent formula. The Homer3 default is ppf = 1 (`hmrR_OD2Conc`, "ppf: [1.0, 1.0]"). | Lab precedent. The value is consistent with measured adult DPFs of about 6 [26, 27]. The formula in [28] would give per-wavelength, age-specific values. |
| Extinction coefficients | Gratzer/Kollias via Prahl (`GetExtinctions`) | The molar extinction coefficients for HbO and HbR. | Prahl, "Tabulated molar extinction coefficient for hemoglobin in water" [29] (data of W. B. Gratzer and N. Kollias; web compilation). Homer3 uses Wray et al. 1988 [30]. | The standard compilation [29]. Cite Prahl's page. |
| z-scoring | whole recording, per channel (`dnormed`, `z_*` outputs) | This standardizes each channel. | Burns's code (`dnormed = zscore(dconverted)`). | Lab precedent. |

### Quality control / QA
| Parameter | Value | What the setting does | Source | Where the value comes from |
|---|---|---|---|---|
| Scalp coupling index (QC report only) | computed, not used to reject | SCI is the correlation of the two wavelengths in the cardiac band. A well-coupled optode shows the heartbeat in both. | Pollonini et al. 2014 [31]; PHOEBE, Pollonini et al. 2016 [32]. | Published method. |
| `qc.sciThresh` | 0.8 | The SCI pass mark in the report. | Hernandez & Pollonini 2020 (NIRSplot) [33] write, "Empirically, we established 0.8 as a reasonable threshold." Pollonini 2014 [31] used ≥ 0.75 (checked in the paper text). | The value matches NIRSplot [33]. |
| `qc.cardiacBandHz` | [0.5, 2.4] Hz | The cardiac band used for SCI. | Pollonini 2014 [31] used 0.5-2.5 Hz (checked in text). The upper edge is lowered to 2.4 Hz to stay below Nyquist at 5.09 Hz. | The band follows Pollonini 2014, with the upper edge adapted. |
| `qc.cardiacFilterOrder` | 3 | The Butterworth order for the cardiac band. | This repo. | Toolbox choice. The order was not checked against Pollonini 2014. |
| `qc.suspectFraction` | 0.01 | An aux channel is marked "suspect" if more than 1% of its samples are NaN or clipped. | This repo. | Toolbox choice. |
| `qc.motionZ` | 5 | The robust-z threshold on aux motion energy for the report. | This repo. | Toolbox choice. |
| Channel-rejection levels: none / noisy | two output files (`_preprocessed`, `_nonoisych`) | Noisy channels fail the `removeBadChannels` screen (saturation or QCoD). A third level (noisy + "uncertain", `_nouncertainch`, from Burns's `qualityAssessment.m` with `qa.method` "corr" and `qa.corrThresh` 0.1, a correlation cut of r ≥ 0.92) was removed on 2026-12-02 (reasons in [Bug fixes and changes](CHANGES.md)). | Burns's code. | Lab precedent. |

### ISC analysis settings (`iscBandDiagnostic`, `iscEdgeSensitivity`, `dyadEdgeSensitivity`, `motionCensorMask`, `iscCensored`)
What each tool does is on [Optional ISC checks](OPTIONAL_ISC_CHECKS.md).

| Parameter | Value | What the setting does | Source | Where the value comes from |
|---|---|---|---|---|
| ISC statistic | leave-one-out Pearson, Fisher-z averaged, circular-shift null | This gives group ISC and its significance. | Nastase et al. 2019 [34]. Leave-one-out ISC follows Lerner et al. 2011 [35], and nonparametric ISC inference follows Chen et al. 2016 [36]. Somech et al. 2022 [13] used a circular-shift null in fNIRS ISC. Kauppi et al. 2010 [37] is commonly credited with the circular-shift resampling test (not checked directly). | Published method. |
| `isc.nPerm` | 500 | The number of circular shifts in the null distribution. | This repo. For comparison, Somech 2022 used 10,000. | Toolbox choice. With 500 shifts, the p resolution is about 0.002. |
| `isc.filterOrder` | 3 | The Butterworth order in the band diagnostic. | This repo. The order matches the Yücel 2021 [12] example. | Toolbox choice. |
| `isc.minValid` | 0.5 | A subject or channel must be at least 50% valid in a segment. | This repo. | Toolbox choice. |
| `isc.robust` | false | When true, the ISC tools use AnalyzIR's robust correlation (`robustCorr`). Samples that are outliers in either signal are down-weighted in both, so a few large motion artifacts cannot drive the correlation. | `robustCorr` was ported exactly from AnalyzIR `nirs.math.robust_corrcoef2` (used by its `ar_corr` connectivity), after Shevlyakov & Smirnov (2011); see Santosa et al. 2017 [38]. | The robust correlation is off by default because in adult video-viewing and conversation data (including talking segments) the robust version moved ISC by about .001-.002, and per-dyad results correlated 1.00 with plain ISC. The robust correlation is likely to matter more with frequent large motion (infants, young children). Use the robust version as a sensitivity analysis. |
| `isc.motionCensor.enabled` | false | This optional sensitivity analysis leaves out samples flagged as motion (`motionFlags`) before computing ISC (`motionCensorMask`, `iscCensored`). Censoring is off by default, and the pipeline itself never applies censoring. | This repo. No established censoring standard for fNIRS ISC is known, and the flags use the motion-detection settings above. | Toolbox choice, for sensitivity analysis only. |
| `isc.motionCensor.union` | "partners" | A sample of a channel is censored if the sample is flagged for any partner, so both partners' correlation uses the same samples. This is the only rule implemented. A channel's censored ISC is NaN when fewer than `isc.minValid` of the window's samples are left. | This repo. | Toolbox choice. |
| `isc.seed` | 1 | The random-number-generator (RNG) seed. | A fixed seed makes results reproducible. | Toolbox choice. |
| Robust weighting, AR pre-whitening (not adopted) | - | - | Santosa et al. 2017 [38], 2018 [39] (AnalyzIR). Barker et al. 2013 [40]; Huppert 2016 [41]. | - |

### Edge handling and trimming
| Parameter | Value | What the setting does | Source | Where the value comes from |
|---|---|---|---|---|
| Filter whole scan, then cut | rule | This rule keeps the filter's start-up distortion (transient) out of analysis windows. | docs/METHOD_NOTES.md. | Toolbox choice. The rule is based on the simulation in docs/METHOD_NOTES.md. |
| `isc.edgeSec` | 10 s (cap) | The trim at each end of an analysis window. | Nastase 2019 [34] recommends dropping the first 10 s of an epoch (fMRI). AnalyzIR's `Hyperscanning` default is `ignore = 10` (software default). | This is my choice. The 10 s value matches Nastase's recommendation and the AnalyzIR default. |
| `isc.edgeTrimSensitivitySec` | [0, 5, 10] | The trims used for sensitivity analysis. | This repo ([Method notes](METHOD_NOTES.md)). | Toolbox choice. |
| `isc.nearStartExcludeSec` | 10 s | A sensitivity analysis drops windows that start within 10 s of the recording start. | This repo ([Method notes](METHOD_NOTES.md)). | Toolbox choice. |
| Trim before preprocessing (options: none / first trigger / last trigger / start frames from a .mat file / start frames from a spreadsheet) | user option (`trimData.m`) | This option cuts the start of the recording. | fNIRSpreProcessing. | Lab precedent. The README recommends processing the full recording and not trimming. |
| Short-channel setting `shortChannels` (pop-up or run option) / `ssr.doSSR` "auto" | pop-up default | Short channels are regressed out when the probe has them. | Sources for short-channel regression are [12, 15, 17]. | Toolbox choice. The method itself is published. |
| Trigger check `closeSec`, `partnerTolSec`, `matchTolSec` | 1 s each | The flag thresholds in `triggerReport`. | This repo. | Toolbox choice. The check only sets flags, and no data are changed. |

## References (all checked; DOI resolved on Crossref unless noted)

<details><summary><b>Show all 50 references</b></summary>

1. Huppert, T. J., Diamond, S. G., Franceschini, M. A., & Boas, D. A. (2009). HomER: a review of time-series analysis methods for near-infrared spectroscopy of the brain. *Applied Optics, 48*(10), D280-D298. https://doi.org/10.1364/AO.48.00D280
2. Homer3 (software). BUNPC, Boston University Neurophotonics Center. https://github.com/BUNPC/Homer3 (software; defaults quoted from `FuncRegistry/UserFunctions/*.m`, checked 2026-10-29).
3. Cooper, R. J., Selb, J., Gagnon, L., Phillip, D., Schytz, H. W., Iversen, H. K., Ashina, M., & Boas, D. A. (2012). A systematic comparison of motion artifact correction techniques for functional near-infrared spectroscopy. *Frontiers in Neuroscience, 6*, 147. https://doi.org/10.3389/fnins.2012.00147
4. Brigadoi, S., Ceccherini, L., Cutini, S., Scarpa, F., Scatturin, P., Selb, J., Gagnon, L., Boas, D. A., & Cooper, R. J. (2014). Motion artifacts in functional near-infrared spectroscopy: A comparison of motion correction techniques applied to real cognitive data. *NeuroImage, 85*, 181-191. https://doi.org/10.1016/j.neuroimage.2013.04.082
5. Zhang, X., Noah, J. A., & Hirsch, J. (2016). Separation of the global and local components in functional near-infrared spectroscopy signals using principal component spatial filtering. *Neurophotonics, 3*(1), 015004. https://doi.org/10.1117/1.NPh.3.1.015004
6. Zhang, Y., Brooks, D. H., Franceschini, M. A., & Boas, D. A. (2005). Eigenvector-based spatial filtering for reduction of physiological interference in diffuse optical imaging. *Journal of Biomedical Optics, 10*(1), 011014. https://doi.org/10.1117/1.1852552
7. Cui, X., Bray, S., & Reiss, A. L. (2010). Functional near infrared spectroscopy (NIRS) signal improvement based on negative correlation between oxygenated and deoxygenated hemoglobin dynamics. *NeuroImage, 49*(4), 3039-3046. https://doi.org/10.1016/j.neuroimage.2009.11.050
8. Molavi, B., & Dumont, G. A. (2012). Wavelet-based motion artifact removal for functional near-infrared spectroscopy. *Physiological Measurement, 33*(2), 259-270. https://doi.org/10.1088/0967-3334/33/2/259
9. Yücel, M. A., Selb, J., Cooper, R. J., & Boas, D. A. (2014). Targeted principle component analysis: A new motion artifact correction approach for near-infrared spectroscopy. *Journal of Innovative Optical Health Sciences, 7*(2), 1350066. https://doi.org/10.1142/S1793545813500661
10. Fishburn, F. A., Ludlum, R. S., Vaidya, C. J., & Medvedev, A. V. (2019). Temporal Derivative Distribution Repair (TDDR): A motion correction method for fNIRS. *NeuroImage, 184*, 171-179. https://doi.org/10.1016/j.neuroimage.2018.09.025
11. Pinti, P., Scholkmann, F., Hamilton, A., Burgess, P., & Tachtsidis, I. (2019). Current status and issues regarding pre-processing of fNIRS neuroimaging data: An investigation of diverse signal filtering methods within a general linear model framework. *Frontiers in Human Neuroscience, 12*, 505. https://doi.org/10.3389/fnhum.2018.00505
12. Yücel, M. A., von Lühmann, A., Scholkmann, F., Gervain, J., Dan, I., Ayaz, H., Boas, D., et al. (2021). Best practices for fNIRS publications. *Neurophotonics, 8*(1), 012101. https://doi.org/10.1117/1.NPh.8.1.012101
13. Somech, N., Mizrahi, T., Caspi, Y., & Axelrod, V. (2022). Functional near-infrared spectroscopy imaging of the prefrontal cortex during a naturalistic comedy movie. *Frontiers in Neuroscience, 16*, 913540. https://doi.org/10.3389/fnins.2022.913540
14. Zhou, X., Ng, F. F. Y., & Wong, P. C. M. (2026). Addressing arbitrary choices of frequency band of interest in fNIRS hyperscanning. *Scientific Reports, 16*, 19400. https://doi.org/10.1038/s41598-026-50540-z
15. Saager, R. B., & Berger, A. J. (2005). Direct characterization and removal of interfering absorption trends in two-layer turbid media. *Journal of the Optical Society of America A, 22*(9), 1874-1882. https://doi.org/10.1364/JOSAA.22.001874
16. Scholkmann, F., Metz, A. J., & Wolf, M. (2014). Measuring tissue hemodynamics and oxygenation by continuous-wave functional near-infrared spectroscopy: how robust are the different calculation methods against movement artifacts? *Physiological Measurement, 35*(4), 717-734. https://doi.org/10.1088/0967-3334/35/4/717 (PubMed 24622337)
17. Gagnon, L., Cooper, R. J., Yücel, M. A., Perdue, K. L., Greve, D. N., & Boas, D. A. (2012). Short separation channel location impacts the performance of short channel regression in NIRS. *NeuroImage, 59*(3), 2518-2528. https://doi.org/10.1016/j.neuroimage.2011.08.095
18. Gagnon, L., Perdue, K., Greve, D. N., Goldenholz, D., Kaskhedikar, G., & Boas, D. A. (2011). Improved recovery of the hemodynamic response in diffuse optical imaging using short optode separations and state-space modeling. *NeuroImage, 56*(3), 1362-1371. https://doi.org/10.1016/j.neuroimage.2011.03.001
19. Yücel, M. A., Selb, J., Aasted, C. M., Petkov, M. P., Becerra, L., Borsook, D., & Boas, D. A. (2015). Short separation regression improves statistical significance and better localizes the hemodynamic response obtained by near-infrared spectroscopy for tasks with differing autonomic responses. *Neurophotonics, 2*(3), 035005. https://doi.org/10.1117/1.NPh.2.3.035005
20. Brigadoi, S., & Cooper, R. J. (2015). How short is short? Optimum source-detector distance for short-separation channels in functional near-infrared spectroscopy. *Neurophotonics, 2*(2), 025005. https://doi.org/10.1117/1.NPh.2.2.025005
21. Virtanen, J., Kotilahti, K., Ilmoniemi, R. J., Noponen, T., & Virtanen, J. (2011). Accelerometer-based method for correcting signal baseline changes caused by motion artifacts in medical near-infrared spectroscopy. *Journal of Biomedical Optics, 16*(8), 087005. https://doi.org/10.1117/1.3606576
22. Metz, A. J., Wolf, M., Achermann, P., & Scholkmann, F. (2015). A new approach for automatic removal of movement artifacts in near-infrared spectroscopy time series by means of acceleration data. *Algorithms, 8*(4), 1052-1075. https://doi.org/10.3390/a8041052
23. von Lühmann, A., Li, X., Müller, K.-R., Boas, D. A., & Yücel, M. A. (2020). Improved physiological noise regression in fNIRS: A multimodal extension of the General Linear Model using temporally embedded Canonical Correlation Analysis. *NeuroImage, 208*, 116472. https://doi.org/10.1016/j.neuroimage.2019.116472
24. Delpy, D. T., Cope, M., van der Zee, P., Arridge, S., Wray, S., & Wyatt, J. (1988). Estimation of optical pathlength through tissue from direct time of flight measurement. *Physics in Medicine and Biology, 33*(12), 1433-1442. https://doi.org/10.1088/0031-9155/33/12/008
25. Scholkmann, F., Kleiser, S., Metz, A. J., Zimmermann, R., Mata Pavia, J., Wolf, U., & Wolf, M. (2014). A review on continuous wave functional near-infrared spectroscopy and imaging instrumentation and methodology. *NeuroImage, 85*, 6-27. https://doi.org/10.1016/j.neuroimage.2013.05.004
26. Duncan, A., Meek, J. H., Clemence, M., Elwell, C. E., Tyszczuk, L., Cope, M., & Delpy, D. T. (1995). Optical pathlength measurements on adult head, calf and forearm and the head of the newborn infant using phase resolved optical spectroscopy. *Physics in Medicine and Biology, 40*(2), 295-304. https://doi.org/10.1088/0031-9155/40/2/007
27. Duncan, A., Meek, J. H., Clemence, M., Elwell, C. E., Fallon, P., Tyszczuk, L., Cope, M., & Delpy, D. T. (1996). Measurement of cranial optical path length as a function of age using phase resolved near infrared spectroscopy. *Pediatric Research, 39*(5), 889-894. https://doi.org/10.1203/00006450-199605000-00025
28. Scholkmann, F., & Wolf, M. (2013). General equation for the differential pathlength factor of the frontal human head depending on wavelength and age. *Journal of Biomedical Optics, 18*(10), 105004. https://doi.org/10.1117/1.JBO.18.10.105004
29. Prahl, S. Tabulated molar extinction coefficient for hemoglobin in water (compiled from data of W. B. Gratzer and N. Kollias). Oregon Medical Laser Center. https://omlc.org/spectra/hemoglobin/summary.html (web page, no DOI; checked 2026-10-29)
30. Wray, S., Cope, M., Delpy, D. T., Wyatt, J. S., & Reynolds, E. O. R. (1988). Characterization of the near infrared absorption spectra of cytochrome aa3 and haemoglobin for the non-invasive monitoring of cerebral oxygenation. *Biochimica et Biophysica Acta - Bioenergetics, 933*(1), 184-192. https://doi.org/10.1016/0005-2728(88)90069-2
31. Pollonini, L., Olds, C., Abaya, H., Bortfeld, H., Beauchamp, M. S., & Oghalai, J. S. (2014). Auditory cortex activation to natural speech and simulated cochlear implant speech measured with functional near-infrared spectroscopy. *Hearing Research, 309*, 84-93. https://doi.org/10.1016/j.heares.2013.11.007 (text checked: 0.5-2.5 Hz band, SCI ≥ 0.75)
32. Pollonini, L., Bortfeld, H., & Oghalai, J. S. (2016). PHOEBE: a method for real time mapping of optodes-scalp coupling in functional near-infrared spectroscopy. *Biomedical Optics Express, 7*(12), 5104-5119. https://doi.org/10.1364/BOE.7.005104
33. Hernandez, S. M., & Pollonini, L. (2020). NIRSplot: A tool for quality assessment of fNIRS scans. In *Biophotonics Congress: Biomedical Optics 2020 (Translational, Microscopy, OCT, OTS, BRAIN)*, paper BM2C.5. Optica. https://doi.org/10.1364/BRAIN.2020.BM2C.5 (verified via NSF PAR record; 0.8 quote from search excerpt)
34. Nastase, S. A., Gazzola, V., Hasson, U., & Keysers, C. (2019). Measuring shared responses across subjects using intersubject correlation. *Social Cognitive and Affective Neuroscience, 14*(6), 667-685. https://doi.org/10.1093/scan/nsz037
35. Lerner, Y., Honey, C. J., Silbert, L. J., & Hasson, U. (2011). Topographic mapping of a hierarchy of temporal receptive windows using a narrated story. *Journal of Neuroscience, 31*(8), 2906-2915. https://doi.org/10.1523/JNEUROSCI.3684-10.2011
36. Chen, G., Shin, Y.-W., Taylor, P. A., Glen, D. R., Reynolds, R. C., Israel, R. B., & Cox, R. W. (2016). Untangling the relatedness among correlations, part I: Nonparametric approaches to inter-subject correlation analysis at the group level. *NeuroImage, 142*, 248-259. https://doi.org/10.1016/j.neuroimage.2016.05.023
37. Kauppi, J.-P., Jääskeläinen, I. P., Sams, M., & Tohka, J. (2010). Inter-subject correlation of brain hemodynamic responses during watching a movie: localization in space and frequency. *Frontiers in Neuroinformatics, 4*, 5. https://doi.org/10.3389/fninf.2010.00005 (existence and DOI verified; its role as origin of the circular-shift test was not checked in the text)
38. Santosa, H., Aarabi, A., Perlman, S. B., & Huppert, T. J. (2017). Characterization and correction of the false-discovery rates in resting state connectivity using functional near-infrared spectroscopy. *Journal of Biomedical Optics, 22*(5), 055002. https://doi.org/10.1117/1.JBO.22.5.055002
39. Santosa, H., Zhai, X., Fishburn, F., & Huppert, T. (2018). The NIRS Brain AnalyzIR Toolbox. *Algorithms, 11*(5), 73. https://doi.org/10.3390/a11050073
40. Barker, J. W., Aarabi, A., & Huppert, T. J. (2013). Autoregressive model based algorithm for correcting motion and serially correlated errors in fNIRS. *Biomedical Optics Express, 4*(8), 1366-1379. https://doi.org/10.1364/BOE.4.001366
41. Huppert, T. J. (2016). Commentary on the statistical properties of noise and its implication on general linear models in functional near-infrared spectroscopy. *Neurophotonics, 3*(1), 010401. https://doi.org/10.1117/1.NPh.3.1.010401
42. Lyu, Y., Su, Z., Neumann, D., Meidenbauer, K. L., & Leong, Y. C. (2024). Hostile attribution bias shapes neural synchrony in the left ventromedial prefrontal cortex during ambiguous social narratives. *Journal of Neuroscience, 44*(9), e1252232024. https://doi.org/10.1523/JNEUROSCI.1252-23.2024
43. McFarland, D. H. (2001). Respiratory markers of conversational interaction. *Journal of Speech, Language, and Hearing Research, 44*(1), 128-143. https://doi.org/10.1044/1092-4388(2001/012)
44. Rochet-Capellan, A., & Fuchs, S. (2014). Take a breath and take the turn: how breathing meets turns in spontaneous dialogue. *Philosophical Transactions of the Royal Society B, 369*(1658), 20130399. https://doi.org/10.1098/rstb.2013.0399
45. Widmann, A., Schröger, E., & Maess, B. (2015). Digital filter design for electrophysiological data - a practical approach. *Journal of Neuroscience Methods, 250*, 34-46. https://doi.org/10.1016/j.jneumeth.2014.08.002
46. Wyser, D., Mattille, M., Wolf, M., Lambercy, O., Scholkmann, F., & Gassert, R. (2020). Short-channel regression in functional near-infrared spectroscopy is more effective when considering heterogeneous scalp hemodynamics. *Neurophotonics, 7*(3), 035011. https://doi.org/10.1117/1.NPh.7.3.035011
47. Lanka, P., Bortfeld, H., & Huppert, T. J. (2022). Correction of global physiology in resting-state functional near-infrared spectroscopy. *Neurophotonics, 9*(3), 035003. https://doi.org/10.1117/1.NPh.9.3.035003
48. Santosa, H., Zhai, X., Fishburn, F., Sparto, P. J., & Huppert, T. J. (2020). Quantitative comparison of correction techniques for removing systemic physiological signal in functional near-infrared spectroscopy studies. *Neurophotonics, 7*(3), 035009. https://doi.org/10.1117/1.NPh.7.3.035009
49. Hoit, J. D., & Lohmeier, H. L. (2000). Influence of continuous speaking on ventilation. *Journal of Speech, Language, and Hearing Research, 43*(5), 1240-1251. https://doi.org/10.1044/jslhr.4305.1240
50. Scholkmann, F., Gerber, U., Wolf, M., & Wolf, U. (2013). End-tidal CO2: An important parameter for a correct interpretation in functional brain studies using speech tasks. *NeuroImage, 66*, 71-79. https://doi.org/10.1016/j.neuroimage.2012.10.025

The software sources are preprocessingfNIRS (S. Burns), https://github.com/smburns47/preprocessingfNIRS; fNIRSpreProcessing (A. Binnquist), https://github.com/abinnquist/fNIRSpreProcessing; and inpaint_nans (J. D'Errico), MATLAB File Exchange.

</details>

---

**← Return to [Reference](REFERENCE.md)**

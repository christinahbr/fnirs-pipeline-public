# Comparison with Homer2, Homer3 and AnalyzIR

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

Homer2, Homer3 and AnalyzIR (the NIRS Brain AnalyzIR Toolbox) are general fNIRS toolboxes. Their usual end point is a response to marked
events, such as the average change in HbO after each stimulus. This pipeline has a different end point: a cleaned time series for every
channel, which is then correlated between people. Most of the differences on this page follow from that.

AnalyzIR was built mainly for task responses. The toolbox also includes connectivity and hyperscanning modules for synchrony between two
people, but the paper describing the toolbox (Santosa et al., 2018) does not discuss inter-subject correlation (ISC) during shared videos or stories.
The same group has measured synchrony between partners watching a movie together, as a control condition (Fishburn et al., 2018).

## The logic of each toolbox

| Toolbox | End point | Noise handling |
|---|---|---|
| Homer2 | The average response to each condition (Huppert et al., 2009, describe HomER, the version before Homer2) | Clean the signal first: mark motion, drop trials that overlap motion, filter, then average the trials. A general linear model (GLM) is available. |
| Homer3 | The same as Homer2, with more support for group analysis | The same approach as Homer2, in a processing stream that users can extend. The basic stream in the Homer3 wiki ends with a block average, and the GLM is an added option. |
| AnalyzIR | GLM estimates for each person, then group statistics. Connectivity within a person and synchrony between two people (hyperscanning) are also available. | Change the signal as little as possible, and handle the noise inside the statistical model. |
| This pipeline | A cleaned time series per channel, for ISC or partner synchrony | Clean the signal first, then test the correlation against a null that keeps each signal's autocorrelation. |

The first part of the figure shows where each toolbox deals with four sources of noise by default: before the analysis, inside the statistical model, or not at all. The second part gives the implications for four study designs.

![Two tables. The first shows default noise handling: Homer2 drops trials with motion and low-passes at 3 Hz; Homer3 marks motion, low-passes at 0.5 Hz, and handles drift and scalp signal in the GLM when the GLM is used; AnalyzIR handles motion, fast noise and drift inside the GLM; this pipeline handles all four before the analysis. The second gives implications by design. Block or event-related tasks suit Homer3 or AnalyzIR. Shared videos or stories (group-level or dyad-level ISC) suit this pipeline. Whole conversations suit this pipeline when the outcome is dyad-level ISC of slow shared changes, and AnalyzIR when the outcome is synchrony beyond each person's own past signal. Event-related conversation analysis, with annotated moments such as human or LLM codes, suits this pipeline when the outcome is dyad-level ISC around those moments, and Homer3 or AnalyzIR when the outcome is each person's response in a GLM.](images/toolbox_comparison.png)

## Why AnalyzIR does not filter or correct motion

Standard statistical tests make two assumptions that fNIRS data usually break (Huppert, 2016):

- **Each sample adds new information.** fNIRS signals change slowly, so each sample is similar to the ones just before (autocorrelation). A
  recording with thousands of samples therefore contains far fewer independent ones. A standard test counts every sample as independent, so
  p-values are too small and false positives are common. For the same reason, two unrelated slow signals can look correlated by chance.
- **Extreme values are rare.** Head movement adds spikes, and a few large spikes can strongly affect a result. In a GLM, spikes can hide a
  real response (Huppert, 2016). In a correlation, spikes that occur in both signals can cause false positives, and spikes in only one signal
  can hide a real correlation (Santosa et al., 2017).

AnalyzIR's default model, AR-IRLS (Barker et al., 2013), handles both inside the GLM. **Prewhitening** addresses the first problem by estimating how
much each sample can be predicted from the samples before, then removing that predictable part from the data and the model. **Robust
regression** addresses the second by giving extreme samples less weight.

Because the model deals with both problems, Santosa et al. (2018) recommend changing the data as little as possible, and their preferred
pipeline has no motion correction and no filtering. They describe a trade-off: noise left in the data makes real effects harder to detect,
but their models still control false positives. They also say that filtering or correcting the data usually makes the estimated effects
larger, and that no single approach suits every study.

## Why this pipeline filters and corrects motion

**ISC cannot tell shared noise from shared brain activity, so noise is reduced first.** A GLM compares the signal with a design built from the stimulus times, and noise can be modeled in what
is left over. ISC compares one person's signal with another person's. Anything left in both signals, including shared drift, breathing or motion, counts
toward the correlation. Noise therefore has to be reduced before the correlation is computed.

**Prewhitening changes the question.** Prewhitening removes the slow, predictable part of each signal. In ISC, slow shared fluctuations are
often the signal of interest. A correlation of prewhitened signals asks whether two people share moment-to-moment changes that could not be predicted from
their own past. A correlation of filtered signals asks whether their slow time courses rise and fall together. Both are reasonable
questions, but the two results cannot be compared directly.

The figure below uses simulated data, so the true answer is known. Prewhitening itself does not need an expected response: the filter is
estimated from each signal, or from what the GLM leaves unexplained. The GLM does need one, a prediction built from the event times. That
prediction is a hypothesis, not a measured signal. The GLM applies the same filter to the signal and to the prediction, so the estimate keeps its size.
Between partners, most of a slow shared signal is removed along with the noise.

![Simulated data in three steps. GLM: a true response plus slow, drifting noise gives the measured signal, which is compared with the model's prediction. The estimated response is 1.00 before and 0.99 after prewhitening (true value 1.00), and false positives fall from 74% to 7%. Conversation: a shared slow signal plus each person's own noise gives Partner A and Partner B. The correlation between partners falls from 0.50 to 0.03, and false positives fall from 73% to 5%.](images/prewhitening.png)

**Autocorrelation still has to be handled.** Filtering makes neighboring samples even more alike, so a standard p-value for a correlation is
far too small ([Choosing a bandpass](CHOOSING_A_BANDPASS.md)). AnalyzIR handles autocorrelation by prewhitening the signal. This pipeline does
not prewhiten the signal, and handles autocorrelation in the significance test instead, by comparing the result with results from circularly shifted signals or re-paired
partners. These comparisons are just as autocorrelated as the real data, so they show how large a correlation can be by chance
([Optional ISC checks](OPTIONAL_ISC_CHECKS.md)).

**The cost of cleaning first** is that every step can remove some real signal, and the result depends on choices such as the band. For that reason I
suggest reporting at least one alternative band.


## Default settings side by side

The table lists each toolbox's default settings. All four are configurable, and Homer users in particular often build
their own processing stream. "Default stream" for Homer2 is its `processOpt_default.cfg`. For Homer3 the table gives the default values in
each function. For AnalyzIR the table describes the ready-made pipelines in `nirs.modules.default_modules`.

| Step | Homer2 | Homer3 | AnalyzIR | This pipeline |
|---|---|---|---|---|
| Bad channels | Not in the default stream. `enPruneChannels` is available. | `hmrR_PruneChannels`: intensity outside 1e4-1e7, mean/SD below 2, or longer than 45 mm | None removed. A quality module (`QT`: scalp coupling index and cardiac power) is available. | Removed if saturated for 2 s or more, or noise-like by QCoD |
| Motion | Marked (50 SD or 5 OD, within 0.5 s). Trials with motion from 5 s before to 10 s after onset are dropped. No correction. | The same marking thresholds. Wavelet, spline, PCA, CBSI and other corrections are available. | No correction. The GLM gives outlying samples less weight. TDDR, wavelet and other corrections are available. | Wavelet correction. Motion is also marked (5 SD or 2 OD, within 1 s) for quality control. |
| Filtering | Low-pass at 3 Hz, no high-pass | Low-pass at 0.5 Hz, no high-pass (`hmrR_BandpassFilt`) | None. Data are resampled to 5 Hz (1 Hz in the FIR pipeline). | 0.008-0.2 Hz |
| Slow drift | Not removed in the default stream | 3rd-order polynomial in the GLM | Handled by the GLM's prewhitening. Trend terms can be added. | Removed by the high-pass |
| Short channels | Not in the default stream. Available in the GLM. | In the GLM: the most correlated short channel (within 15 mm) | Off by default. Can be added to the GLM (all short channels), or removed beforehand with `ShortDistanceFilter`. | Regressed out before ISC, using the nearest usable short channel (default), the most correlated one, the average of all, or up to 6 principal components of all (`ssr.regressor`) |
| Accelerometers | Can be added to the GLM as extra regressors | Can be added to the GLM as extra regressors | Can be added to the GLM as extra regressors | Regressed out before ISC, when recorded |
| Extinction coefficients | Gratzer / Kollias | Wray et al. (1988) | Prahl's compilation | Gratzer / Kollias (Prahl's compilation) |
| Partial pathlength factor | 6 | 1 | 0.1 | 6 |
| Statistics | Block average, 5 s before to 30 s after onset | Block average, or a GLM fitted by ordinary least squares | GLM with AR-IRLS, then a mixed-effects model across people | None. Outputs are time series. |
| Synchrony between people | None found | None found. `hmrR_CrossCorrelation` compares channels within one recording. | `Hyperscanning`: prewhitened, robust correlation between two people, leaving out the first and last 10 s | Optional ISC tools, run after preprocessing |

Three practical consequences:

- **HbO and HbR values cannot be compared across toolboxes.** The pathlength factor alone changes the scale (6 vs 1 vs 0.1). Z-scoring removes
  the scale difference, but not the difference in extinction coefficients.
- **AnalyzIR's ready-made pipelines need triggers.** They drop recordings without stimulus events and cut the data to 30 s before the
  first event and 30 s after the last. A rest scan or a conversation without triggers needs a custom pipeline there.
- **AnalyzIR's `Hyperscanning` module does not compare partners with non-partners by default.** Setting `estimate_null` to true adds the
  non-partner pairs.

## Suggested toolbox by study type

| Study | Suggestion |
|---|---|
| Block or event-related task, one person at a time | Homer3 or AnalyzIR. Both estimate task responses, which this pipeline does not. |
| Event-related conversation analysis (annotated moments, such as human or LLM codes), with dyad-level ISC around those moments | This pipeline |
| Event-related conversation analysis, with each person's own response to the annotated moments | Homer3 or AnalyzIR, with the annotated moments as events in a GLM and speech as a regressor |
| Task study with a lot of motion or few trials | AnalyzIR may suit the data well, because its model gives motion spikes less weight instead of dropping trials. |
| Shared video or story (group-level or dyad-level ISC) | This pipeline |
| Whole conversation, asking whether partners' slow time courses rise and fall together (dyad-level ISC) | This pipeline |
| Whole conversation or other hyperscanning study, asking whether partners' signals change at the same moments, beyond what each person's own past signal predicts | AnalyzIR's `Hyperscanning` module |

## Code shared with the other toolboxes

- **From Homer2:** conversion to optical density and hemoglobin, motion detection, wavelet correction, CBSI and the bandpass filter are included in `toolbox/`.
- **From AnalyzIR:** `robustCorr` is an exact port of the robust correlation. The option is off by default
  ([Optional ISC checks](OPTIONAL_ISC_CHECKS.md)).

The Homer2 functions were also compared with Homer3 line by line. The results are under
[Included Homer2 functions compared with Homer3](REFERENCE.md#included-homer2-functions-compared-with-homer3) on the Reference page.

<details><summary><b>Sources</b></summary>

**Code read:**

- Homer2 v2.8, from a copy on GitHub ([geo-fang/fnirs-practicum](https://github.com/geo-fang/fnirs-practicum), `homer_v2_8`; I did not find an official Homer2 repo on GitHub), read 2026-12-20
- Homer3 v1.86 (`FuncRegistry/UserFunctions`), read 2026-10-29 and 2026-12-20
- Homer3 wiki, [Typical processing streams](https://github.com/BUNPC/Homer3/wiki/Typical-processing-streams), read 2026-12-20
- AnalyzIR, commit `c749411` ([huppertt/nirs-toolbox](https://github.com/huppertt/nirs-toolbox)), read 2026-12-20

**Papers:**

- Barker JW, Aarabi A, Huppert TJ (2013). Autoregressive model based algorithm for correcting motion and serially correlated errors in fNIRS. *Biomedical Optics Express* 4(8):1366-1379. doi:10.1364/BOE.4.001366
- Fishburn FA, Murty VP, Hlutkowsky CO, MacGillivray CE, Bemis LM, Murphy ME, Huppert TJ, Perlman SB (2018). Putting our heads together: interpersonal neural synchronization as a biological mechanism for shared intentionality. *Social Cognitive and Affective Neuroscience* 13(8):841-849. doi:10.1093/scan/nsy060
- Huppert TJ (2016). Commentary on the statistical properties of noise and its implication on general linear models in functional near-infrared spectroscopy. *Neurophotonics* 3(1):010401. doi:10.1117/1.NPh.3.1.010401
- Huppert TJ, Diamond SG, Franceschini MA, Boas DA (2009). HomER: a review of time-series analysis methods for near-infrared spectroscopy of the brain. *Applied Optics* 48(10):D280-D298. doi:10.1364/AO.48.00D280
- Santosa H, Aarabi A, Perlman SB, Huppert TJ (2017). Characterization and correction of the false-discovery rates in resting state connectivity using functional near-infrared spectroscopy. *Journal of Biomedical Optics* 22(5):055002. doi:10.1117/1.JBO.22.5.055002
- Santosa H, Zhai X, Fishburn F, Huppert T (2018). The NIRS Brain AnalyzIR Toolbox. *Algorithms* 11(5):73. doi:10.3390/a11050073
- Wray S, Cope M, Delpy DT, Wyatt JS, Reynolds EOR (1988). Characterization of the near infrared absorption spectra of cytochrome aa3 and haemoglobin for the non-invasive monitoring of cerebral oxygenation. *Biochimica et Biophysica Acta - Bioenergetics* 933(1):184-192. doi:10.1016/0005-2728(88)90069-2

</details>

---

**← Return to [the list of pages](../README.md#pages)**

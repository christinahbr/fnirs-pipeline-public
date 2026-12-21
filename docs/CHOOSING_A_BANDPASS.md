# Choosing a bandpass

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

The bandpass removes slow drift (high-pass cutoff) and fast physiological noise such as heartbeat (low-pass cutoff). The sources reviewed
here do not agree on one band for fNIRS. A review of 110 fNIRS papers found many different bands in use. The most common bandpass was
0.01-0.5 Hz, used by 18.4% of papers (Pinti et al., 2019). Best-practice guidance asks that whatever band is used be reported with its filter type,
order and cutoffs, rather than prescribing one (Yücel et al., 2021). For hyperscanning, the band of interest is usually chosen
arbitrarily (Zhou et al., 2026).

![Suggested bands by study type on a log frequency axis. Conversation: 0.005-0.15 Hz. Shared video or story: 0.008-0.2 Hz, the default and the band fNIRSpreProcessing used, with another band also reported. Block or event-related task with a GLM: 0.01-0.5 Hz, also the most common published band, with the option of handling drift in the GLM. Mayer waves sit inside every band.](images/band_choice.png)

<sub>Shaded ranges are the ones Yücel et al. (2016) used in their analysis: heartbeat 1-1.6 Hz, breathing 0.2-0.33 Hz and Mayer waves 0.06-0.14 Hz. The heartbeat range is close to the normal adult resting heart rate of 60 to 100 beats per minute ([American Heart Association](https://www.heart.org/en/healthy-living/fitness/fitness-basics/target-heart-rates)), or 1-1.67 Hz. Heart rates outside this range also occur, for example in active people.</sub>

**The default, 0.008-0.2 Hz, is inherited, not a recommendation.** fNIRSpreProcessing has always used this band. I kept 0.008-0.2 Hz as
the default so that new results stay comparable with results from that pipeline. The fNIRSpreProcessing code does not say where the
band came from. The band is a reasonable choice for slow, shared signals. A 0.008-0.2 Hz filter keeps fluctuations with periods from about 5 s to about
2 minutes, removes the heartbeat (~1.3 Hz) completely, and removes breathing (~0.25 Hz) partly (Pinti et al., 2019).

![Three bandpass ranges on a log frequency axis: 0.008-0.2 Hz (SCN lab precedent and the default), 0.005-0.15 Hz (suggested for conversation studies) and 0.01-0.5 Hz (most common in Pinti et al., 2019). Endothelial oscillations (0.005-0.021 Hz) overlap the low end of all three bands, Mayer waves (shaded 0.06-0.14 Hz) sit inside all three bands, and breathing (shaded 0.2-0.33 Hz) lies above the two narrower bands.](images/bandpass_ranges.png)

<sub>Endothelial oscillations at 0.005-0.021 Hz, measured in skin blood flow with laser Doppler (Stefanovska et al., 1999; Kvandal et al., 2006). Mayer waves near 0.1 Hz (Julien, 2006, as cited in Yücel et al., 2016), shaded at 0.06-0.14 Hz, the range Yücel et al. (2016) used in their analysis. Breathing shaded at 0.2-0.33 Hz, the respiration range Yücel et al. (2016) used. Yücel et al. give no source for either range.</sub>

The figure shows the three bands on one axis. All three keep Mayer waves, and the bands differ mainly at the edges: how much of the slow endothelial range each keeps and how far each reaches into breathing.

Other labs actively use these alternatives:

| Band | Used by | Trade-offs |
|---|---|---|
| 0.01-0.5 Hz | The most common band in Pinti et al.'s (2019) review; the fNIRS pipeline of the [Social Connection Lab](https://www.socolab.org/) (SoCo Lab, University of Southern California); the fNIRS ISC study of Somech et al. (2022) | Keeps faster activity and is closer to GLM guidance that the low-pass be "typically 0.5 Hz or higher" (Yücel et al., 2021). Lets more breathing-related signal through. |
| 0.005-0.15 Hz | The fNIRS pipeline of the [Computational Affective and Social Neuroscience Laboratory](https://mcnlab.uchicago.edu) (PI: YC Leong, University of Chicago), for example Lyu et al. (2024) | Keeps slower fluctuations (periods up to about 3 minutes), which matters if a stimulus drives changes that slow. Its low-pass sits below typical breathing rates (about 0.2-0.3 Hz), so the band removes more respiratory signal than the default. Its filter start-up artifact lasts longest of the three. **I suggest this band for conversation studies, especially without short-separation channels** (reasons in [Conversation studies](CONVERSATION_STUDIES.md)). |

These points apply to any band:

- **The high-pass must stay below the slowest signal you care about.** A cutoff of 0.01 Hz removes trends slower than about 100 s, so
  activity sustained for longer than that needs a lower cutoff, or the activity is attenuated and can be missed (Pinti et al., 2019;
  Yücel et al., 2021).
- **Mayer waves (~0.1 Hz) fall inside every band above** and cannot be removed by filtering. Short-channel regression is the tool for
  that kind of systemic signal (Yücel et al., 2021). Zhou et al. (2026) set the upper edge near 0.1 Hz partly for this reason.
- **Short-channel regression removes only the scalp part of slow oscillations.** Short channels see mostly the scalp, so slow
  oscillations in the brain's own blood vessels, which the long channels see and the short channels do not, stay in the signal. The
  endothelial range in the figure comes from skin blood flow (Stefanovska et al., 1999; Kvandal et al., 2006), and none of the
  sources reviewed here tested how much short-channel regression removes in that range.
- **Filter the whole recording, then cut analysis windows**, and keep windows away from the recording's start and end. A filter's
  start-up artifact lasts tens of seconds, longer for lower high-pass cutoffs ([Method notes](METHOD_NOTES.md)).
- **Filtering makes neighboring samples depend on each other, and narrower bands make this stronger.** A correlation then rests on
  fewer independent samples and varies more by chance. In simulated noise, a standard correlation test called 37-66% of unrelated
  pairs significant at p < .05, depending on the band. A circular-shift null, which keeps each signal's autocorrelation, kept the rate
  near 5% (Nastase et al., 2019).

  ![Panel A shows one simulated noise signal after each band; the narrower bands give smoother traces. Panel B shows the share of pairs of unrelated simulated signals called significant at p < .05: with a standard correlation test, 37% after 0.01-0.5 Hz, 58% after 0.008-0.2 Hz and 66% after 0.005-0.15 Hz; with a circular-shift null, 5%, 5% and 6%.](images/autocorr_false_positives.png)

  **The problem affects tests that count time points as observations.** Tests across people or dyads, with one value each, are
  not affected.

  | Affected: time points or windows are the observations | Not affected: people or dyads are the observations |
  |---|---|
  | Is this pair's correlation significant? (one dyad's r tested against its number of samples) | Do dyads with higher synchrony report feeling more connected? (one synchrony value per dyad, correlated across dyads) |
  | Is synchrony above chance in this window of the conversation? (sliding-window ISC tested window by window) | Is partner synchrony higher in one condition than another? (dyad means compared across dyads) |
  | Do two channels in the same person rise and fall together? (within-person connectivity tested against the number of samples) | Does a classifier tell high- from low-connection dyads? (accuracy tested by shuffling labels across dyads) |
  | Does a channel track a continuous signal, such as a rating dial or the speech envelope? (r tested against the number of samples) | Does activation predict later behavior? (one beta per person, tested across people) |

  Note: Tests across dyads answer a different question from tests within a pair. Average synchrony above zero does not show that
  the synchrony is specific to partners, because two people doing the same task line up somewhat anyway. A comparison with
  pseudo-pairs (each person matched with someone else's partner) answers that question.
- **For a GLM**, the low-pass is usually higher (Yücel et al., 2021), and slow drift and serially correlated noise are better
  modeled in the regression than removed by filtering (Huppert, 2016; Barker et al., 2013).
- **You can check a band on your own data.** Zhou et al. (2026) propose comparing synchrony in regular channels with synchrony in short
  channels across frequencies, and treating bands where regular channels exceed short ones as neural.
  The tool for this comparison, and why to confirm on held-out data, are under
  [Band check](OPTIONAL_ISC_CHECKS.md#band-check-iscbanddiagnostic) on the optional ISC checks page.
- **Report a sensitivity analysis** with at least one alternative band.

To use another band for a run, pass the band as an override (see [Settings and overrides](NEW_STUDY.md#settings-and-overrides)), for example
`FNIRS_PARAM_OVERRIDES='{"bandpass":{"hz":[0.01,0.5]}}'`. The band is saved in every output file (`pipelineParamsUsed.bandpass.hz`).

<details><summary><b>References</b></summary>

- Barker JW, Aarabi A, Huppert TJ (2013). Autoregressive model based algorithm for correcting motion and serially correlated errors in fNIRS. *Biomedical Optics Express* 4(8):1366-1379. doi:10.1364/BOE.4.001366
- Huppert TJ (2016). Commentary on the statistical properties of noise and its implication on general linear models in functional near-infrared spectroscopy. *Neurophotonics* 3(1):010401. doi:10.1117/1.NPh.3.1.010401
- Julien C (2006). The enigma of Mayer waves: facts and models. *Cardiovascular Research* 70(1):12-21. doi:10.1016/j.cardiores.2005.11.008
- Kvandal P, Landsverk SA, Bernjak A, Stefanovska A, Kvernmo HD, Kirkebøen KA (2006). Low-frequency oscillations of the laser Doppler perfusion signal in human skin. *Microvascular Research* 72(3):120-127. doi:10.1016/j.mvr.2006.05.006
- Lyu Y, Su Z, Neumann D, Meidenbauer KL, Leong YC (2024). Hostile attribution bias shapes neural synchrony in the left ventromedial prefrontal cortex during ambiguous social narratives. *Journal of Neuroscience* 44(9):e1252232024. doi:10.1523/JNEUROSCI.1252-23.2024
- McFarland DH (2001). Respiratory markers of conversational interaction. *Journal of Speech, Language, and Hearing Research* 44(1):128-143. doi:10.1044/1092-4388(2001/012)
- Nastase SA, Gazzola V, Hasson U, Keysers C (2019). Measuring shared responses across subjects using intersubject correlation. *Social Cognitive and Affective Neuroscience* 14(6):667-685. doi:10.1093/scan/nsz037
- Pinti P, et al. (2019). Current status and issues regarding pre-processing of fNIRS neuroimaging data: an investigation of diverse signal filtering methods within a general linear model framework. *Frontiers in Human Neuroscience* 12:505. doi:10.3389/fnhum.2018.00505
- Rochet-Capellan A, Fuchs S (2014). Take a breath and take the turn: how breathing meets turns in spontaneous dialogue. *Philosophical Transactions of the Royal Society B* 369(1658):20130399. doi:10.1098/rstb.2013.0399
- Somech N, et al. (2022). Functional near-infrared spectroscopy imaging of the prefrontal cortex during a naturalistic comedy movie. *Frontiers in Neuroscience* 16:913540. doi:10.3389/fnins.2022.913540
- Stefanovska A, Bračič M, Kvernmo HD (1999). Wavelet analysis of oscillations in the peripheral blood circulation measured by laser Doppler technique. *IEEE Transactions on Biomedical Engineering* 46(10):1230-1239. doi:10.1109/10.790500
- Yücel MA, et al. (2021). Best practices for fNIRS publications. *Neurophotonics* 8(1):012101. doi:10.1117/1.NPh.8.1.012101
- Yücel MA, Selb J, Aasted CM, Lin PY, Borsook D, Becerra L, Boas DA (2016). Mayer waves reduce the accuracy of estimated hemodynamic response functions in functional near-infrared spectroscopy. *Biomedical Optics Express* 7(8):3078. doi:10.1364/BOE.7.003078
- Zhou X, Ng FFY, Wong PCM (2026). Addressing arbitrary choices of frequency band of interest in fNIRS hyperscanning. *Scientific Reports* 16:19400. doi:10.1038/s41598-026-50540-z

</details>

---

**← Return to [Conversation studies](CONVERSATION_STUDIES.md)**

**Continue to [Reporting preprocessing in a paper](REPORTING.md) →**

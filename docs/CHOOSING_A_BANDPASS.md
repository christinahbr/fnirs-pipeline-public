# Choosing a bandpass

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

The bandpass removes slow drift (high-pass cutoff) and fast physiological noise such as heartbeat (low-pass cutoff). The sources reviewed
here do not agree on one band for fNIRS. A review of 110 fNIRS papers found many different bands in use. The most common band-pass was
0.01-0.5 Hz, used by 18.4% of papers (Pinti et al., 2019). Best-practice guidance asks that whatever band is used be reported with its filter type,
order and cutoffs, rather than prescribing one (Yücel et al., 2021). For hyperscanning, the band of interest is usually chosen
arbitrarily (Zhou et al., 2026).

**The default, 0.008-0.2 Hz, is inherited, not a recommendation.** fNIRSpreProcessing has always used this band. I kept 0.008-0.2 Hz as
the default so that new results stay comparable with results from that pipeline. The fNIRSpreProcessing code does not say where the
band came from. The band is a reasonable choice for slow, shared signals. A 0.008-0.2 Hz filter keeps fluctuations with periods from about 5 s to about
2 minutes, removes the heartbeat (~1.3 Hz) completely, and removes breathing (~0.25 Hz) partly (Pinti et al., 2019).

![Three band-pass ranges on a log frequency axis: 0.008-0.2 Hz (SCN lab precedent and the default), 0.005-0.15 Hz (suggested for conversation studies) and 0.01-0.5 Hz (most common in Pinti et al., 2019). Slow drift lies below 0.005 Hz, Mayer waves sit near 0.1 Hz inside all three bands, and breathing spans about 0.2-0.4 Hz.](images/bandpass_ranges.png)

The figure shows the three bands on one axis. All three keep Mayer waves, and the bands differ mainly at the edges: how much slow drift each keeps and how far each reaches into breathing.

Other labs actively use these alternatives:

| Band | Used by | Trade-offs |
|---|---|---|
| 0.01-0.5 Hz | The most common band in Pinti et al.'s (2019) review; the fNIRS pipeline of the [Social Connection Lab](https://www.socolab.org/) (SoCo Lab, University of Southern California); the fNIRS ISC study of Somech et al. (2022) | Keeps faster activity and is closer to GLM guidance that the low-pass be "typically 0.5 Hz or higher" (Yücel et al., 2021). Lets more breathing-related signal through. |
| 0.005-0.15 Hz | The fNIRS pipeline of the [Computational Affective and Social Neuroscience Laboratory](https://mcnlab.uchicago.edu) (PI: YC Leong, University of Chicago), for example Lyu et al. (2024) | Keeps slower fluctuations (periods up to about 3 minutes), which matters if a stimulus drives changes that slow. Its low-pass sits below typical breathing rates (about 0.2-0.3 Hz), so the band removes more respiratory signal than the default. **I suggest this band for conversation studies, especially without short-separation channels.** Breathing in conversation follows speaking turns, and partners' breathing can line up around turn changes (McFarland, 2001; Rochet-Capellan & Fuchs, 2014). Respiratory signal that gets through the filter could therefore look like neural synchrony. Its filter start-up artifact lasts longest of the three. |

These points apply to any band:

- **The high-pass must stay below the slowest signal you care about.** A cutoff of 0.01 Hz removes trends slower than about 100 s, so
  activity sustained for longer than that needs a lower cutoff, or the activity is attenuated and can be missed (Pinti et al., 2019;
  Yücel et al., 2021).
- **Mayer waves (~0.1 Hz) fall inside every band above** and cannot be removed by filtering. Short-separation regression is the tool for
  that kind of systemic signal (Yücel et al., 2021). Zhou et al. (2026) set the upper edge near 0.1 Hz partly for this reason.
- **Filter the whole recording, then cut analysis windows**, and keep windows away from the recording's start and end. A filter's
  start-up artifact lasts tens of seconds, longer for lower high-pass cutoffs (`docs/METHOD_NOTES.md`).
- **For a GLM**, the low-pass is usually higher (Yücel et al., 2021), and slow drift and serially correlated noise are better
  modeled in the regression than removed by filtering (Huppert, 2016; Barker et al., 2013).
- **You can check a band on your own data.** Zhou et al. (2026) propose comparing synchrony in regular channels with synchrony in short
  channels across frequencies, and treating bands where regular channels exceed short ones as neural.
  `toolbox/5_qualityControl/iscBandDiagnostic.m` implements this comparison. Choosing the band and testing on the same data is
  circular, so confirm on held-out data.
- **Report a sensitivity analysis** with at least one alternative band.

To use another band for a run, pass the band as an override (see [Settings and overrides](NEW_STUDY.md#settings-and-overrides)), for example
`FNIRS_PARAM_OVERRIDES='{"bandpass":{"hz":[0.01,0.5]}}'`. The band is saved in every output file (`pipelineParamsUsed.bandpass.hz`).

**References**

- Luke R, et al. (2025). NIRS-BIDS: Brain Imaging Data Structure extended to near-infrared spectroscopy. *Scientific Data*. doi:10.1038/s41597-024-04136-9 (data organization)
- Barker JW, Aarabi A, Huppert TJ (2013). Autoregressive model based algorithm for correcting motion and serially correlated errors in fNIRS. *Biomedical Optics Express* 4(8):1366-1379. doi:10.1364/BOE.4.001366
- Huppert TJ (2016). Commentary on the statistical properties of noise and its implication on general linear models in functional near-infrared spectroscopy. *Neurophotonics* 3(1):010401. doi:10.1117/1.NPh.3.1.010401
- Lyu Y, Su Z, Neumann D, Meidenbauer KL, Leong YC (2024). Hostile attribution bias shapes neural synchrony in the left ventromedial prefrontal cortex during ambiguous social narratives. *Journal of Neuroscience* 44(9):e1252232024. doi:10.1523/JNEUROSCI.1252-23.2024
- McFarland DH (2001). Respiratory markers of conversational interaction. *Journal of Speech, Language, and Hearing Research* 44(1):128-143. doi:10.1044/1092-4388(2001/012)
- Pinti P, et al. (2019). Current status and issues regarding pre-processing of fNIRS neuroimaging data: an investigation of diverse signal filtering methods within a general linear model framework. *Frontiers in Human Neuroscience* 12:505. doi:10.3389/fnhum.2018.00505
- Rochet-Capellan A, Fuchs S (2014). Take a breath and take the turn: how breathing meets turns in spontaneous dialogue. *Philosophical Transactions of the Royal Society B* 369(1658):20130399. doi:10.1098/rstb.2013.0399
- Somech N, et al. (2022). Functional near-infrared spectroscopy imaging of the prefrontal cortex during a naturalistic comedy movie. *Frontiers in Neuroscience* 16:913540. doi:10.3389/fnins.2022.913540
- Yücel MA, et al. (2021). Best practices for fNIRS publications. *Neurophotonics* 8(1):012101. doi:10.1117/1.NPh.8.1.012101
- Zhou X, Ng FFY, Wong PCM (2026). Addressing arbitrary choices of frequency band of interest in fNIRS hyperscanning. *Scientific Reports* 16:19400. doi:10.1038/s41598-026-50540-z

---

**← Return to [Conversation studies](CONVERSATION_STUDIES.md)**

**Continue to [Reporting preprocessing in a paper](REPORTING.md) →**

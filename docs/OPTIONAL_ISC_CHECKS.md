# Optional ISC checks

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

> [!NOTE]
> None of the tools on this page run during preprocessing. You call them yourself, after preprocessing, to check an
> inter-subject correlation (ISC) or partner-coupling result. The preprocessed outputs never pass through them.

The tools are in `toolbox/5_qualityControl/`. Their settings are in the `isc` section of `settings/defaults.json` and are
listed in [ISC analysis settings](PARAMETERS.md#isc-analysis-settings-iscbanddiagnostic-iscedgesensitivity-dyadedgesensitivity-motioncensormask-isccensored).

## Overview of the tools

| Tool | Question | Kind of ISC | Data needed | Null |
|---|---|---|---|---|
| `iscBandDiagnostic` | In which bands is synchrony larger in regular channels than in short channels? | Group (each person vs the mean of everyone else) | Full recordings preprocessed with a wide band, e.g. 0.002-1.2 Hz | Circular shift |
| `iscEdgeSensitivity` | Does group ISC change with the trim at the window edges? | Group | Full recordings, wide band, plus each window's start and end | Circular shift |
| `dyadEdgeSensitivity` | Does partner coupling change with the trim at the window edges? | Partner (homologous channels) | Full recordings of both partners, wide band, plus each window's start and end | Re-paired dyads |
| `motionCensorMask` + `iscCensored` | Does partner ISC change when samples flagged as motion are left out? | Partner | Preprocessed outputs (any band), already cut to the window | None; gives r per channel |
| `robustCorr` | Do a few outlying samples drive a correlation? | Any | Any two or more series | None; gives r |

**The nulls.** A circular shift moves each person's whole series by a random offset, so each signal keeps its autocorrelation
and only the alignment between people is broken (Nastase et al., 2019). Re-paired dyads match partner 1 of one dyad with
partner 2 of another. Both nulls account for the dependence between neighboring samples that filtering creates (see
[Choosing a bandpass](CHOOSING_A_BANDPASS.md)). A standard correlation test does not.

## Band check: `iscBandDiagnostic`

Short channels see mostly the scalp. If synchrony in short channels is as large as in regular channels at some frequency, the
shared signal at that frequency is likely systemic (blood pressure, breathing) or motion rather than cortical. The tool follows
Zhou et al. (2026).

- **Preprocess again with a wide band** (for example `bandpassHz = [0.002 1.2]`), so the bands you want to compare are still in
  the data. The tool then filters each band itself.
- **Give the full recordings and the window positions** (`opts.segments`). Each recording is filtered whole and the window is cut
  afterwards (see [Handling recording edges](METHOD_NOTES.md#handling-recording-edges)).
- **The tool computes group ISC, not partner synchrony.** For conversations, the group version answers whether a band carries
  signal shared across everyone in the same task, which is a different question from whether partners are in sync.

```matlab
T = iscBandDiagnostic(data, isShort, fs, [0.01 0.5; 0.008 0.2; 0.005 0.15], struct('segments', seg));
```

`T` has one row per band, with long-channel ISC, short-channel ISC, their difference, the 95th percentile of each null and
one-sided p values.

> [!NOTE]
> I suggest choosing the band on one dataset or time point and testing on another, because a band picked for its strong
> synchrony will tend to show strong synchrony in the same data (Zhou et al., 2026).

## Edge checks: `iscEdgeSensitivity` and `dyadEdgeSensitivity`

These run the edge protocol in [Handling recording edges](METHOD_NOTES.md#handling-recording-edges): filter each recording
whole, cut the window, report results at the chosen trim and at 0, 5 and 10 s, and repeat without windows that start within
10 s of the recording start. `iscEdgeSensitivity` does this for group ISC (through `iscBandDiagnostic`) and
`dyadEdgeSensitivity` for partner coupling.

```matlab
R = iscEdgeSensitivity(data, isShort, fs, [0.008 0.2], struct('segments', seg, 'ids', {ids}));
D = dyadEdgeSensitivity(X1, X2, win1, win2, fs, [0.008 0.2]);
```

`R.table` and `D.table` have one row per trim and variant. `R.excluded` and `D.excluded` list the scans left out of the
near-start variant. A trim above `isc.edgeSec` (10 s) stops with an error.

## Motion censoring: `motionCensorMask` and `iscCensored`

Every preprocessed output stores motion flags (`motionFlags`), which mark samples; flagging itself corrects nothing.
`motionCensorMask` combines the partners' flags for one scan: a sample of a channel is left out if the sample is flagged for
either partner, so both partners' correlation uses the same samples. `iscCensored` then computes the partner correlation per
channel without those samples. I am not aware of an established standard for censoring motion in fNIRS ISC, so I suggest
reporting the censored result next to the uncensored one (see
[Motion censoring as a sensitivity analysis](OUTPUTS.md#motion-censoring-as-a-sensitivity-analysis)).

```matlab
[mask, info] = motionCensorMask({load(f1), load(f2)}, struct('segments', seg));
R = iscCensored(x1, x2, mask);
```

`info.fracCensored` gives the share of the window left out per channel. A channel's r is NaN when less than half the window
remains (`isc.minValid`).

## Robust correlation: `robustCorr`

`robustCorr` is AnalyzIR's robust correlation, ported exactly: samples that are outliers in any of the series are down-weighted
in all of them before an ordinary correlation is taken. Setting `isc.robust` to true makes the ISC tools above use the robust
correlation instead of Pearson.

```matlab
R = robustCorr([x1(:, ch) x2(:, ch)]);
```

## References

<details>
<summary>Show references</summary>

- Nastase, S. A., Gazzola, V., Hasson, U., & Keysers, C. (2019). Measuring shared responses across subjects using intersubject
  correlation. *Social Cognitive and Affective Neuroscience, 14*(6), 667-685. https://doi.org/10.1093/scan/nsz037
- Zhou, X., Ng, F. F. Y., & Wong, P. C. M. (2026). Addressing arbitrary choices of frequency band of interest in fNIRS
  hyperscanning. *Scientific Reports, 16*, 19400. https://doi.org/10.1038/s41598-026-50540-z

</details>

---

**← Return to [Conversation studies](CONVERSATION_STUDIES.md)**

**Continue to [Reporting preprocessing in a paper](REPORTING.md) →**

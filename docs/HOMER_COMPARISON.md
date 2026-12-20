# Comparison of included Homer2 functions with Homer3

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

The functions were compared line by line with Homer3 (v1.86, `FuncRegistry/UserFunctions`):

| Step | Comparison with Homer3 |
|---|---|
| Intensity to optical density | The two are identical. |
| Motion detection (`hmrMotionArtifactByChannel`) | The method is identical, but the thresholds differ. In the order SD threshold / amplitude threshold / tMotion / tMask, this toolbox's defaults (inherited from fNIRSpreProcessing) are 5 / 2 / 1 s / 1 s, and Homer3's defaults are 50 / 5 / 0.5 s / 1 s. |
| Wavelet motion correction (this toolbox's default) | The two are identical (db2, 4 levels, IQR 1.5). |
| CBSI | The two are identical. |
| Bandpass | Both use the same filter (Butterworth, low-pass order 3 then high-pass order 5, zero-phase), computed in a different numerical form. At fNIRS sampling rates the two agree to about 1 part in 10,000. When data contain gaps, this toolbox skips only the channels with gaps; Homer3 skips the whole filter. |
| Optical density to concentration | Both use the same equation, but with a **different default extinction-coefficient table**. This toolbox uses Gratzer / Kollias (as fNIRSpreProcessing did); Homer3 uses Wray et al. (1988). At 760/850 nm the conversion weights differ by 2-5%; at 690/830 nm they differ by up to about 50% for HbR. This changes how much of each wavelength goes into HbO vs HbR, so results differ from Homer3's even after z-scoring. Homer3 also assumes probe positions in mm and a partial pathlength factor of 1 by default. This toolbox reads the unit stated in the file and uses a partial pathlength factor of 6 for both wavelengths (`ppf` [6 6]). |
| PCA (`'legacyPCA'`, removed) | This method differs from Homer3's PCA and has known bugs ([Method notes](METHOD_NOTES.md)). The method has been removed from the toolbox, and choosing the method is an error. Targeted PCA (`'tpca'`) is this toolbox's own corrected version. |
| Short-separation regression | Homer3 runs this regression inside its GLM (general linear model), choosing the most correlated short channel. Here the regression is a separate step that regresses each long channel on its nearest short channel over the whole recording, because ISC analyses have no GLM. |

The comparison was made by reading both code bases line by line (2026-10-29), with Homer3 v1.86 (`FuncRegistry/UserFunctions`). The toolbox's copies of the Homer2 functions match the copies in fNIRSpreProcessing, with two exceptions. In `hmrBandpassFilt`, the filter orders are now arguments. The short-channel regression is now `shortSeparationRegression`, based on NIRx's `hmrSSR.m` and the published formula; the new function can exclude bad short channels, and its units were checked.

---

**← Return to [Reference](REFERENCE.md)**

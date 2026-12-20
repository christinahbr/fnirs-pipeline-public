# Reporting preprocessing in a paper

This page is part of the [fnirs-pipeline guide](../README.md#pages). The other pages are listed there.

`pipelineParamsUsed` in any output file has every value. Below is a paragraph for the default settings that you can adapt. Bracketed
parts depend on your data and settings.

> fNIRS data were preprocessed in MATLAB with the fnirs-pipeline toolbox (commit [hash], adapted from fNIRSpreProcessing and
> Homer2; Huppert et al., 2009). Channels with saturation lasting 2 s or more, or with a spectral quality index (quartile coefficient of
> dispersion) below 0.6 − 0.03 × sampling rate, were excluded; shorter gaps were interpolated. Light intensity was converted to optical
> density, and motion artifacts were corrected with wavelet filtering (Daubechies 2 wavelet, coefficients beyond 1.5 × the interquartile
> range removed; Molavi & Dumont, 2012). Data were band-pass filtered at 0.008-0.2 Hz (zero-phase Butterworth; 5th-order high-pass,
> 3rd-order low-pass). [Motion measured by the accelerometers and gyroscopes was regressed out: each sensor channel and its motion energy,
> band-passed like the optical data, were reduced to at most 8 principal components (95% of variance).] [Each long channel was regressed
> on its nearest short-separation channel (< 15 mm) over the whole band-passed recording (Saager & Berger, 2005; Gagnon et al., 2012); long
> channels whose nearest short channel failed the channel screen used the nearest usable short channel.] Optical density
> was converted to oxy- and deoxyhemoglobin with the modified Beer-Lambert law (Delpy et al., 1988; partial pathlength factor 6;
> extinction coefficients from Prahl's compilation of Gratzer and Kollias) and z-scored over the whole recording. [Analysis windows were cut after filtering, at least 10 s from the
> recording edges.]

Full references are in `docs/PARAMETERS.md`. Report any setting you changed.

Two errors appear in published methods sections that describe this bad-channel screen, so check your wording against the code:

- The first error is the direction of the QCoD rule. A channel is excluded when its QCoD falls **below** the threshold (a low value
  means a noise-like spectrum). Several methods sections say channels were removed when QCoD "exceeded" the cutoff, which is the
  opposite of what the code does.
- The second error is the 2-second clause. "2 s or more" belongs to the saturation check (a run of saturated or missing samples that
  long). The QCoD screen has no duration, because QCoD is computed once over the whole recording. Some methods sections attach the 2 s to
  the QCoD criterion.

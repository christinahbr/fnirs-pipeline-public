`TDDR.m` is the reference implementation by Frank Fishburn, copied unchanged from
https://github.com/frankfishburn/TDDR (commit 2b104674fdf39027f5148d7d97f61b60bad9327c), under the MIT license in `LICENSE`.

Fishburn, F. A., Ludlum, R. S., Vaidya, C. J., & Medvedev, A. V. (2019). Temporal Derivative Distribution Repair (TDDR):
A motion correction method for fNIRS. *NeuroImage, 184*, 171-179. https://doi.org/10.1016/j.neuroimage.2018.09.025

The pipeline calls it through `../motionCorrectTDDR.m`, which passes only the channels in use.

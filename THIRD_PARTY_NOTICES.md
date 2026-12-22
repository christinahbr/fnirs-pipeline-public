# Third-party code

This repository includes or adapts code from the projects below. Their terms apply to those files.

| Code | Where | Source | Terms |
|---|---|---|---|
| fNIRSpreProcessing | most of `toolbox/` | Ashley Binnquist, https://github.com/abinnquist/fNIRSpreProcessing | MIT (declared in that repo's `CITATION.cff`) |
| preprocessingfNIRS | the pipeline's structure and parts of `toolbox/` | Shannon Burns, https://github.com/smburns47/preprocessingfNIRS | MIT, copyright (c) 2018 smburns47; `licenses/PREPROCESSINGFNIRS_LICENSE.txt` |
| Homer functions (`hmr*.m`, `GetExtinctions.m`) | `toolbox/4_filtering/` | Homer2 (Huppert et al., 2009); The General Hospital Corporation | BSD-style Homer2 license, in `licenses/HOMER2_LICENSE.txt`. `MakeFilter.m` also carries its own MGH notice. |
| Wavelet motion correction | `hmrMotionCorrectWavelet.m`, `toolbox/4_filtering/motionCorrs/Wavelet/` | Behnam Molavi, adapted for Homer2 (Molavi & Dumont, 2012) | The Homer2 terms apply (see the file headers and `licenses/HOMER2_LICENSE.txt`). |
| Homer3 ports: targeted PCA, spline, spline + Savitzky-Golay, temporally embedded CCA | `hmrMotionCorrectTPCA.m`, `hmrMotionCorrectSpline.m`, `hmrMotionCorrectSplineSG.m`, `toolbox/4_filtering/tcca/` | Homer3 (https://github.com/BUNPC/Homer3): `hmrR_MotionCorrectPCArecurse`/`hmrR_MotionCorrectPCA` (Yücel et al., 2014), `hmrR_MotionCorrectSpline` (Scholkmann et al., 2010), `hmrR_MotionCorrectSplineSG` by Sahar Jahani (Jahani et al., 2018), and `hmrR_tCCA`/`rtcca` by Alexander von Lühmann (von Lühmann et al., 2020). `cshrink` in the tCCA code is a reduced form of `clsutil_shrinkage` from the BBCI toolbox (https://github.com/bbci/bbci_public). | Homer3 license (BSD 2-clause), copyright 2015 David Boas, Jay Dubb, Ted Huppert, in `licenses/HOMER3_LICENSE.txt`; `cshrink`: MIT, copyright 2015 The BBCI Group, in `licenses/BBCI_LICENSE.txt`. |
| Spatial PC filter method | `toolbox/4_filtering/motionCorrs/spatialPCFilter.m` | Zhang, Noah & Hirsch (2016), *Neurophotonics* 3(1):015004, doi:10.1117/1.NPh.3.1.015004. The code was written here from the paper; an earlier version came from preprocessingfNIRS. | This repo's MIT license |
| `inpaint_nans` | `toolbox/3_removeNoisy/Inpaint_nans/` | John D'Errico | BSD; `license.txt` in that folder |

The Homer2 license states that the software was designed for research purposes only, has not been reviewed or approved by the FDA or any other agency, and that clinical applications are neither recommended nor advised. That applies to this pipeline, which relies on those functions.

`shortSeparationRegression.m` is based on `hmrSSR.m` by NIRx Medical Technologies and implements the published formula (Saager & Berger, 2005; Scholkmann et al., 2014). Earlier versions of this pipeline used `hmrSSR.m`; results were checked against it and are identical.

% [code, name] = motionCorrMethod(m)
%
% Motion-correction methods are chosen by name (since 2026-12-07; numbers are not accepted). This is the one place where a name is
% turned into the internal number fNIRSFilterPipeline branches on.
%
%   name                  what it does
%   'wavelet'             wavelet filtering (Molavi & Dumont, 2012); the default
%   'tpca'                targeted PCA in optical density (Yücel et al., 2014)
%   'spatialPC'           spatial principal-component filter (Zhang, Noah & Hirsch, 2016); needs channel coordinates
%   'cbsi'                correlation-based signal improvement (Cui, Bray & Reiss, 2010)
%   'tddr'                temporal derivative distribution repair in optical density (Fishburn et al., 2019)
%   'spline'              spline interpolation of motion-flagged segments in optical density (Scholkmann et al., 2010);
%                         needs the Curve Fitting Toolbox
%   'splineWavelet'       spline interpolation, then wavelet filtering (Di Lorenzo et al., 2019); needs the Curve Fitting Toolbox
%   'splineSG'            spline + Savitzky-Golay filtering with its own baseline-shift detector (Jahani et al., 2018);
%                         needs the Curve Fitting Toolbox
%   'ssrOnly'             no motion correction, short-channel regression on (whatever ssr.doSSR says)
%   'none'                no motion-correction step (short-channel and accelerometer regression follow their settings)
%   ('baselineVolatility') baseline volatility correction: removed 2026-12-20 (ran on raw intensity; skipped both regressions)
%   ('legacyPCA')         the SCN lab's PCA by channel: removed 2026-11-24 (it wrote corrected data back to the wrong rows)
%
% m     : a name above (case-insensitive)
% code  : the internal number (not a user setting)
% name  : the canonical name, saved with outputs
function [code, name] = motionCorrMethod(m)
    names = {'baselineVolatility', 'spatialPC', 'legacyPCA', 'cbsi', 'wavelet', 'ssrOnly', 'none', 'tpca', 'tddr', 'spline', 'splineWavelet', 'splineSG'};   % position = internal number
    usable = names([2 4 5 6 7 8 9 10 11 12]);
    if isstring(m) && isscalar(m), m = char(m); end
    if isnumeric(m)
        error('motionCorrMethod:number', 'Motion correction is chosen by name (since 2026-12-07): %s. Numbers are not accepted.', strjoin(usable, ', '));
    end
    if ~ischar(m), error('motionCorrMethod:unknown', 'Motion correction must be a method name: %s.', strjoin(usable, ', ')); end
    k = find(strcmpi(m, names), 1);
    if isempty(k), error('motionCorrMethod:unknown', 'Unknown motion-correction method ''%s''. Use one of: %s.', m, strjoin(usable, ', ')); end
    if k == 1
        error('motionCorrMethod:removed', ['Baseline volatility correction (baselineVolatility) was removed on 2026-12-20: the method ' ...
            'ran on raw intensity, so short-channel and accelerometer regression were skipped (docs/MOTION.md). ' ...
            'Use ''wavelet'' (the default), ''tpca'' (targeted PCA) or ''tddr''. To reproduce old outputs made with it, use the lab''s fNIRSpreProcessing repository.']);
    end
    if k == 3
        error('motionCorrMethod:removed', ['The lab''s PCA by channel (legacyPCA) was removed on 2026-11-24: it ran on raw intensity, ' ...
            'pooled the motion segments of all channels and wrote the result back to the wrong rows (docs/MOTION.md). ' ...
            'Use ''wavelet'' (the default) or ''tpca'' (targeted PCA in optical density). To reproduce old outputs made with it, use the lab''s fNIRSpreProcessing repository.']);
    end
    code = k; name = names{k};
end

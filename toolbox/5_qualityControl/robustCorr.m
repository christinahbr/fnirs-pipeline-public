% R = robustCorr(d)
%
% Robust correlation matrix of the columns of d: AnalyzIR's robust_corrcoef as used by its connectivity analysis
% (nirs.sFC.ar_corr calls nirs.math.robust_corrcoef2, whose function is named robust_corrcoef), after Shevlyakov & Smirnov (2011),
% Robust estimation of the correlation coefficient: an attempt of survey, Austrian Journal of Statistics 40(1&2), 147-156.
% Ported exactly from huppertt/nirs-toolbox, +nirs/+math/robust_corrcoef2.m, commit c749411ecf3b9f81c26004993924b39166cd5fce:
%   1. NaN samples are set to 0 and left out of the final correlation (AnalyzIR keeps the rows where the FIRST column is valid);
%   2. each column is centred on its median and divided by 1.4826 x its median absolute deviation;
%   3. each column gets Tukey bisquare-type weights w = (1 - u^2) for |u| < 1, else 0, with u = x / (s * 4.685) and
%      s = mean absolute deviation / 0.6745 (AnalyzIR's wfun);
%   4. the JOINT weight of a sample is the minimum over the columns, so a sample that is an outlier in any column is down-weighted
%      in all of them ("weight the whole model first to down-weight global motion artifacts");
%   5. every row is multiplied by its joint weight and an ordinary Pearson correlation (corrcoef) is taken.
% Not ported: AnalyzIR's p-values (they assume independent samples; the toolbox's ISC tests use permutation nulls instead).
% Used by the ISC tools when isc.robust = true (off by default; see the isc.robust note in settings/defaults.json).
function R = robustCorr(d)
    mask = ~isnan(d);
    d(isnan(d)) = 0;
    d = d - median(d, 1);
    d = d ./ (1.4826 * mad(d, 1, 1));
    W = ones(size(d, 1), 1);
    for k = 1:size(d, 2), W = min(W, wfun(d(:, k))); end
    d = W .* d;
    lst = mask(:, 1);
    R = corrcoef(d(lst, :));
end

function w = wfun(r)
    s = mad(r, 0) / 0.6745;
    r = r / s / 4.685;
    w = (1 - r .^ 2) .* (r < 1 & r > -1);
end

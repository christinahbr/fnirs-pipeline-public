% [d, info] = tccaRegress(d, longIdx, Aaux)
%
% Removes tCCA regressors from long channels by least squares (each listed column of d on [1, Aaux]; the channel mean is
% kept). In von Lühmann et al. (2020) and Homer3 the regressors enter the GLM next to the task regressors; with no task
% model (conversation, rest, video watching) that GLM reduces to this nuisance regression.
% info.r2 : share of each long column's variance explained by the regressors.
function [d, info] = tccaRegress(d, longIdx, Aaux)
    X = [ones(size(Aaux,1),1) Aaux];
    info.r2 = nan(1, numel(longIdx));
    for k = 1:numel(longIdx)
        j = longIdx(k); y = d(:, j);
        if any(~isfinite(y)), continue, end
        b = X \ y; r = y - X(:,2:end) * b(2:end);
        info.r2(k) = 1 - var(r - mean(r)) / var(y);
        d(:, j) = r;
    end
end

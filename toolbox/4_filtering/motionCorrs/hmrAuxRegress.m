% [dout, r2] = hmrAuxRegress(din, R)
%
% Removes motion regressors R (T x k, e.g. from auxMotionRegressors) from every column of din
% (optical density, T x nMeas) by ordinary least squares, one fit per column. NaN samples are ignored
% in the fit and left as NaN. The column means are kept (only the fitted motion component is removed).
% r2 is the fraction of each column's variance explained by R.
function [dout, r2] = hmrAuxRegress(din, R)
    dout = din; r2 = nan(1, size(din, 2));
    Rz = R - mean(R, 1);
    for j = 1:size(din, 2)
        y = din(:, j); ok = ~isnan(y);
        if sum(ok) <= size(Rz, 2) + 1, continue, end
        yc = y(ok) - mean(y(ok));
        b = Rz(ok, :) \ yc;
        fit = Rz(ok, :) * b;
        dout(ok, j) = y(ok) - fit;
        v = sum(yc.^2);
        if v > 0, r2(j) = 1 - sum((yc - fit).^2) / v; end
    end
end

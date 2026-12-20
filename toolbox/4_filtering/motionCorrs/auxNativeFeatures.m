% [F, names] = auxNativeFeatures(aux, tOpt, opts)
%
% Turns NATIVE-rate aux channels (loadSnirfAux) into features on the optical time grid tOpt:
%   * the mean of every aux channel inside each optical sample interval (a boxcar anti-alias average), and
%   * one MOTION-ENERGY series per sensor and unit: the RMS inside each optical interval of the vector norm of the
%     3 axes (accelerometer: after removing the slow/gravity part with a 1 s moving average; gyroscope: as is).
% The energy features are what the resampled .nirs copy loses: brief rotations or knocks that occupy only a fraction of a
% 0.2 s optical sample.
% opts.units : restrict to these unit numbers, e.g. [1] or [2] (default: all)
function [F, names] = auxNativeFeatures(aux, tOpt, opts)
    if nargin < 3, opts = struct(); end
    units = []; if isfield(opts, 'units'), units = opts.units; end
    if isfield(opts, 'nativeDetrendSec'), detrendSec = opts.nativeDetrendSec; else, Pn = pipelineParams(); detrendSec = Pn.aux.nativeDetrendSec; end   % from the parameter set (aux.nativeDetrendSec)
    tOpt = tOpt(:); nT = numel(tOpt); dt = median(diff(tOpt)); t0 = tOpt(1) - dt/2;
    ch = aux.ch; if ~isempty(units), ch = ch(ismember([ch.unit], units)); end
    F = zeros(nT, 0); names = {};
    if isempty(ch), return, end
    binf = @(t, v) bin_mean(t, v, t0, dt, nT);
    for k = 1:numel(ch)
        F(:, end+1) = binf(ch(k).t, ch(k).y); names{end+1} = ch(k).name; %#ok<AGROW>
    end
    keys = unique(cellfun(@(s,u) sprintf('%s_%d', s, u), {ch.sensor}, num2cell([ch.unit]), 'UniformOutput', false));
    for q = 1:numel(keys)
        sel = find(arrayfun(@(c) strcmp(sprintf('%s_%d', c.sensor, c.unit), keys{q}) && ~isempty(c.sensor), ch));
        if numel(sel) < 2, continue, end
        n = min(arrayfun(@(i) numel(ch(i).y), sel)); Y = zeros(n, numel(sel));
        for j = 1:numel(sel), Y(:, j) = ch(sel(j)).y(1:n); end
        tg = ch(sel(1)).t(1:n); fsn = 1/median(diff(tg));
        if strcmp(ch(sel(1)).sensor, 'ACCEL'), Y = Y - movmean(Y, max(3, round(fsn*detrendSec)), 1); end
        e2 = sum(Y.^2, 2);                                   % squared norm
        F(:, end+1) = sqrt(bin_mean(tg, e2, t0, dt, nT)); names{end+1} = ['ENERGY_' keys{q}]; %#ok<AGROW>
    end
end
function m = bin_mean(t, v, t0, dt, nT)
    idx = floor((t(:) - t0)/dt) + 1; ok = idx >= 1 & idx <= nT & isfinite(v(:));
    s = accumarray(idx(ok), v(ok), [nT 1]); c = accumarray(idx(ok), 1, [nT 1]);
    m = s ./ c; m(c == 0) = NaN; m = fillmissing(m, 'linear', 'EndValues', 'nearest');
end

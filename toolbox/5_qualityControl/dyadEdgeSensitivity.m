% R = dyadEdgeSensitivity(X1, X2, win1, win2, fs, bands, opts)
%
% Edge-handling protocol (docs/METHOD_NOTES.md) for partner-to-partner coupling in dyads: homologous-channel Pearson correlation, Fisher-z averaged over channels and dyads,
% tested against re-paired dyads (partner 1 of dyad i with partner 2 of dyad j; random derangements), at the primary trim and the sensitivity trims, for all dyads and
% excluding dyads in which EITHER partner's window starts within P.isc.nearStartExcludeSec of the start of their recording. Each recording is bandpass-filtered whole, then cut.
%
% INPUT  X1, X2 : cell arrays (one T x C matrix per partner, FULL recordings, wide-band HbO, bad channels all-NaN); win1, win2 : nD x 2 window sample indices
%        fs, bands (B x 2 Hz), opts: .ids  .params  .trimsSec  .primaryTrimSec  .nNull (default P.isc.nPerm)
% OUTPUT R.table: variant, trim_sec, is_primary, band_lo, band_hi, n_dyads, n_excluded, window_sec, r_real, r_pseudo_mean, r_pseudo_95th, z_vs_pseudo, p;  R.excluded: id, start_sec;  R.protocol
function R = dyadEdgeSensitivity(X1, X2, win1, win2, fs, bands, opts)
    if nargin < 7, opts = struct(); end
    if isfield(opts, 'params'), P = opts.params; else, P = pipelineParams(); end
    nD = numel(X1); ids = gdef(opts, 'ids', arrayfun(@(i) sprintf('D%d', i), 1:nD, 'UniformOutput', false)); nNull = gdef(opts, 'nNull', P.isc.nPerm);
    [trims, primary] = edgeProtocolTrims(P, opts);
    startSec = min((win1(:,1) - 1) / fs, (win2(:,1) - 1) / fs); near = startSec < P.isc.nearStartExcludeSec;
    R.excluded = table(string(ids(near))', startSec(near), 'VariableNames', {'id', 'start_sec'});
    R.protocol = struct('primaryTrimSec', primary, 'trimsSec', trims, 'capSec', P.isc.edgeSec, 'nearStartExcludeSec', P.isc.nearStartExcludeSec, 'filter', 'whole recording, then cut');
    variants = {'all windows', true(nD, 1); 'excluding near-start', ~near}; rows = table();
    for b = 1:size(bands, 1)
        F1 = cellfun(@(x) bandWhole(x, fs, bands(b,:), P), X1, 'UniformOutput', false); F2 = cellfun(@(x) bandWhole(x, fs, bands(b,:), P), X2, 'UniformOutput', false);
        for t = trims
            a = round(t * fs); c1 = cell(nD, 1); c2 = cell(nD, 1);
            for i = 1:nD
                i1 = win1(i,1) + a : win1(i,2) - a; i2 = win2(i,1) + a : win2(i,2) - a;
                if numel(i1) < 10*fs || numel(i2) < 10*fs, error('dyadEdgeSensitivity:shortWindow', 'dyad %s: window shorter than 10 s after trimming %g s', ids{i}, t); end
                if i1(1) < 1 || i2(1) < 1 || i1(end) > size(F1{i}, 1) || i2(end) > size(F2{i}, 1), error('dyadEdgeSensitivity:outOfRange', 'dyad %s: window outside the recording', ids{i}); end
                c1{i} = F1{i}(i1, :); c2{i} = F2{i}(i2, :);
            end
            Z = nan(nD, nD);
            for i = 1:nD, for j = 1:nD
                L = min(size(c1{i}, 1), size(c2{j}, 1)); r = pairCorr(c1{i}(1:L,:), c2{j}(1:L,:)); r(r > 0.999999) = 0.999999; r(r < -0.999999) = -0.999999; Z(i,j) = mean(atanh(r), 'omitnan');   % clip without touching NaN (min/max would turn NaN into the clip value)
            end, end
            for v = 1:size(variants, 1)
                keep = find(variants{v, 2}); k = numel(keep); L = (min(cellfun(@(x) size(x,1), c1(keep))) ) / fs;
                if k < 5, rows = [rows; mkrow(variants{v,1}, t, t == primary, bands(b,:), k, nD - k, L, NaN, NaN, NaN, NaN, NaN)]; continue, end %#ok<AGROW>
                Zk = Z(keep, keep); real_ = mean(diag(Zk), 'omitnan'); rng(P.isc.seed); nul = zeros(nNull, 1);
                for q = 1:nNull, p = derange(k); nul(q) = mean(Zk(sub2ind([k k], 1:k, p)), 'omitnan'); end
                rows = [rows; mkrow(variants{v,1}, t, t == primary, bands(b,:), k, nD - k, L, tanh(real_), tanh(mean(nul)), tanh(prctile(nul, 95)), (real_ - mean(nul)) / std(nul), (1 + sum(nul >= real_)) / (1 + nNull))]; %#ok<AGROW>
            end
        end
    end
    R.table = rows;
end
function r = mkrow(variant, t, isPrimary, band, n, nEx, L, rr, rp, r95, z, p)
    r = table(string(variant), t, isPrimary, band(1), band(2), n, nEx, L, rr, rp, r95, z, p, 'VariableNames', {'variant','trim_sec','is_primary','band_lo','band_hi','n_dyads','n_excluded','window_sec','r_real','r_pseudo_mean','r_pseudo_95th','z_vs_pseudo','p'});
end
function Y = bandWhole(X, fs, band, P)
    X = double(X); nanc = all(isnan(X), 1); X(isnan(X)) = 0; hi = min(band(2), P.nyquistFraction * fs / 2); [z, p, k] = butter(P.isc.filterOrder, [band(1) hi] / (fs/2), 'bandpass');
    Y = filtfilt(zp2sos(z, p, k), 1, X); Y(:, nanc) = NaN;
end
function r = pairCorr(Y, M)
    V = isfinite(Y) & isfinite(M); enough = mean(V, 1) >= 0.5; Y(~V) = 0; M(~V) = 0; w = double(V); sw = sum(w, 1);
    Yc = (Y - sum(w .* Y, 1) ./ sw) .* w; Mc = (M - sum(w .* M, 1) ./ sw) .* w; r = sum(Yc .* Mc, 1) ./ sqrt(sum(Yc.^2, 1) .* sum(Mc.^2, 1)); r(~enough) = NaN;
end
function p = derange(n), p = randperm(n); while any(p == 1:n), p = randperm(n); end, end
function v = gdef(s, f, d), if isfield(s, f) && ~isempty(s.(f)), v = s.(f); else, v = d; end, end

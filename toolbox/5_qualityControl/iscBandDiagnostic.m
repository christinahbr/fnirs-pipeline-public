% T = iscBandDiagnostic(data, isShort, fs, bands, opts)
%
% Data-driven check of which frequency bands carry neural (shared) signal in an ISC analysis, after the idea of
% comparing regular channels with short-separation channels across frequency (Zhou, Ng & Wong 2026, Sci Rep 16:19400,
% doi:10.1038/s41598-026-50540-z). Short channels (~8 mm) sample mostly scalp, so synchrony there that is as large as in
% long channels points to systemic/physiological (or motion) sources, not cortex.
%
% INPUT
%   data    : cell array, one cell per subject; each is T_s x C (time x channels), a FULL scan (not a cut segment). Preprocess
%             with a WIDE band so the bands of interest survive, e.g. fNIRSFilterPipeline with opts.bandpassHz = [0.002 1.2].
%             Use HbO (or OD). Channels that should not count (bad channels) must be all-NaN columns.
%   isShort : 1 x C logical, true for short channels
%   fs      : sampling rate (Hz)
%   bands   : B x 2 [lo hi] in Hz
%   opts    : .segments  S x 2 [first last] sample index of the stimulus segment in each subject's scan. The band-pass is
%                        applied to the WHOLE scan first and the segment is cut afterwards, so filter edge transients are not
%                        inside the segment (docs/METHOD_NOTES.md). Segments are truncated to the shortest.
%             .exclude   cell(S,1) of T_s x C logical (true = leave this sample out, e.g. flagMotionWindows .chan)
%             .edgeSec   (default P.isc.edgeSec) only used when no .segments are given: seconds trimmed at both ends after filtering
%             .minValid  (default 0.5) minimum fraction of a segment that must be valid for a subject/channel to count
%             .nPerm   .order   .seed   .minValid   .params   (all default to P.isc.*, datasets/defaults.json)
% OUTPUT  table, one row per band: band_lo, band_hi, isc_long, isc_short, diff_long_minus_short, null95_long, null95_short,
%         p_long, p_short, n_long, n_short, n_subjects.
%         isc_* = leave-one-out ISC (correlation of each subject with the mean of the others over the samples valid in
%         both; Fisher-z averaged over subjects and channels, back-transformed; Nastase et al. 2019). Null: each subject's
%         series circularly shifted by an independent random offset (Nastase 2019; Somech 2022), which keeps the
%         autocorrelation. p = (1 + #null >= observed) / (1 + nPerm), one-sided.
%
% CAVEAT: choosing a band and testing it on the same data is circular ("double-dipping", Zhou et al.). Select on one
% dataset (e.g. T1) and confirm on held-out data (T2).
function T = iscBandDiagnostic(data, isShort, fs, bands, opts)
    if nargin < 5 || isempty(opts), opts = struct(); end
    if isfield(opts, 'params'), P = opts.params; else, P = pipelineParams(); end     % defaults come from the parameter set (isc.*), not from this file
    nPerm = gf(opts,'nPerm',P.isc.nPerm); ord = gf(opts,'order',P.isc.filterOrder); rng(gf(opts,'seed',P.isc.seed)); edgeSec = gf(opts,'edgeSec',P.isc.edgeSec);
    minValid = gf(opts,'minValid',P.isc.minValid); seg = gf(opts,'segments',[]); excl = gf(opts,'exclude',[]); robust = logical(gf(opts,'robust',P.isc.robust));
    S = numel(data); C = size(data{1},2); isShort = logical(isShort(:))';
    if S < 3, error('iscBandDiagnostic needs at least 3 subjects'); end
    if isempty(seg), seg = zeros(S,2); for s = 1:S, e = round(edgeSec*fs); seg(s,:) = [e+1, size(data{s},1)-e]; end, end
    L = min(seg(:,2) - seg(:,1) + 1); nb = size(bands,1); rows = nan(nb,12);
    for b = 1:nb
        lo = bands(b,1); hi = min(bands(b,2), P.nyquistFraction*fs/2);
        [z,p,k] = butter(ord, [lo hi]/(fs/2), 'bandpass'); sos = zp2sos(z,p,k);
        X = nan(L, C, S);
        for s = 1:S
            x = data{s}; ok = ~any(isnan(x), 1);
            y = nan(size(x)); y(:,ok) = filtfilt(sos, 1, x(:,ok));                    % filter the WHOLE scan first
            y = y(seg(s,1):seg(s,1)+L-1, :);                                            % then cut the segment
            if ~isempty(excl) && ~isempty(excl{s}), m = excl{s}(seg(s,1):seg(s,1)+L-1, :); y(m) = NaN; end
            bad = mean(isnan(y),1) > (1 - minValid); y(:,bad) = NaN;
            X(:,:,s) = y;
        end
        obs = groupISC(X, isShort, robust);
        nullL = zeros(nPerm,1); nullS = zeros(nPerm,1);
        for q = 1:nPerm
            Xp = X; for s = 1:S, Xp(:,:,s) = circshift(X(:,:,s), randi(L), 1); end
            r = groupISC(Xp, isShort, robust); nullL(q) = r(1); nullS(q) = r(2);
        end
        pL = (1 + sum(nullL >= obs(1))) / (1 + nPerm); pS = (1 + sum(nullS >= obs(2))) / (1 + nPerm);
        nvL = sum(any(~isnan(X(:, ~isShort, :)),1), 'all'); %#ok<NASGU>
        rows(b,:) = [lo hi obs(1) obs(2) obs(1)-obs(2) prctile(nullL,95) prctile(nullS,95) pL pS sum(~isShort) sum(isShort) S];
    end
    T = array2table(rows, 'VariableNames', {'band_lo','band_hi','isc_long','isc_short','diff_long_minus_short', ...
                    'null95_long','null95_short','p_long','p_short','n_long','n_short','n_subjects'});
end

function r = groupISC(X, isShort, robust)
% NaN-aware leave-one-out ISC. X: L x C x S. Returns [long short] in correlation units. robust = AnalyzIR's robust correlation
% (robustCorr) of each subject with the mean of the others, in place of Pearson.
    [L, C, S] = size(X); V = ~isnan(X); X0 = X; X0(~V) = 0; tot = sum(X0, 3); cnt = sum(V, 3); z = nan(S, C);
    if nargin > 2 && robust
        for s = 1:S
            co = cnt - V(:,:,s); m = (tot - X0(:,:,s)) ./ co;
            for c = 1:C
                w = V(:,c,s) & co(:,c) > 0; if sum(w) < 10, continue, end
                Rr = robustCorr([X(w,c,s) m(w,c)]); rr = max(min(Rr(1,2), 0.999999), -0.999999); z(s,c) = atanh(rr);
            end
        end
        r = nan(1,2);
        if any(~isShort), r(1) = tanh(mean(z(:, ~isShort), 'all', 'omitnan')); end
        if any(isShort),  r(2) = tanh(mean(z(:, isShort), 'all', 'omitnan')); end
        return
    end
    for s = 1:S
        vs = V(:,:,s); xs = X0(:,:,s);
        co = cnt - vs; m = (tot - xs) ./ co; mv = co > 0; m(~mv) = 0;
        w = vs & mv; n = sum(w, 1);
        mx = sum(xs .* w, 1) ./ n; mm = sum(m .* w, 1) ./ n;
        a = (xs - mx) .* w; bm = (m - mm) .* w;
        rr = sum(a .* bm, 1) ./ sqrt(sum(a.^2, 1) .* sum(bm.^2, 1));
        rr(n < 10) = NaN;
        rr(rr > 0.999999) = 0.999999; rr(rr < -0.999999) = -0.999999;      % clip without touching NaN (min/max would turn NaN into the clip value)
        z(s,:) = atanh(rr);
    end
    r = nan(1,2);
    if any(~isShort), r(1) = tanh(mean(z(:, ~isShort), 'all', 'omitnan')); end
    if any(isShort),  r(2) = tanh(mean(z(:, isShort), 'all', 'omitnan')); end
end

function v = gf(s, f, d), if isfield(s,f) && ~isempty(s.(f)), v = s.(f); else, v = d; end, end

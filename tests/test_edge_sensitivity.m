% Edge-handling protocol code: trims from parameters (cap enforced), whole-recording filtering, near-start exclusion with a list, group ISC and dyad coupling.
function test_edge_sensitivity()
    root = fileparts(fileparts(mfilename('fullpath'))); addpath(genpath(fullfile(root, 'toolbox'))); fail = 0; rng(3);
    P = pipelineParams(); fs = 5; T = 420*fs; t = (0:T-1)'/fs; C = 6; isShort = false(1, C);
    [tr, pr] = edgeProtocolTrims(P); fail = fail + check(isequal(tr, [0 5 10]) && pr == 10, 'trims [0 5 10] with primary 10 s come from the parameters');
    ok = false; try, edgeProtocolTrims(P, struct('trimsSec', [0 15])); catch e, ok = strcmp(e.identifier, 'edgeProtocol:trimAboveCap'); end, fail = fail + check(ok, 'a trim above the 10 s cap is an error');
    ok = false; try, edgeProtocolTrims(P, struct('primaryTrimSec', 12)); catch e, ok = strcmp(e.identifier, 'edgeProtocol:trimAboveCap'); end, fail = fail + check(ok, 'a primary trim above the cap is an error');
    [~, p5] = edgeProtocolTrims(P, struct('primaryTrimSec', 5)); fail = fail + check(p5 == 5, 'the primary trim may be lowered');
    % group: S subjects, shared slow signal + independent noise; windows of 200 s; subjects 1-2 start 4 s into the recording (near-start), others 30-60 s
    S = 8; starts = [4 4 30 35 40 45 50 60]; data = cell(S, 1); seg = zeros(S, 2);   % the shared signal is locked to WINDOW time (stimulus time), so it sits at a different recording time in each subject
    for s = 1:S, st = round(fs * starts(s)); tw = t - starts(s); shared = 0.02 * (sin(2*pi*0.03*tw) + sin(2*pi*0.06*tw + 1) + sin(2*pi*0.1*tw + 2)); data{s} = repmat(shared, 1, C) .* (0.8 + 0.4*rand(1, C)) + 0.02 * cumsum(randn(T, C)) / sqrt(50) + 0.01 * randn(T, C); seg(s, :) = [st + 1, st + 200*fs]; end
    ids = arrayfun(@(i) sprintf('sub%d', i), 1:S, 'UniformOutput', false);
    R = iscEdgeSensitivity(data, isShort, fs, [0.01 0.15; 0.005 0.15], struct('segments', seg, 'ids', {ids}, 'nPerm', 50));
    fail = fail + check(isequal(R.excluded.id', ["sub1" "sub2"]) && all(R.excluded.start_sec < 10), 'near-start subjects (window starts < 10 s into the recording) are listed');
    ne = R.table(R.table.variant == "excluding near-start", :); na = R.table(R.table.variant == "all windows", :);
    fail = fail + check(all(ne.n_subjects == S - 2) && all(ne.n_excluded == 2) && all(na.n_subjects == S), 'near-start variant drops exactly those subjects');
    fail = fail + check(isequal(unique(R.table.trim_sec)', [0 5 10]) && all(R.table.is_primary == (R.table.trim_sec == 10)), 'every trim is run and the primary is marked');
    w = unique(na(na.band_lo == 0.01, :).window_sec); fail = fail + check(abs(w(end) - 200) < 0.5 && abs(w(1) - 180) < 0.5, sprintf('windows shrink by the trim at each end (%.0f s -> %.0f s with a 10 s trim)', w(end), w(1)));
    fail = fail + check(all(na.isc_long > 0.1) && all(na.p_long < 0.05), sprintf('shared signal is detected at every trim (ISC %.2f-%.2f)', min(na.isc_long), max(na.isc_long)));
    % dyads: partners share a signal; re-paired dyads do not
    nD = 12; X1 = cell(nD, 1); X2 = cell(nD, 1); w1 = zeros(nD, 2); w2 = zeros(nD, 2);
    for d = 1:nD
        sh = 0.03 * (sin(2*pi*0.04*t + 6*rand) + sin(2*pi*0.08*t + 6*rand)); X1{d} = repmat(sh, 1, C) + 0.02*randn(T, C); X2{d} = repmat(sh, 1, C) + 0.02*randn(T, C);
        st = round(fs * (5 + 40*rand)); if d <= 3, st = round(fs * 3); end, w1(d, :) = [st + 1, st + 180*fs]; w2(d, :) = w1(d, :);
    end
    X1{2}(:, 3) = NaN; X2{5}(:, 1) = NaN;      % bad channels (all-NaN columns) must not distort the coupling
    D = dyadEdgeSensitivity(X1, X2, w1, w2, fs, [0.01 0.15], struct('nNull', 200));
    fail = fail + check(height(D.excluded) >= 3 && all(D.excluded.start_sec < 10), 'dyads with a near-start window are listed');
    da = D.table(D.table.variant == "all windows" & D.table.is_primary, :); fail = fail + check(da.r_real > 0.3 && da.p < 0.05 && da.r_pseudo_mean < 0.05, sprintf('real dyads exceed re-paired dyads (r %.2f vs %.2f)', da.r_real, da.r_pseudo_mean));
    dn = D.table(D.table.variant == "excluding near-start", :); fail = fail + check(all(dn.n_excluded == height(D.excluded)), 'near-start dyads are excluded in the sensitivity variant');
    ok = false; try, dyadEdgeSensitivity(X1, X2, w1, w2, fs, [0.01 0.15], struct('trimsSec', [20])); catch e, ok = strcmp(e.identifier, 'edgeProtocol:trimAboveCap'); end, fail = fail + check(ok, 'dyad function also enforces the cap');
    if fail == 0, fprintf('ALL EDGE SENSITIVITY TESTS PASSED\n'); else, error('%d test(s) failed', fail); end
end
function f = check(ok, msg), if ok, fprintf('  [PASS] %s\n', msg); f = 0; else, fprintf('  [FAIL] %s\n', msg); f = 1; end, end

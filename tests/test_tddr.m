% TDDR (Fishburn et al., 2019): the wrapper passes the channels in use to the authors' reference code unchanged and leaves the others alone.
%   cd fnirs-pipeline/tests; matlab -batch "test_tddr"
function test_tddr()
    root = fileparts(fileparts(mfilename('fullpath'))); addpath(genpath(fullfile(root, 'toolbox'))); fail = 0;
    rng(3); fs = 5.0863; T = 3000; M = 6; t = (0:T-1)' / fs;
    dod = 0.02 * sin(2*pi*0.05*t) + 0.005 * randn(T, M);
    dod(1200:end, 2) = dod(1200:end, 2) + 0.3;                 % a baseline shift in column 2
    dod(1800:1805, 4) = dod(1800:1805, 4) + 0.5;               % a spike in column 4
    dod(:, 5) = NaN;                                           % a channel without data
    SD = struct('MeasListAct', [1 1 1 1 1 0]');                % column 6 inactive
    [out, info] = motionCorrectTDDR(dod, SD, fs);
    use = [1 2 3 4];
    fail = fail + check(max(abs(out(:, use) - TDDR(dod(:, use), fs)), [], 'all') == 0, 'corrected columns equal the reference TDDR.m exactly');
    fail = fail + check(all(isnan(out(:, 5))) && isequal(out(:, 6), dod(:, 6)) && info.nCorrected == 4 && isequal(info.skipped, [5 6]), ...
        'a channel without data and an inactive channel are returned unchanged');
    step = @(x) abs(mean(x(1250:1400)) - mean(x(1000:1150)));
    fail = fail + check(step(out(:, 2)) < 0.1 * step(dod(:, 2)), 'the baseline shift is removed (less than 10% left)');
    fail = fail + check(max(abs(out(1795:1810, 4))) < 0.5 * max(abs(dod(1795:1810, 4))), 'the spike is reduced by more than half');
    fail = fail + check(max(abs(out(:, 1) - dod(:, 1))) < 0.05, 'a clean channel changes little');
    [c, n] = motionCorrMethod('tddr'); fail = fail + check(c == 9 && strcmp(n, 'tddr'), 'the method name ''tddr'' is recognized');
    if fail == 0, fprintf('ALL TDDR TESTS PASSED\n'); else, error('%d test(s) failed', fail); end
end
function f = check(ok, msg), if ok, fprintf('  [PASS] %s\n', msg); f = 0; else, fprintf('  [FAIL] %s\n', msg); f = 1; end, end

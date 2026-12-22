% Spline motion correction (Scholkmann et al., 2010; Homer2's hmrMotionCorrectSpline) and spline followed by wavelet
% (Di Lorenzo et al., 2019). Needs csaps (Curve Fitting Toolbox); without it, checks only that the method stops with a clear message.
%   cd fnirs-pipeline/tests; matlab -batch "test_spline"
function test_spline()
    root = fileparts(fileparts(mfilename('fullpath'))); addpath(genpath(fullfile(root, 'toolbox'))); fail = 0;
    [c, n] = motionCorrMethod('Spline'); [c2, n2] = motionCorrMethod('splinewavelet');
    fail = fail + check(c == 10 && strcmp(n, 'spline') && c2 == 11 && strcmp(n2, 'splineWavelet'), 'the names ''spline'' and ''splineWavelet'' are recognized');
    P = pipelineParams(); fail = fail + check(P.motionCorrection.splineP == 0.99, 'the default spline parameter p is 0.99');
    rng(4); fs = 5.0863; T = 3000; M = 6; t = (0:T-1)' / fs;
    dod = 0.02 * sin(2*pi*0.05*t) + 0.005 * randn(T, M);
    dod(1200:end, 2) = dod(1200:end, 2) + 0.3;                 % a baseline shift in column 2, inside a flagged segment
    tInc = ones(T, M); tInc(1195:1210, 2) = 0;                 % the motion segment around the shift
    SD = struct('MeasListAct', [1 1 1 1 1 0]');                % column 6 inactive
    tInc(1195:1210, 6) = 0;                                    % flagged, but inactive
    if isempty(which('csaps'))
        try, hmrMotionCorrectSpline(dod, t, SD, tInc, 0.99); ok = false; catch ME, ok = strcmp(ME.identifier, 'hmrMotionCorrectSpline:csaps'); end
        fail = fail + check(ok, 'without the Curve Fitting Toolbox, spline stops with a clear message');
    else
        out = hmrMotionCorrectSpline(dod, t, SD, tInc, 0.99);
        step = @(x) abs(mean(x(1250:1400)) - mean(x(1000:1150)));
        fail = fail + check(step(out(:, 2)) < 0.1 * step(dod(:, 2)), 'the baseline shift is removed (less than 10% left)');
        fail = fail + check(isequal(out(:, [1 3 4 5]), dod(:, [1 3 4 5])), 'channels without flagged motion are returned unchanged');
        fail = fail + check(isequal(out(:, 6), dod(:, 6)), 'an inactive channel is returned unchanged');
        fail = fail + check(isequal(out(1:1193, 2), dod(1:1193, 2)), 'data before the first motion segment are unchanged (Homer starts the segment at the last clean sample, 1194)');
        fail = fail + check(isequal(hmrMotionCorrectSpline(dod, t, SD, tInc, 1.5), dod), 'p outside [0, 1] returns the data unchanged (as in Homer)');
    end
    if fail == 0, fprintf('ALL SPLINE TESTS PASSED\n'); else, error('%d test(s) failed', fail); end
end
function f = check(ok, msg), if ok, fprintf('  [PASS] %s\n', msg); f = 0; else, fprintf('  [FAIL] %s\n', msg); f = 1; end, end

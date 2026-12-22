% Targeted PCA (published settings), spline + Savitzky-Golay and temporally embedded CCA: basic behaviour on simulated data.
% spline + Savitzky-Golay needs the Curve Fitting and Signal Processing Toolboxes; tCCA needs the Statistics Toolbox (zscore).
function test_tpca_splinesg_tcca()
    root = fileparts(fileparts(mfilename('fullpath'))); addpath(genpath(fullfile(root, 'toolbox'))); fail = 0; rng(3);
    fs = 10; T = 3000; n = 8;
    SD.Lambda = [760 850]; SD.MeasListAct = ones(2*n,1);
    SD.MeasList = [repmat((1:n)',2,1) repmat((1:n)',2,1) ones(2*n,1) [ones(n,1); 2*ones(n,1)]];
    d = 0.01*cumsum(randn(T, 2*n))/30; d(1500:end,:) = d(1500:end,:) + 0.2;
    P = pipelineParams();

    % targeted PCA
    [dN, ~, svs, ~, tInc0] = hmrMotionCorrectTPCA(d, fs, SD, ones(T,1), P.motionDetection, 0.97, 3);
    fail = fail + check(any(tInc0 == 0), 'tPCA: the simulated shift is detected');
    fail = fail + check(abs(mean(dN(1501,:) - dN(1499,:))) < 0.02, 'tPCA: the baseline shift is removed');
    fail = fail + check(size(svs,2) <= 3, 'tPCA: at most three passes');
    dc = 0.001*randn(T, 2*n); [dc2, ~, ~, nS] = hmrMotionCorrectTPCA(dc, fs, SD, ones(T,1), struct('tMotion_s',1,'tMask_s',1,'stdThresh',1e6,'ampThresh',1e6), 0.97, 3);
    fail = fail + check(isequal(dc2, dc) && nS == 0, 'tPCA: data without detected motion are unchanged');

    % spline + Savitzky-Golay
    if exist('csaps', 'file') && exist('sgolayfilt', 'file')
        [dS, tIncSG] = hmrMotionCorrectSplineSG(d + 0.5, fs, SD, 0.99, 10);
        fail = fail + check(isequal(size(dS), size(d)) && all(isfinite(dS(:))), 'splineSG: output has the input size and is finite');
        fail = fail + check(any(tIncSG(:) == 0), 'splineSG: the detector flags the shift');
        [dS2] = hmrMotionCorrectSplineSG(d, 3.90625, SD, 0.99, 10);
        fail = fail + check(all(isfinite(dS2(:))), 'splineSG: runs below 4 Hz (2-Hz low-pass skipped)');
    else
        fprintf('  [SKIP] splineSG needs the Curve Fitting and Signal Processing Toolboxes\n');
    end

    % tCCA: a nuisance signal seen (delayed) in the short channels is removed from the long channels
    if exist('zscore', 'file')
        z = filter(ones(1,20)/20, 1, randn(T,1)); nL = 10; nS = 4;
        short = z + 0.3*randn(T,nS);
        long = 0.8*circshift(z, 5) + 0.5*randn(T,nL);
        F = tccaTrain(long(1:1500,:), short(1:1500,:), fs, P.tcca);
        A = tccaRegressors(short, F);
        [dl, info] = tccaRegress(long, 1:nL, A);
        r0 = mean(arrayfun(@(k) corr(long(1501:end,k), z(1501:end)), 1:nL));
        r1 = mean(arrayfun(@(k) corr(dl(1501:end,k), z(1501:end)), 1:nL));
        fail = fail + check(~isempty(F.filter) && r1 < r0/3, sprintf('tCCA: nuisance correlation in held-out data drops (%.2f -> %.2f)', r0, r1));
        fail = fail + check(all(info.r2 > 0), 'tCCA: R2 reported for every long channel');
    else
        fprintf('  [SKIP] tCCA needs the Statistics and Machine Learning Toolbox\n');
    end
    if fail == 0, fprintf('ALL tPCA / splineSG / tCCA TESTS PASSED\n'); else, error('%d test(s) failed', fail); end
end
function f = check(ok, msg), if ok, fprintf('  [PASS] %s\n', msg); f = 0; else, fprintf('  [FAIL] %s\n', msg); f = 1; end, end

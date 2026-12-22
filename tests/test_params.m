% Parameter set: loader, validation, dataset overrides, and a guard against thresholds creeping back into toolbox code.
function test_params()
    root = fileparts(fileparts(mfilename('fullpath'))); addpath(genpath(fullfile(root, 'toolbox'))); fail = 0;
    P = pipelineParams(); fail = fail + check(isequal(P.bandpass.hz, [0.008 0.2]) && P.motionDetection.stdThresh == 5 && P.motionDetection.ampThresh == 2, 'defaults load (default band 0.008-0.2 Hz = fNIRSpreProcessing, flags 5/2, the lab''s prior values)');
    tmp = [tempname '.json']; fid = fopen(tmp, 'w'); fwrite(fid, '{ "note": "test study", "ssr": { "doSSR": false } }'); fclose(fid); delTmp = onCleanup(@() delete(tmp));
    X = pipelineParams('example_study'); S = pipelineParams(tmp);
    fail = fail + check(strcmp(X.ssr.doSSR, 'auto') && isequal(X.bandpass.hz, P.bandpass.hz) && ~S.ssr.doSSR && isequal(S.bandpass.hz, P.bandpass.hz) && any(strcmp(S.provenance.files, tmp)), ...
        'study overrides: by name (settings/example_study) or by the path of a study''s own .json file; recorded in provenance');
    ok = false; try, pipelineParams(fullfile(tempdir, 'no_such_file.json')); catch e, ok = strcmp(e.identifier, 'pipelineParams:noDataset'); end, fail = fail + check(ok, 'missing overrides file is an error');
    Q = pipelineParams('', struct('bandpass', struct('hz', [0.01 0.5]))); fail = fail + check(isequal(Q.bandpass.hz, [0.01 0.5]) && Q.bandpass.highpassOrder == 5, 'struct override replaces only the given field');
    ok = false; try, pipelineParams('', struct('nope', 1)); catch e, ok = strcmp(e.identifier, 'pipelineParams:unknownField'); end, fail = fail + check(ok, 'unknown override field is an error');
    ok = false; try, pipelineParams('', struct('bandpass', struct('hz', [0.2 0.1]))); catch e, ok = strcmp(e.identifier, 'pipelineParams:badBand'); end, fail = fail + check(ok, 'invalid band is an error');
    lastwarn(''); Qa = pipelineParams('', struct('qa', struct('method', 'corr', 'corrThresh', 0.1))); [~, wid] = lastwarn;
    fail = fail + check(strcmp(wid, 'pipelineParams:retired') && ~isfield(Qa, 'qa'), 'old overrides with the removed qa settings: a warning, not an error, and the settings are dropped');
    fail = fail + check(islogical(P.isc.motionCensor.enabled) && ~P.isc.motionCensor.enabled && strcmp(P.isc.motionCensor.union, 'partners'), 'motion censoring is defined and off by default');
    fail = fail + check(isfield(P.provenance, 'gitCommit') && isfield(P.provenance, 'gitDirty') && ~isempty(P.provenance.files), 'provenance recorded (files, git commit, uncommitted-changes flag)');
    if isfolder(fullfile(root, '.git'))   % older git versions have no "git -C": a silently empty commit hash must fail here
        fail = fail + check(~isempty(regexp(P.provenance.gitCommit, '^[0-9a-f]{40}$', 'once')) && ~isnan(P.provenance.gitDirty), 'provenance has a real 40-character git commit and a known clean/dirty flag');
    end
    fail = fail + check(abs(qcodThreshold(P, 5) - (0.6 - 0.03*5)) < 1e-12, 'QCoD threshold from parameters');
    % the FNIRS_PARAM_OVERRIDES environment variable, applied on top of a study file (restored afterwards)
    old = getenv('FNIRS_PARAM_OVERRIDES'); restore = onCleanup(@() setenv('FNIRS_PARAM_OVERRIDES', old));
    setenv('FNIRS_PARAM_OVERRIDES', '{"bandpass":{"hz":[0.008,0.2]}}'); E = pipelineParams(tmp);
    fail = fail + check(isequal(E.bandpass.hz, [0.008 0.2]) && E.bandpass.highpassOrder == 5 && E.provenance.overridesApplied && contains(E.provenance.envOverrides, '0.008') && ~E.ssr.doSSR, 'env override selects the band, keeps other parameters, is recorded in provenance');
    setenv('FNIRS_PARAM_OVERRIDES', '{"bandpass":{"hz":[0.2,0.1]}}'); ok = false; try, pipelineParams(tmp); catch e, ok = strcmp(e.identifier, 'pipelineParams:badBand'); end, fail = fail + check(ok, 'env override is validated (invalid band is an error)');
    setenv('FNIRS_PARAM_OVERRIDES', '{"nope":1}'); ok = false; try, pipelineParams(tmp); catch e, ok = strcmp(e.identifier, 'pipelineParams:unknownField'); end, fail = fail + check(ok, 'env override: unknown field is an error');
    setenv('FNIRS_PARAM_OVERRIDES', '{not json'); ok = false; try, pipelineParams(tmp); catch e, ok = strcmp(e.identifier, 'pipelineParams:badEnvOverrides'); end, fail = fail + check(ok, 'env override: malformed JSON is an error');
    setenv('FNIRS_PARAM_OVERRIDES', ''); R = pipelineParams(tmp); fail = fail + check(isequal(R.bandpass.hz, P.bandpass.hz) && isempty(R.provenance.envOverrides), 'empty env variable changes nothing');
    % lint: no numeric thresholds in the core functions (they must come from pipelineParams)
    files = {'toolbox/4_filtering/fNIRSFilterPipeline.m', 'toolbox/5_qualityControl/flagMotionWindows.m', 'toolbox/5_qualityControl/iscBandDiagnostic.m', ...
             'toolbox/5_qualityControl/fnirsQualityReport.m', 'toolbox/1_design_extract/preprocessScan.m', 'toolbox/1_design_extract/preprocessStudy.m', 'toolbox/4_filtering/motionCorrs/hmrBandpassFilt.m', 'toolbox/4_filtering/motionCorrs/auxMotionRegressors.m', ...
             'toolbox/5_qualityControl/motionCensorMask.m', 'toolbox/5_qualityControl/iscCensored.m'};
    pats = {'0\.6 *- *0\.03', '\[0\.008 *0\.2\]', '\[0\.005 *0\.15\]', '\[6, *6\]', '\[6 *6\]', ', 1\.5\)', ', 1, 1, 5, 2\)', "getopt\(opts, 'maxComponents', 8\)", 'FilterOrder *= *[35];', '5, 30,'};
    bad = {};
    for i = 1:numel(files)
        L = splitlines(fileread(fullfile(root, files{i})));
        for j = 1:numel(L), ln = strtrim(L{j}); if startsWith(ln, '%'), continue, end, ln = strtok(ln, '%');
            for k = 1:numel(pats), if ~isempty(regexp(ln, pats{k}, 'once')), bad{end+1} = sprintf('%s:%d (%s)', files{i}, j, pats{k}); end, end, end %#ok<AGROW>
    end
    fail = fail + check(isempty(bad), ['no hard-coded thresholds in core functions ' strjoin(bad, '; ')]);
    % motion-correction methods are chosen by name (2026-12-07); numbers are not accepted
    [c5, n5] = motionCorrMethod('Wavelet'); [c8, n8] = motionCorrMethod('tpca'); [c9, n9] = motionCorrMethod('TDDR');
    fail = fail + check(c5 == 5 && strcmp(n5, 'wavelet') && c8 == 8 && strcmp(n8, 'tpca') && c9 == 9 && strcmp(n9, 'tddr'), 'method names are recognized (case-insensitive)');
    [c10, n10] = motionCorrMethod('spline'); [c11, n11] = motionCorrMethod('splineWavelet');
    fail = fail + check(c10 == 10 && strcmp(n10, 'spline') && c11 == 11 && strcmp(n11, 'splineWavelet'), 'spline and splineWavelet are recognized');
    [c12, n12] = motionCorrMethod('splineSG'); fail = fail + check(c12 == 12 && strcmp(n12, 'splineSG'), 'splineSG is recognized');
    fail = fail + check(P0tp(), 'tpca defaults are the published settings (0.97, 3 passes)');
    P0 = pipelineParams(); fail = fail + check(strcmp(P0.motionCorrection.method, 'wavelet') && ~isfield(P0.motionCorrection, 'motionCorrCode'), 'default method is wavelet; no numeric setting');
    try, motionCorrMethod(5); ok = false; catch ME, ok = strcmp(ME.identifier, 'motionCorrMethod:number'); end
    fail = fail + check(ok, 'a method given as a number is an error');
    try, motionCorrMethod('legacyPCA'); ok = false; catch ME, ok = strcmp(ME.identifier, 'motionCorrMethod:removed'); end
    fail = fail + check(ok, 'legacyPCA is removed: a clear error');
    try, motionCorrMethod('baselineVolatility'); ok = false; catch ME, ok = strcmp(ME.identifier, 'motionCorrMethod:removed'); end
    fail = fail + check(ok, 'baselineVolatility is removed: a clear error');
    try, motionCorrMethod('wavlet'); ok = false; catch ME, ok = strcmp(ME.identifier, 'motionCorrMethod:unknown'); end
    fail = fail + check(ok, 'a misspelled method name is an error');
    try, pipelineParams('', struct('motionCorrection', struct('motionCorrCode', 8))); ok = false; catch, ok = true; end
    fail = fail + check(ok, 'an old overrides setting motionCorrCode is an error (unknown setting)');
    if fail == 0, fprintf('ALL PARAMETER TESTS PASSED\n'); else, error('%d test(s) failed', fail); end
end
function f = check(ok, msg), if ok, fprintf('  [PASS] %s\n', msg); f = 0; else, fprintf('  [FAIL] %s\n', msg); f = 1; end, end

function ok = P0tp()
    P = pipelineParams(); ok = P.motionCorrection.tpca.nSV == 0.97 && P.motionCorrection.tpca.maxIter == 3 && ~isfield(P.motionCorrection.tpca, 'mode');
end

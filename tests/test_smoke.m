function test_smoke()
% Smoke tests: every motion-correction code, every trim option, the pop-up / manual / function ways of starting a run, and the helper
% scripts, on synthetic data. "Smoke" = each runs without error and produces
% sensible output; the detailed checks of each step are in the other test files.
%   cd fnirs-pipeline/tests; matlab -batch "test_smoke"
% The pop-up scripts run with stand-in dialogs (tests/dialog_stubs) that return scripted answers.
here = fileparts(mfilename('fullpath')); root = fileparts(here);
addpath(genpath(fullfile(root, 'toolbox')));
tmp = tempname; mkdir(tmp); cleanup = onCleanup(@() cleanUp(tmp));
set(0, 'DefaultFigureVisible', 'off');
fail = 0; n = nSamples();

% ---- every motion-correction code on the same two scans (8 long + 2 short channels, one motion spike, two trigger codes) ----
expectSSR = {'ssr_skipped_method', 'ssr_on_OD', 'ssr_skipped_method', 'ssr_skipped_method', 'ssr_on_OD', 'ssr_on_OD', 'ssr_on_OD', 'ssr_on_OD', 'ssr_on_OD'};
names = {'baseline volatility (removed)', 'spatial PC filter', 'legacy PCA (removed)', 'CBSI', 'wavelet', 'short-channel only', 'none', 'targeted PCA', 'TDDR'};
mnames = {'baselineVolatility', 'spatialPC', 'legacyPCA', 'cbsi', 'wavelet', 'ssrOnly', 'none', 'tpca', 'tddr'};   % methods are chosen by name
spike = nan(1, 9);
for code = 1:9
    R = makeSolo(fullfile(tmp, sprintf('mc%d', code)), 2);
    o = preprocessStudy(struct('rawdir', R, 'dataprefix', 'SIM', 'subjectsPerGroup', 1, 'scansPerSubject', 1, 'motionCorr', mnames{code}, ...
        'shortChannels', 'auto', 'device', 2));
    st = string(o.scans.status);
    if code == 1   % baseline volatility, removed 2026-12-20
        fail = fail + check(all(contains(st, "removed")), 'baselineVolatility (removed): a clear error per scan pointing to wavelet, tpca or tddr');
        continue
    end
    if code == 3   % legacy PCA by channel, removed 2026-11-24
        fail = fail + check(all(contains(st, "removed")), 'legacyPCA (removed): a clear error per scan pointing to wavelet or tpca');
        continue
    end
    if code == 2   % these synthetic scans have no probeInfo coordinates (real NIRScout data with coordinates: below)
        fail = fail + check(all(contains(st, "probeInfo")), 'spatialPC (spatial PC filter) without channel coordinates: an error per scan, not a silent skip');
        continue
    end
    ok = all(st == "processed");
    if ok
        L = load(fullfile(R, 'PreProcessedFiles', 'SIM_01', 'SIM_01_preprocessed.mat'));
        long = L.qcReport.channels.type == "long";
        ok = isequal(size(L.oxy), [n 10]) && numel(L.t) == n && all(isfinite(L.oxy(:, long)), 'all') && ...
            all(abs(std(L.z_oxy(:, long)) - 1) < 1e-6) && strcmp(L.ssrInfo.method, expectSSR{code});
        spike(code) = max(abs(L.oxy(690:715, 3))) / std(L.oxy([1:600, 800:end], 3));
    end
    fail = fail + check(ok, sprintf('%s: runs; finite HbO in every long channel; z-scored; short-channel regression %s', ...
        names{code}, ifelse(contains(expectSSR{code}, 'skipped'), 'skipped (as documented)', 'applied')));
end
fprintf('  [INFO] spike height / signal SD, channel 3 (lower = spike removed): %s (methods in the order of mnames)\n', mat2str(round(spike, 1)));
R = makeSolo(fullfile(tmp, 'mcnum'), 1); o = preprocessStudy(struct('rawdir', R, 'dataprefix', 'SIM', 'subjectsPerGroup', 1, 'scansPerSubject', 1, 'motionCorr', 5, 'device', 2));
fail = fail + check(all(contains(string(o.scans.status), "by name")), 'a method given as a number is an error that lists the names');
fail = fail + check(spike(5) < spike(7) && spike(8) < spike(7), 'wavelet and targeted PCA shrink the motion spike compared with none');

% ---- trimming: from the first trigger (2), the last trigger (3), a .mat (4) and a spreadsheet (5) ----
R = makeSolo(fullfile(tmp, 'trim'), 2); base = struct('rawdir', R, 'dataprefix', 'SIM', 'subjectsPerGroup', 1, 'scansPerSubject', 1, 'motionCorr', 'none', 'overwrite', true);
lenAfter = @(c) numel(getfield(load(fullfile(R, 'PreProcessedFiles', 'SIM_02', 'SIM_02_preprocessed.mat'), 't'), 't')); %#ok<GFLD>
c = base; c.trim = 2; preprocessStudy(c); L = load(fullfile(R, 'PreProcessedFiles', 'SIM_02', 'SIM_02_preprocessed.mat'), 't', 'events');
fail = fail + check(numel(L.t) == n - 50 + 1 && L.t(1) == 0 && abs(L.events.onset(1)) < 1e-9, 'trim 2: starts at the first trigger; t and events start at 0');
c = base; c.trim = 3; preprocessStudy(c);
fail = fail + check(lenAfter(c) == n - 1500 + 1, 'trim 3: starts at the last trigger');
c = base; c.trim = 4; c.trimTimes = reshape([100; 200], 2, 1, 1); preprocessStudy(c);
fail = fail + check(lenAfter(c) == n - 200 + 1, 'trim 4: start frame per subject from trimTimes');
writeText(fullfile(tmp, 'trim.csv'), sprintf('scan1\n100\n0\n'));
c = base; c.trim = 5; c.trimTimes = trimConvert('trim.csv', [tmp filesep], 1); preprocessStudy(c);
fail = fail + check(lenAfter(c) == n, 'trim 5 (spreadsheet via trimConvert); a trim time of 0 means no trim');
c = base; c.trim = 4; c.trimTimes = reshape([100; NaN], 2, 1, 1); o = preprocessStudy(c);
fail = fail + check(startsWith(string(o.scans.status{2}), "error") && contains(o.scans.status{2}, 'trim'), 'a missing (NaN) trim time is an error for that scan, not a silent no-trim');

% ---- the three ways of starting a run ----
R = makeSolo(fullfile(tmp, 'popup'), 2);
writeText(fullfile(tmp, 'popup_trim.csv'), sprintf('scan1\n100\n200\n'));
runWithDialogs(fullfile(root, 'toolbox', 'runNIRSPreproc.m'), {}, ...
    {{'SIM'; '1'; '1'; ''}, 1, 1, 2, 1, 1, 1, {''; ''; ''; ''; ''; ''}, 5, R, {'popup_trim.csv', [tmp filesep]}}, here);   % every list at its Default except short channels (2 = automatic) and trimming (5)
L = load(fullfile(R, 'PreProcessedFiles', 'SIM_02', 'SIM_02_preprocessed.mat'), 't', 'ssrInfo', 'pipelineParamsUsed');
fail = fail + check(numel(L.t) == n - 200 + 1 && strcmp(L.ssrInfo.method, 'ssr_on_OD') && strcmp(L.pipelineParamsUsed.motionCorrection.method, 'wavelet'), ...
    'pop-up (runNIRSPreproc): every dialog answered in order (compile fields left blank); wavelet, short channels automatic, trim from a spreadsheet');
R = makeSolo(fullfile(tmp, 'popup2'), 1);   % the other new pop-up choices: a listed band, a typed band, short-channel versions side by side, no accelerometers
runWithDialogs(fullfile(root, 'toolbox', 'runNIRSPreproc.m'), {}, {{'SIM'; '1'; '1'; ''}, 2, 3, 2, 5, 2, 1, {''; ''; ''; ''; ''; ''}, 1, R}, here);
ok = true; for v = {'nearest', 'mean', 'pca'}
    f = fullfile(R, 'PreProcessedFiles', ['ssr-' v{1}], 'SIM_01', 'SIM_01_preprocessed.mat'); ok = ok && isfile(f);
    if ok, L = load(f, 'pipelineParamsUsed', 'ssrInfo'); ok = isequal(L.pipelineParamsUsed.bandpass.hz(:)', [0.01 0.5]) && strcmp(L.ssrInfo.regressor, v{1}) && strcmp(L.pipelineParamsUsed.motionCorrection.method, 'tpca'); end
end
fail = fail + check(ok, 'pop-up (runNIRSPreproc): targeted PCA, the 0.01-0.5 Hz band and three short-channel versions each in its own folder');
R = makeSolo(fullfile(tmp, 'popup3'), 1);
runWithDialogs(fullfile(root, 'toolbox', 'runNIRSPreproc.m'), {}, {{'SIM'; '1'; '1'; ''}, 1, 4, {'0.02'; '0.1'}, 4, 2, 1, {''; ''; ''; ''; ''; ''}, 1, R}, here);
L = load(fullfile(R, 'PreProcessedFiles', 'SIM_01', 'SIM_01_preprocessed.mat'), 'pipelineParamsUsed', 'ssrInfo');
fail = fail + check(isequal(L.pipelineParamsUsed.bandpass.hz(:)', [0.02 0.1]) && ~strcmp(L.ssrInfo.method, 'ssr_on_OD'), 'pop-up (runNIRSPreproc): a typed band; short channels off skips the short-channel method question');
R = makeSolo(fullfile(tmp, 'manual'), 2);
runWithDialogs(fullfile(root, 'toolbox', 'helperScripts', 'manualPreProc.m'), {'rawdir', R; 'scansPerSubject', 1; 'compile', 0; 'chanCheck', 0; 'numscans', 1; 'motionCorr', 'none'}, {}, here);
fail = fail + check(isfile(fullfile(R, 'PreProcessedFiles', 'SIM_01', 'SIM_01_preprocessed_nonoisych.mat')), 'manualPreProc: runs with the settings typed at the top');
R = makeSolo(fullfile(tmp, 'function'), 2);
addpath(fullfile(here, 'dialog_stubs')); setappdata(0, 'dlgQueue', {R, {'0'; '5'; '0'; '1'; '0'; '2'}, 1});
try, evalc('functionPreProc(''SIM'', 1, 1, ''none'', 0, 0, '''', ''no'')'); ok = true; catch e, ok = false; disp(e.message); end
rmpath(fullfile(here, 'dialog_stubs'));
fail = fail + check(ok && isfile(fullfile(R, 'PreProcessedFiles', 'SIM_02', 'SIM_02_preprocessed.mat')), 'functionPreProc: runs with its arguments and dialogs');

for f = {'runNIRSPreproc.m', fullfile('helperScripts', 'functionPreProc.m')}   % the dialogs are stand-ins here, so read the preselected answer from the source
    d6 = regexp(fileread(fullfile(root, 'toolbox', f{1})), "'Compile data info', \[1 75\], \{[^}]*'(\d)'\}", 'tokens', 'once');
    fail = fail + check(~isempty(d6) && any(strcmp(d6{1}, {'1', '2'})), [f{1} ': the preselected compile output is one that exists (1 or 2)']);
end

% ---- dyads, two scans each: compile, compileOnly, channelLossOnly, plotCheck ----
H = makeDyads(fullfile(tmp, 'dyads'));
preprocessStudy(struct('rawdir', H, 'dataprefix', 'SIM', 'subjectsPerGroup', 2, 'scansPerSubject', 2, 'motionCorr', 'none', 'compInfo', {{'1'; '6'; '1'; '2'; '0'; '2'}}));
P = fullfile(H, 'PreProcessedFiles'); cf = fullfile(P, 'SIM_compile.mat'); K = load(cf);
fail = fail + check(numel(K.oxy3D) == 2 && isfield(K.oxy3D, 'sub1') && size(K.oxy3D(1).sub1, 3) == 2, 'compile during preprocessing (dyads, 2 scans)');
delete(cf);
runWithDialogs(fullfile(root, 'toolbox', 'helperScripts', 'compileOnly.m'), {'dataprefix', 'SIM'; 'IDlength', 6; 'hyperscan', 1; 'numscans', 2; 'chanCheck', 1}, {H}, here);
fail = fail + check(isfile(cf), 'compileOnly: compiles existing outputs');
runWithDialogs(fullfile(root, 'toolbox', 'helperScripts', 'channelLossOnly.m'), {'dataprefix', 'SIM'; 'hyperscan', 1; 'multiscan', 1; 'IDlength', 6; 'numscans', 2; 'channelnum', 10}, {P}, here);
csvs = dir(fullfile(P, '*_channelskept.csv')); rem = readtable(fullfile(P, 'QAreport_allsubj_cleanchannels.csv')); kept = readtable(fullfile(P, 'QAreport_allsubj_channelskept.csv'));
fail = fail + check(numel(csvs) == 2 && all(sum(rem{:, end-1:end}, 'all') + sum(kept{:, end-1:end}, 'all') == 10 * 8), 'channelLossOnly: writes its two tables of channels kept, next to the compile step''s tables of channels removed');
% channelLossOnly: a dyad whose name sorts after SIM_compile.mat is counted, and so is a scan in its own folder when there is one per subject
Z = fullfile(tempname, 'PreProcessedFiles'); z_oxy = zeros(5, 10); z_oxy(:, 3) = NaN;
for g = {'SIM_a', 'SIM_x'}, for s = 'AB', b = [g{1} '_' s]; z = fullfile(Z, g{1}, b, [b '_rest']); mkdir(z); save(fullfile(z, [b '_rest_preprocessed_nonoisych.mat']), 'z_oxy'); end, end
save(fullfile(Z, 'SIM_compile.mat'), 'z_oxy');
for ms = [0 1]
    runWithDialogs(fullfile(root, 'toolbox', 'helperScripts', 'channelLossOnly.m'), {'dataprefix', 'SIM'; 'hyperscan', 1; 'multiscan', ms; 'IDlength', 5; 'numscans', 1; 'channelnum', 10}, {Z}, here);
    Q = readtable(fullfile(Z, 'QAreport_allsubj_channelskept.csv'));
    fail = fail + check(height(Q) == 4 && all(Q{:, end} == 9), sprintf('channelLossOnly: every subject counted, one scan each in its own folder (multiscan = %d)', ms));
end
rmdir(fileparts(Z), 's');
noFig = ~isempty(getenv('FNIRS_TEST_NO_FIGURES'));   % set on cluster nodes where opening a figure crashes MATLAB (no display libraries)
plotArgs = [1 0];
if noFig, plotArgs = []; fprintf('  [SKIP] plotCheck: FNIRS_TEST_NO_FIGURES is set\n'); end
for pa = plotArgs
    try
        runWithDialogs(fullfile(root, 'toolbox', '7_postPreProcessing', 'plotCheck.m'), ...
            {'scn2vis', 1; 'hyper', 1; 'compare', 0; 'plotallChans', pa; 'dataprefix', 'SIM'; 'datapath', P}, {{'1'; '1:3'}}, here); ok = true;
    catch e, ok = false; fprintf('    %s\n', e.message); end
    fail = fail + check(ok, sprintf('plotCheck (%s)', ifelse(pa, 'all channels in one plot', 'one panel per channel')));
end
close all

% ---- testQCoD, practiceProcess ----
R = makeSolo(fullfile(tmp, 'qcod'), 1);
addpath(fullfile(here, 'dialog_stubs')); setappdata(0, 'dlgQueue', {fullfile(R, 'SIM_01')});
try, [mask, q] = testQCoD([], 1, 2); ok = numel(mask) == 10 && size(q, 2) == 10; catch e, ok = false; disp(e.message); end
rmpath(fullfile(here, 'dialog_stubs'));
fail = fail + check(ok, 'testQCoD: channel mask and QCoD values for one scan');
if noFig
    fprintf('  [SKIP] practiceProcess: FNIRS_TEST_NO_FIGURES is set\n');
else
R = makeSolo(fullfile(tmp, 'practice'), 1);
try
    runWithDialogs(fullfile(root, 'toolbox', 'helperScripts', 'practiceProcess.m'), {'scanfolder', fullfile(R, 'SIM_01'); 'outdir', fullfile(tmp, 'practice_out')}, {}, here); ok = true;
catch e, ok = false; fprintf('    %s\n', e.message); end
close all
fail = fail + check(ok && isfile(fullfile(tmp, 'practice_out', 'uncorrected', 'SIM_01_preprocessed.mat')), 'practiceProcess: one-scan walk-through');
end

if fail == 0, fprintf('ALL SMOKE TESTS PASSED\n'); else, error('%d smoke test(s) failed', fail); end
end

% ---------------------------------------------------------------------------------------------------------------------------
% Runs a script with its "settings at the top" replaced (assign: {name, value; ...}) and its dialogs answered from answers, in a
% function workspace of its own. Errors if a dialog is left unanswered or if an answer is left over.
function runWithDialogs(file, assign, answers, here)
    src = fileread(file);
    for k = 1:size(assign, 1)
        v = assign{k, 2}; if ischar(v), v = ['''' v '''']; else, v = mat2str(v); end
        pat = ['(?m)^(\s*)' assign{k, 1} '\s*=[^\n;]*;'];
        if isempty(regexp(src, pat, 'once')), error('runWithDialogs:noSetting', '%s has no setting line for %s', file, assign{k, 1}); end
        src = regexprep(src, pat, ['$1' assign{k, 1} ' = ' strrep(v, '\', '\\') ';'], 'once');
    end
    toolbox = fileparts(fileparts(file)); if endsWith(fileparts(file), 'toolbox'), toolbox = fileparts(file); end
    src = strrep(src, 'mfilename(''fullpath'')', ['''' fullfile(fileparts(file), 'x') '''']);
    d = tempname; mkdir(d); [~, nm] = fileparts(file); f = fullfile(d, ['run_' nm '.m']);
    fid = fopen(f, 'w'); fwrite(fid, src); fclose(fid);
    addpath(d); addpath(fullfile(here, 'dialog_stubs'));
    setappdata(0, 'dlgQueue', answers); setappdata(0, 'dlgLog', {});
    c = onCleanup(@() cleanupRun(d, here, toolbox));
    runIsolated(['run_' nm]);   % own workspace: scripts that start with "clear" must not clear this function's variables
    left = getappdata(0, 'dlgQueue');
    if ~isempty(left), error('runWithDialogs:leftover', '%s: %d scripted dialog answers were not used', nm, numel(left)); end
end
function runIsolated(name), evalc(name); end
function cleanupRun(d, here, toolbox)
    rmpath(d); rmpath(fullfile(here, 'dialog_stubs')); rmdir(d, 's'); addpath(genpath(toolbox)); close all
end

function R = makeSolo(R, nSubj)
    for k = 1:nSubj, d = fullfile(R, sprintf('SIM_%02d', k)); mkdir(d); writeNirs(fullfile(d, 'rec.nirs'), 10 + k); end
end
function H = makeDyads(H)
    for g = 1:2
        for p = 'ab'
            for sc = ["rest", "task"]
                d = fullfile(H, sprintf('SIM_D%d', g), sprintf('SIM_D%d_%s', g, p), sprintf('SIM_D%d_%s_%s', g, p, sc));
                mkdir(d); writeNirs(fullfile(d, 'rec.nirs'), 100 * g + double(p) + strlength(sc));
            end
        end
    end
end

function writeNirs(file, seed)
    nL = 8; nS = 2; nC = nL + nS; n = nSamples(); fs = 5;
    SD = struct('Lambda', [760 850], 'SpatialUnit', 'mm', 'nSrcs', nC, 'nDets', nC);
    SD.SrcPos = [(1:nC)' * 40, zeros(nC, 2)];
    SD.DetPos = SD.SrcPos + [[30 * ones(nL, 1); 8 * ones(nS, 1)], zeros(nC, 2)];
    ch = (1:nC)'; SD.MeasList = [[ch ch ones(nC, 2)]; [ch ch ones(nC, 1) 2 * ones(nC, 1)]];
    t = (0:n-1)' / fs; rng(seed);
    shared = filter(1, [1 -0.99], randn(n, 1)); shared = shared / std(shared);
    OD = 0.02 * randn(n, 2 * nC) + 0.05 * shared * ones(1, 2 * nC) + 0.01 * sin(2 * pi * 1.1 * t);
    OD(700:705, 3) = OD(700:705, 3) + 0.5;                     % one motion spike in channel 3
    d = 1000 * exp(-OD); s = zeros(n, 2); s(50, 1) = 1; s(1500, 2) = 1; aux = zeros(n, 0); %#ok<NASGU>
    save(file, 'd', 's', 't', 'SD', 'aux', '-mat');
end

function n = nSamples(), n = 3000; end   % 600 s at 5 Hz (plotCheck shows the first 480 s)
function writeText(f, txt), fid = fopen(f, 'w'); fwrite(fid, txt); fclose(fid); end
function cleanUp(tmp), close all; set(0, 'DefaultFigureVisible', 'on'); if isfolder(tmp), rmdir(tmp, 's'); end, end
function y = ifelse(c, a, b), if c, y = a; else, y = b; end, end
function f = check(cond, msg), f = ~cond; if cond, r = 'PASS'; else, r = 'FAIL'; end; fprintf('  [%s] %s\n', r, msg); end

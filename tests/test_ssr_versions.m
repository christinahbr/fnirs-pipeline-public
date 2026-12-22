function test_ssr_versions()
% Tests preprocessStudy's ssrVersions setting, which writes one version of the study per short-channel regressor side by side.
% Synthetic .nirs files (8 long + 2 short channels), no participant data needed.
%   cd fnirs-pipeline/tests; matlab -batch "test_ssr_versions"
here = fileparts(mfilename('fullpath')); addpath(genpath(fullfile(fileparts(here), 'toolbox')));
tmp = tempname; mkdir(tmp); cleanup = onCleanup(@() rmdir(tmp, 's')); %#ok<NASGU>
set(0, 'DefaultFigureVisible', 'off'); fail = 0;
R = fullfile(tmp, 'study'); for k = 1:2, d = fullfile(R, sprintf('SIM_%02d', k)); mkdir(d); writeNirs(fullfile(d, 'rec.nirs'), 20 + k); end
base = struct('rawdir', R, 'dataprefix', 'SIM', 'subjectsPerGroup', 1, 'scansPerSubject', 1, 'motionCorr', 'none', 'shortChannels', 'yes', 'device', 2);
out = fullfile(tmp, 'out'); c = base; c.outputDir = out; c.ssrVersions = {'nearest', 'mean', 'pca'};
o = preprocessStudy(c);
v = {'nearest', 'mean', 'pca'}; L = struct();
for k = 1:numel(v)
    f = fullfile(out, ['ssr-' v{k}], 'SIM_01', 'SIM_01_preprocessed.mat');
    ok = isfile(f) && all(string(o.versions.(v{k}).scans.status) == "processed");
    if ok, L.(v{k}) = load(f, 'oxy', 'ssrInfo'); ok = strcmp(L.(v{k}).ssrInfo.regressor, v{k}) && strcmp(L.(v{k}).ssrInfo.method, 'ssr_on_OD'); end
    fail = fail + check(ok, sprintf('%s version: every scan processed into %s, with ssr.regressor = %s', v{k}, ['ssr-' v{k}], v{k}));
end
fail = fail + check(isequal(o.ssrVersions, v) && isfield(o, 'scans') && height(o.scans) == 2, 'out lists the versions; out.scans is filled');
if all(isfield(L, v))
    fail = fail + check(~isequal(L.nearest.oxy, L.mean.oxy) && ~isequal(L.nearest.oxy, L.pca.oxy), 'the versions differ from each other');
    c1 = base; c1.outputDir = fullfile(tmp, 'single'); c1.paramOverrides.ssr.regressor = 'mean'; preprocessStudy(c1);
    S = load(fullfile(tmp, 'single', 'SIM_01', 'SIM_01_preprocessed.mat'), 'oxy');
    fail = fail + check(isequal(S.oxy, L.mean.oxy), 'the mean version equals a separate run with ssr.regressor = mean');
end
errs = {struct('ssrVersions', {{'nearest', 'nearest'}}), struct('ssrVersions', {{'nearest', 'median'}}), struct('ssrVersions', {{'nearest', 'mean'}}, 'shortChannels', 'no')};
what = {'a regressor listed twice', 'an unknown regressor', 'short-channel regression turned off'};
for k = 1:numel(errs)
    c = base; c.outputDir = fullfile(tmp, sprintf('err%d', k)); f = fieldnames(errs{k}); for j = 1:numel(f), c.(f{j}) = errs{k}.(f{j}); end
    ok = false; try, preprocessStudy(c); catch e, ok = strcmp(e.identifier, 'preprocessStudy:ssrVersions'); end
    fail = fail + check(ok && ~isfolder(c.outputDir), sprintf('%s is an error before anything is written', what{k}));
end
close all; set(0, 'DefaultFigureVisible', 'on');
if fail, error('test_ssr_versions: %d check(s) failed', fail); end
fprintf('test_ssr_versions: all checks passed\n');
end

function writeNirs(file, seed)
    nL = 8; nS = 2; nC = nL + nS; n = 3000; fs = 5;
    SD = struct('Lambda', [760 850], 'SpatialUnit', 'mm', 'nSrcs', nC, 'nDets', nC);
    SD.SrcPos = [(1:nC)' * 40, zeros(nC, 2)]; SD.DetPos = SD.SrcPos + [[30 * ones(nL, 1); 8 * ones(nS, 1)], zeros(nC, 2)];
    ch = (1:nC)'; SD.MeasList = [[ch ch ones(nC, 2)]; [ch ch ones(nC, 1) 2 * ones(nC, 1)]];
    t = (0:n-1)' / fs; rng(seed);
    a = filter(1, [1 -0.99], randn(n, 1)); b = filter(1, [1 -0.99], randn(n, 1)); a = a / std(a); b = b / std(b);
    w = [linspace(1, 0, nC)', linspace(0, 1, nC)'];             % two scalp sources, mixed differently across channels
    OD = 0.02 * randn(n, 2 * nC) + 0.05 * [a b] * [w' w'] + 0.01 * sin(2 * pi * 1.1 * t);
    d = 1000 * exp(-OD); s = zeros(n, 1); s(50) = 1; aux = zeros(n, 0); %#ok<NASGU>
    save(file, 'd', 's', 't', 'SD', 'aux', '-mat');
end
function f = check(cond, msg), f = ~cond; if cond, r = 'PASS'; else, r = 'FAIL'; end; fprintf('  [%s] %s\n', r, msg); end

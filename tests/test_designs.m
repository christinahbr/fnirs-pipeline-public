function test_designs()
% preprocessStudy handles every study design with one code path. Synthetic .nirs files (no participant data needed).
%   cd fnirs-pipeline/tests; matlab -batch "test_designs"
here = fileparts(mfilename('fullpath')); root = fileparts(here);
addpath(genpath(fullfile(root, 'toolbox')));
tmp = tempname; mkdir(tmp); cleanup = onCleanup(@() rmdir(tmp, 's'));
fail = 0;
base = struct('dataprefix', 'SIM', 'device', 2, 'motionCorr', 'none');

% ---- the four layouts of fNIRSpreProcessing, plus triads ----
A = makeTree(fullfile(tmp, 'soloSingle'), {'SIM_01', 'SIM_02'}, {}, {});
o = preprocessStudy(cfgFor(base, A, 1, 1));
fail = fail + check(height(o.scans) == 2 && all(strcmp(o.scans.status, 'processed')) && ...
    isfile(fullfile(A, 'PreProcessedFiles', 'SIM_02', 'SIM_02_preprocessed_nonoisych.mat')) && ...
    ~isfile(fullfile(A, 'PreProcessedFiles', 'SIM_02', 'SIM_02_preprocessed_nouncertainch.mat')), 'single subjects, one scan: rawdir/SUBJECT/raw files; two outputs, no _nouncertainch');

B = makeTree(fullfile(tmp, 'soloMulti'), {'SIM_01', 'SIM_02'}, {}, {'rest', 'task'});
o = preprocessStudy(cfgFor(base, B, 1, 2));
fail = fail + check(height(o.scans) == 4 && isfile(fullfile(B, 'PreProcessedFiles', 'SIM_01', 'SIM_01_task', 'SIM_01_task_preprocessed.mat')), ...
    'single subjects, several scans: rawdir/SUBJECT/SCAN/raw files');

C = makeTree(fullfile(tmp, 'dyadMulti'), {'SIM_D1', 'SIM_D2'}, {'a', 'b'}, {'rest', 'task'});
o = preprocessStudy(cfgFor(base, C, 2, 2));
fail = fail + check(height(o.scans) == 8 && isfile(fullfile(C, 'PreProcessedFiles', 'SIM_D2', 'SIM_D2_b', 'SIM_D2_b_task', 'SIM_D2_SIM_D2_b_task_preprocessed.mat')), ...
    'dyads, several scans: rawdir/GROUP/SUBJECT/SCAN, output named GROUP_scan as before');

D = makeTree(fullfile(tmp, 'triadSingle'), {'SIM_T1', 'SIM_T2'}, {'a', 'b', 'c'}, {});
o = preprocessStudy(cfgFor(base, D, 3, 1));
fail = fail + check(height(o.scans) == 6 && isfile(fullfile(D, 'PreProcessedFiles', 'SIM_T1', 'SIM_T1_c', 'SIM_T1_SIM_T1_c_preprocessed.mat')), ...
    'triads, one scan: rawdir/GROUP/SUBJECT/raw files, output named GROUP_subject as before');

o = preprocessStudy(cfgFor(base, D, [], 1));
fail = fail + check(all(strcmp(o.scans.status, 'exists')), 'a second run skips scans already processed (restartable)');
fail = fail + check(height(o.scans) == 6 && isempty(o.problems), 'group size read from the folders when subjectsPerGroup = []');

% ---- the folders are checked against the design ----
ok = false; try, preprocessStudy(cfgFor(base, C, 3, 2)); catch e, ok = strcmp(e.identifier, 'preprocessStudy:countMismatch') && contains(e.message, 'SIM_D1 has 2 subject folders, expected 3'); end
fail = fail + check(ok, 'wrong subjects per group stops before processing, naming the group');
ok = false; try, preprocessStudy(cfgFor(base, C, 2, 3)); catch e, ok = strcmp(e.identifier, 'preprocessStudy:countMismatch') && contains(e.message, 'SIM_D1/SIM_D1_a has 2 scans, expected 3'); end
fail = fail + check(ok, 'wrong scans per subject stops before processing, naming the subject');
E = makeTree(fullfile(tmp, 'uneven'), {'SIM_01', 'SIM_02'}, {}, {'rest', 'task'});
rmdir(fullfile(E, 'SIM_02', 'SIM_02_task'), 's');
ok = false; try, preprocessStudy(cfgFor(base, E, 1, 2)); catch e, ok = strcmp(e.identifier, 'preprocessStudy:countMismatch'); end
c = cfgFor(base, E, 1, 2); c.allowCountMismatch = true;
lastwarn(''); o = preprocessStudy(c); [~, wid] = lastwarn;
fail = fail + check(ok && strcmp(wid, 'preprocessStudy:countMismatch') && height(o.scans) == 3 && numel(o.problems) == 1, ...
    'a missing scan is an error unless allowCountMismatch = true (then a warning and the rest is processed)');
c = cfgFor(base, E, 1, []); c.folders = {'SIM_02'}; o = preprocessStudy(c);
fail = fail + check(height(o.scans) == 1 && strcmp(o.scans.subject{1}, 'SIM_02'), 'cfg.folders restricts the run to the named folders');

% ---- trim times are looked up as (group, scan, subject) ----
F = makeTree(fullfile(tmp, 'dyadTrim'), {'SIM_D1', 'SIM_D2'}, {'a', 'b'}, {'rest', 'task'});
trimTimes = zeros(2, 2, 2); trimTimes(:) = 10 * (1:8);    % different start frame for every group x scan x subject
c = cfgFor(base, F, 2, 2); c.trim = 4; c.trimTimes = trimTimes; preprocessStudy(c);
L = load(fullfile(F, 'PreProcessedFiles', 'SIM_D2', 'SIM_D2_b', 'SIM_D2_b_task', 'SIM_D2_SIM_D2_b_task_preprocessed.mat'), 't');
fail = fail + check(numel(L.t) == nSamples() - trimTimes(2, 2, 2) + 1, 'hyperscan trim uses trimTimes(group, scan, subject)');

% ---- compile step (6) as before ----
H = makeTree(fullfile(tmp, 'compile'), {'SIM_D1', 'SIM_D2'}, {'a', 'b'}, {'rest', 'task'});
c = cfgFor(base, H, 2, 2); c.compInfo = {'1'; '6'; '1'; '2'; '0'; '2'}; preprocessStudy(c);
K = load(fullfile(H, 'PreProcessedFiles', 'SIM_compile.mat'));
fail = fail + check(numel(K.oxy3D) == 2 && isfield(K.oxy3D, 'sub2') && isfile(fullfile(H, 'PreProcessedFiles', 'QAreport_allchans_cleanchannels.csv')), ...
    'compile and channel-loss report run for a hyperscan study');
H2 = makeTree(fullfile(tmp, 'checkOnly'), {'SIM_D1', 'SIM_D2'}, {'a', 'b'}, {'rest', 'task'});
c = cfgFor(base, H2, 2, 2); c.compInfo = {'1'; '6'; '0'; '2'; ''; ''}; preprocessStudy(c);
fail = fail + check(isfile(fullfile(H2, 'PreProcessedFiles', 'QAreport_allchans_cleanchannels.csv')) && ...
    ~isfile(fullfile(H2, 'PreProcessedFiles', 'SIM_compile.mat')), ...
    'channel-loss check without compile: writes the reports (for the _nonoisych output), saves no compile file');
c = cfgFor(base, H2, 2, 2); c.compInfo = {'0'; '6'; '1'; '2'; '0'; '3'};
fail = fail + check(throws(@() preprocessStudy(c), 'preprocessStudy:chReject'), 'compile option 3 (uncertain channels, removed 2026-12-02) is a clear error');
fail = fail + check(throws(@() compileNIRSdata(fullfile(H, 'PreProcessedFiles'), 'SIM', 1, 3, 2, 0, {'rest', 'task'}), 'compileNIRSdata:chReject'), ...
    'compileNIRSdata rejects ch_reject 3');
% one scan per subject in a folder of its own (SUBJECT/SCAN), for dyads and single subjects, compiled
for nS = [1 2]
    if nS == 1, G = makeTree(fullfile(tmp, 'oneScan1'), {'SIM_01', 'SIM_02'}, {}, {'rest'}); else, G = makeTree(fullfile(tmp, 'oneScan2'), {'SIM_D1', 'SIM_D2'}, {'a', 'b'}, {'rest'}); end
    c = cfgFor(base, G, nS, 1); c.compInfo = {'0'; '6'; '1'; '1'; '0'; '2'};
    preprocessStudy(c); K = load(fullfile(G, 'PreProcessedFiles', 'SIM_compile.mat'), 'oxy3D');
    if nS == 1, x = K.oxy3D.subdata; else, x = K.oxy3D.sub2; end
    fail = fail + check(size(x, 3) == 2 && size(x, 2) == 10 && all(any(isfinite(x) & x ~= 0, [1 2])), sprintf('compile with one scan in its own folder, %d subject(s) per group', nS));
end
% several trigger codes: every code is kept, and a column is the same code for every subject, scan and partner
G = makeTree(fullfile(tmp, 'codes'), {'SIM_01', 'SIM_02', 'SIM_03'}, {}, {'rest'});
setS(fullfile(G, 'SIM_01', 'SIM_01_rest', 'SIM_01_rest.nirs'), [50 1; 80 2; 90 3]); setS(fullfile(G, 'SIM_02', 'SIM_02_rest', 'SIM_02_rest.nirs'), [60 3]);
setS(fullfile(G, 'SIM_03', 'SIM_03_rest', 'SIM_03_rest.nirs'), zeros(0, 2));
c = cfgFor(base, G, 1, 1); c.compInfo = {'1'; '6'; '1'; '1'; '0'; '2'};
preprocessStudy(c); K = load(fullfile(G, 'PreProcessedFiles', 'SIM_compile.mat'), 'oxy3D'); X = K.oxy3D.triggers;
fail = fail + check(size(X, 2) == 3 && height(K.oxy3D.triggerCodes) == 3 && isequal(hits(X(:, :, 1)), [50 1; 80 2; 90 3]) && isequal(hits(X(:, :, 2)), [60 3]) && isempty(hits(X(:, :, 3))), ...
    'compile keeps every trigger code, in the same column for every subject');
% the same with a corrected trigger list, where each scan's own s has columns only for the codes it has
triggerReport(struct('rawdir', G, 'dataprefix', 'SIM', 'subjectsPerGroup', 1, 'scansPerSubject', 1));
c.overwrite = true; lastwarn(''); preprocessStudy(c); [wmsg, wid] = lastwarn;      % also compiles again next to the first _compile.mat and the .csv reports
L = load(fullfile(G, 'PreProcessedFiles', 'SIM_02', 'SIM_02_rest', 'SIM_02_rest_preprocessed.mat'), 's', 'triggerColumns');
K = load(fullfile(G, 'PreProcessedFiles', 'SIM_compile.mat'), 'oxy3D'); X = K.oxy3D.triggers;
fail = fail + check(size(L.s, 2) == 1 && L.triggerColumns.code == 3 && size(X, 3) == 3 && isequal(K.oxy3D.triggerCodes.code', [1 2 3]) && ...
    isequal(hits(X(:, :, 1)), [50 1; 80 2; 90 3]) && isequal(hits(X(:, :, 2)), [60 3]) && isempty(hits(X(:, :, 3))), ...
    'compile lines up the codes of a corrected trigger list, and compiling twice adds no extra subject');
fail = fail + check(strcmp(wid, 'compileNIRSdata:triggersDiffer') && contains(wmsg, 'SIM_01: code 1: 1 here, 0 in 2 of 3') && contains(wmsg, 'SIM_03: code 3: 0 here, 1 in 2 of 3'), ...
    'compile warns which subjects have different triggers');
G = makeTree(fullfile(tmp, 'codes2'), {'SIM_D1', 'SIM_D2'}, {'a', 'b'}, {'rest', 'task'});
setS(fullfile(G, 'SIM_D1', 'SIM_D1_b', 'SIM_D1_b_task', 'SIM_D1_b_task.nirs'), [70 4]);      % every other scan has code 1 at sample 50
triggerReport(struct('rawdir', G, 'dataprefix', 'SIM', 'subjectsPerGroup', 2, 'scansPerSubject', 2));
c = cfgFor(base, G, 2, 2); c.compInfo = {'0'; '6'; '1'; '2'; '0'; '2'}; preprocessStudy(c); K = load(fullfile(G, 'PreProcessedFiles', 'SIM_compile.mat'), 'oxy3D');
fail = fail + check(isequal(K.oxy3D(2).triggerCodes.code', [1 4]) && isequal(hits(K.oxy3D(2).triggers2(:, :, 1)), [70 2]) && isequal(hits(K.oxy3D(2).triggers1(:, :, 1)), [50 1]) && ...
    isequal(hits(K.oxy3D(2).triggers2(:, :, 2)), [50 1]) && isequal(hits(K.oxy3D(1).triggers2(:, :, 1)), [50 1]), 'the same for dyads: one code list for both partners and every scan');
% scan names: nothing left after the prefix and ID length, and a blank prefix
G = makeTree(fullfile(tmp, 'shortNames'), {'S_1', 'S_2'}, {'A', 'B'}, {'rest'});
c = cfgFor(base, G, 2, 1); c.dataprefix = 'S'; c.compInfo = {'1'; '9'; '1'; '1'; '0'; '2'}; preprocessStudy(c);
K = load(fullfile(G, 'PreProcessedFiles', 'S_compile.mat'), 'oxy3D');
fail = fail + check(strcmp(K.oxy3D.name, 'scan1') && size(K.oxy3D.sub2, 3) == 2, 'compile when no scan name is left after the prefix and ID length');
G = fullfile(tmp, 'blankPrefix');
for q = {'S01', 'S02'}, for r = {'rest', 'task'}, mkdir(fullfile(G, q{1}, r{1})); writeNirs(fullfile(G, q{1}, r{1}, 'rec.nirs'), 5); end, end
c = cfgFor(base, G, 1, 2); c.dataprefix = ''; c.compInfo = {'1'; '5'; '1'; '2'; '0'; '2'}; preprocessStudy(c);
K = load(fullfile(G, 'PreProcessedFiles', '_compile.mat'), 'oxy3D');
fail = fail + check(isequal({K.oxy3D.name}, {'rest', 'task'}) && size(K.oxy3D(1).subdata, 3) == 2 && all(any(K.oxy3D(2).subdata(:, 1, :) ~= 0, 1)), 'compile with a blank prefix: the two subjects only, scans named by folder');

% single subjects whose scan folders share a name (S01/rest, S02/rest): own names, own triggers
G = fullfile(tmp, 'sameName'); mkdir(fullfile(G, 'S01', 'rest')); mkdir(fullfile(G, 'S02', 'rest'));
writeNirs(fullfile(G, 'S01', 'rest', 'rec.nirs'), 1); writeNirs(fullfile(G, 'S02', 'rest', 'rec.nirs'), 2);
f = fullfile(G, 'S02', 'rest', 'rec.nirs'); U = load(f, '-mat'); U.s(:) = 0; save(f, '-struct', 'U', '-mat');   % S02 has no triggers
triggerReport(struct('rawdir', G, 'subjectsPerGroup', 1, 'scansPerSubject', 1));
o = preprocessStudy(struct('rawdir', G, 'subjectsPerGroup', 1, 'scansPerSubject', 1, 'device', 2, 'motionCorr', 'none'));
E1 = load(fullfile(o.scans.outpath{1}, 'S01_rest_preprocessed.mat'), 'events'); E2 = load(fullfile(o.scans.outpath{2}, 'S02_rest_preprocessed.mat'), 'events');
fail = fail + check(isequal(o.scans.saveName, {'S01_rest'; 'S02_rest'}) && height(E1.events) == 1 && height(E2.events) == 0, ...
    'single subjects with same-named scan folders: SUBJECT_SCAN names, and a subject without triggers does not get another subject''s');

% an old output folder that still holds a _nouncertainch file: the right file is chosen by name
oldFolder = fullfile(H, 'PreProcessedFiles', 'SIM_D1', 'SIM_D1_a', 'SIM_D1_a_rest');
f2 = dir(fullfile(oldFolder, '*_preprocessed_nonoisych.mat'));
U = load(fullfile(f2(1).folder, f2(1).name)); U.oxy(:) = 999; U.z_oxy(:) = 999;     % a stale third file that must not be picked
save(strrep(fullfile(f2(1).folder, f2(1).name), '_nonoisych', '_nouncertainch'), '-struct', 'U');
delete(fullfile(H, 'PreProcessedFiles', 'SIM_compile.mat'));   % compileNIRSdata lists SIM* in the folder, so the earlier compile file would count as a dyad
[~, ox] = compileNIRSdata(fullfile(H, 'PreProcessedFiles'), 'SIM', 1, 2, 2, 0, {'rest', 'task'});
fail = fail + check(~any(ox(1).sub1(:, :, 1) == 999, 'all'), 'compile picks _nonoisych by name even when an old _nouncertainch file is present');
H3 = makeTree(fullfile(tmp, 'compileTriad'), {'SIM_T1', 'SIM_T2'}, {'a', 'b', 'c'}, {'rest', 'task'});
c = cfgFor(base, H3, 3, 2); c.compInfo = {'1'; '6'; '1'; '2'; '0'; '1'}; preprocessStudy(c);
K3 = load(fullfile(H3, 'PreProcessedFiles', 'SIM_compile.mat'));
Q3 = readtable(fullfile(H3, 'PreProcessedFiles', 'QAreport_allsubj_allchannels.csv'));
fail = fail + check(isfield(K3.oxy3D, 'lostsubxch3') && height(Q3) == 6 && ismember('Group', Q3.Properties.VariableNames), ...
    'compile + channel-loss check for triads with all channels (ch_reject 1): reports for every group member');
c.compInfo = {'0'; '6'; '1'; '2'; '0'; ''};
fail = fail + check(throws(@() preprocessStudy(c), 'preprocessStudy:chReject'), 'compile with no output choice is a clear error');

if fail == 0, fprintf('ALL DESIGN TESTS PASSED\n'); else, error('%d design test(s) failed', fail); end
end

% Puts triggers [sample column; ...] in a simulated recording (an empty list: none).
function setS(file, T)
U = load(file, '-mat'); U.s = zeros(nSamples(), max([1; T(:, 2)]));
for q = 1:size(T, 1), U.s(T(q, 1), T(q, 2)) = 1; end
save(file, '-struct', 'U', '-mat');
end

function h = hits(X), [r, c] = find(X ~= 0); h = sortrows([r c]); if isempty(h), h = []; end, end

function c = cfgFor(base, rawdir, nSub, nScan)
c = base; c.rawdir = rawdir; c.subjectsPerGroup = nSub; c.scansPerSubject = nScan;
end

function n = nSamples(), n = 1500; end

% Builds rawdir/<top>/[<top>_<subj>/][<..>_<scan>/]<name>.nirs with synthetic Homer2-format data (8 long + 2 short channels).
function rawdir = makeTree(rawdir, tops, subjs, scans)
for i = 1:numel(tops)
    if isempty(subjs), subjFolders = {fullfile(rawdir, tops{i})};
    else, subjFolders = cellfun(@(x) fullfile(rawdir, tops{i}, [tops{i} '_' x]), subjs, 'UniformOutput', false); end
    for j = 1:numel(subjFolders)
        if isempty(scans), scanFolders = subjFolders(j);
        else, [~, sn] = fileparts(subjFolders{j}); scanFolders = cellfun(@(x) fullfile(subjFolders{j}, [sn '_' x]), scans, 'UniformOutput', false); end
        for k = 1:numel(scanFolders)
            mkdir(scanFolders{k}); [~, nm] = fileparts(scanFolders{k});
            writeNirs(fullfile(scanFolders{k}, [nm '.nirs']), 100 * i + 10 * j + k);
        end
    end
end
end

function writeNirs(file, seed)
nL = 8; nS = 2; nC = nL + nS;
SD = struct('Lambda', [760 850], 'SpatialUnit', 'mm', 'nSrcs', nC, 'nDets', nC);
SD.SrcPos = [(1:nC)' * 10, zeros(nC, 2)];
SD.DetPos = SD.SrcPos + [[30 * ones(nL, 1); 8 * ones(nS, 1)], zeros(nC, 2)];
ch = (1:nC)'; SD.MeasList = [[ch ch ones(nC, 2)]; [ch ch ones(nC, 1) 2 * ones(nC, 1)]];
SD.MeasListAct = ones(2 * nC, 1); SD.MeasListVis = SD.MeasListAct;
fs = 5; n = nSamples(); t = (0:n-1)' / fs; rng(seed);
shared = filter(1, [1 -0.99], randn(n, 1)); shared = shared / std(shared);
OD = 0.02 * randn(n, 2 * nC) + 0.05 * shared * ones(1, 2 * nC) + 0.01 * sin(2 * pi * 1.1 * t);
OD(700:705, 3) = OD(700:705, 3) + 0.5;     % one motion spike
d = 1000 * exp(-OD); s = zeros(n, 1); s(50) = 1; aux = zeros(n, 0); %#ok<NASGU>
save(file, 'd', 's', 't', 'SD', 'aux', '-mat');
end

function y = ifelse(c, a, b), if c, y = a; else, y = b; end, end
function f = check(cond, msg), f = ~cond; if cond, r = 'PASS'; else, r = 'FAIL'; end; fprintf('  [%s] %s\n', r, msg); end
function ok = throws(f, id)
    try, f(); ok = false; catch e, ok = strcmp(e.identifier, id); end
end

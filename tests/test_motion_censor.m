function test_motion_censor()
% Motion censoring for the optional ISC sensitivity analysis: motionCensorMask (union of the partners' motion flags, aligned to the
% saved data) and iscCensored (correlation over the samples kept). Synthetic data only.
%   cd fnirs-pipeline/tests; matlab -batch "test_motion_censor"
here = fileparts(mfilename('fullpath')); root = fileparts(here);
addpath(genpath(fullfile(root, 'toolbox')));
fail = 0;

% ---- motionCensorMask on hand-made outputs ----
T = 100; N = 4;
o1 = fakeOut(T, N); o2 = fakeOut(T, N);
o1.motionFlags.chan(11:20, 2) = true;          % partner 1, channel 2
o2.motionFlags.chan(51:60, 2) = true;          % partner 2, channel 2
o2.motionFlags.chan(31:35, 4) = true;          % partner 2, channel 4
[m, info] = motionCensorMask({o1, o2});
fail = fail + check(isequal(size(m), [T N]) && all(m(11:20, 2)) && all(m(51:60, 2)) && all(m(31:35, 4)) && nnz(m) == 25, ...
    'mask is the union of both partners'' flags, channel by channel');
fail = fail + check(abs(info.fracCensored(2) - 0.20) < 1e-12 && info.fracCensored(1) == 0 && isequal(size(info.fracPerPartner), [2 N]) ...
    && abs(info.fracPerPartner(1, 2) - 0.10) < 1e-12, 'fraction censored reported per channel, and per partner');
[ms, is] = motionCensorMask({o1, o2}, struct('segments', [11 60; 1 50]));
fail = fail + check(isequal(size(ms), [50 N]) && all(ms(1:10, 2)) && all(ms(21:35, 4) == [false(10, 1); true(5, 1)]) && isequal(is.segments, [11 60; 1 50]), ...
    'segments: each partner''s flags are cut to its own window before the union');
bad = o2; bad.motionFlags.chan = bad.motionFlags.chan(1:end-1, :);
fail = fail + check(throws(@() motionCensorMask({o1, bad}), 'motionCensorMask:alignment'), 'flags that do not match the saved samples stop with an error');
short = fakeOut(T - 10, N);
fail = fail + check(throws(@() motionCensorMask({o1, short}), 'motionCensorMask:length'), 'different recording lengths need segments');
noflag = o2; noflag.motionFlags = struct('error', 'x');
fail = fail + check(throws(@() motionCensorMask({o1, noflag}), 'motionCensorMask:noFlags'), 'a failed flagging step is reported, not ignored');
fail = fail + check(throws(@() motionCensorMask({o1, o2}, struct('union', 'self')), 'motionCensorMask:union'), 'only the partners union is accepted');

% ---- iscCensored: censoring removes an artifact that is in one partner only ----
rng(7); L = 2000; C = 3;
shared = filter(1, [1 -0.95], randn(L, C));
x1 = shared + 0.5 * randn(L, C); x2 = shared + 0.5 * randn(L, C);
clean = iscCensored(x1, x2, []);
x2a = x2; x2a(801:1000, 1) = x2a(801:1000, 1) + 40 * randn(200, 1);     % a large artifact in partner 2, channel 1
mk = false(L, C); mk(801:1000, 1) = true;
raw = iscCensored(x1, x2a, []); cen = iscCensored(x1, x2a, mk);
fail = fail + check(raw.r(1) < clean.r(1) - 0.2 && abs(cen.r(1) - clean.r(1)) < 0.05 && isequal(cen.r(2:3), clean.r(2:3)), ...
    sprintf('censoring the artifact restores the correlation (clean %.2f, with artifact %.2f, censored %.2f); other channels unchanged', clean.r(1), raw.r(1), cen.r(1)));
fail = fail + check(cen.nKept(1) == L - 200 && abs(cen.fracCensored(1) - 0.1) < 1e-12 && cen.minValid == pipelineParams().isc.minValid, ...
    'samples kept and fraction censored reported; minValid comes from isc.minValid');
mk2 = false(L, C); mk2(1:round(0.6 * L), 2) = true;
r2 = iscCensored(x1, x2, mk2);
fail = fail + check(isnan(r2.r(2)) && ~isnan(r2.r(1)), 'a channel with less than isc.minValid of the window left gets NaN');
x1n = x1; x1n(:, 3) = NaN;
r3 = iscCensored(x1n, x2, []);
fail = fail + check(isnan(r3.r(3)) && r3.nKept(3) == 0, 'a bad (all-NaN) channel stays NaN');
fail = fail + check(throws(@() iscCensored(x1, x2(1:end-1, :), []), 'iscCensored:size'), 'partners of different length are an error');

% ---- alignment on real pipeline output: a trimmed recording keeps flags and data on the same samples ----
tmp = tempname; mkdir(tmp); cleanup = onCleanup(@() rmdir(tmp, 's'));
n = 1500; fs = 5; spikeRaw = 700; startFrame = 201;
for p = 1:2
    f = fullfile(tmp, 'SIM_D1', sprintf('SIM_D1_%c', 'a' + p - 1)); mkdir(f);
    writeNirs(fullfile(f, sprintf('SIM_D1_%c.nirs', 'a' + p - 1)), 10 + p, n, fs, ifelse(p == 1, spikeRaw, []));
end
trimTimes = startFrame * ones(1, 1, 2);
preprocessStudy(struct('rawdir', tmp, 'dataprefix', 'SIM', 'subjectsPerGroup', 2, 'scansPerSubject', 1, 'device', 2, 'motionCorr', 'none', ...
    'trim', 4, 'trimTimes', trimTimes));
A = load(fullfile(tmp, 'PreProcessedFiles', 'SIM_D1', 'SIM_D1_a', 'SIM_D1_SIM_D1_a_preprocessed_nonoisych.mat'));
B = load(fullfile(tmp, 'PreProcessedFiles', 'SIM_D1', 'SIM_D1_b', 'SIM_D1_SIM_D1_b_preprocessed_nonoisych.mat'));
fail = fail + check(size(A.motionFlags.chan, 1) == size(A.oxy, 1) && numel(A.t) == n - startFrame + 1, ...
    'after trimming, motionFlags has one row per saved sample');
outRow = spikeRaw - startFrame + 1;                       % the raw spike's row in the trimmed output
[mm, ii] = motionCensorMask({A, B});
hit = find(mm(:, 3));
fail = fail + check(all(mm(outRow:outRow + 5, 3)) && ~any(mm(spikeRaw - 5:spikeRaw + 10, 3)), ...
    sprintf('the spike at raw sample %d is censored at output row %d, not at row %d (flagged rows in channel 3: %s)', spikeRaw, outRow, spikeRaw, mat2str(hit')));
fail = fail + check(ii.fracPerPartner(2, 3) < ii.fracPerPartner(1, 3) && ii.fracCensored(3) > 0, 'only the partner with the spike contributes it');

if fail == 0, fprintf('ALL MOTION CENSOR TESTS PASSED\n'); else, error('%d motion censor test(s) failed', fail); end
end

function o = fakeOut(T, N)
o = struct('oxy', randn(T, N), 't', (0:T-1)' / 5, 'motionFlags', struct('chan', false(T, N), 'params', struct('stdThresh', 5)));
end

% Synthetic Homer2-format .nirs (8 long + 2 short channels), as in test_designs; optional spike in channel 3 at sample spikeAt.
function writeNirs(file, seed, n, fs, spikeAt)
nL = 8; nS = 2; nC = nL + nS;
SD = struct('Lambda', [760 850], 'SpatialUnit', 'mm', 'nSrcs', nC, 'nDets', nC);
SD.SrcPos = [(1:nC)' * 10, zeros(nC, 2)];
SD.DetPos = SD.SrcPos + [[30 * ones(nL, 1); 8 * ones(nS, 1)], zeros(nC, 2)];
ch = (1:nC)'; SD.MeasList = [[ch ch ones(nC, 2)]; [ch ch ones(nC, 1) 2 * ones(nC, 1)]];
SD.MeasListAct = ones(2 * nC, 1); SD.MeasListVis = SD.MeasListAct;
t = (0:n-1)' / fs; rng(seed);
shared = filter(1, [1 -0.99], randn(n, 1)); shared = shared / std(shared);
OD = 0.02 * randn(n, 2 * nC) + 0.05 * shared * ones(1, 2 * nC) + 0.01 * sin(2 * pi * 1.1 * t);
if ~isempty(spikeAt), OD(spikeAt:spikeAt + 5, [3 3 + nC]) = OD(spikeAt:spikeAt + 5, [3 3 + nC]) + 0.5; end
d = 1000 * exp(-OD); s = zeros(n, 1); s(50) = 1; aux = zeros(n, 0); %#ok<NASGU>
save(file, 'd', 's', 't', 'SD', 'aux', '-mat');
end

function y = ifelse(c, a, b), if c, y = a; else, y = b; end, end
function f = check(cond, msg), f = ~cond; if cond, r = 'PASS'; else, r = 'FAIL'; end; fprintf('  [%s] %s\n', r, msg); end
function ok = throws(f, id)
    try, f(); ok = false; catch e, ok = strcmp(e.identifier, id); end
end

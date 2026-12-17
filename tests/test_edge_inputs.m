function test_edge_inputs()
% Inputs that used to finish as 'processed' with wrong or empty results: probe units, missing positions, flat channels, NIRScout trigger
% codes, triggers outside the recording, too few channels for the spatial filter, clocks that do not start at 0, folder name clashes.
%   cd fnirs-pipeline/tests; matlab -batch "test_edge_inputs"
here = fileparts(mfilename('fullpath')); addpath(genpath(fullfile(here, '..', 'toolbox')));
fail = 0; rng(7); tmp = tempname; mkdir(tmp); cleaner = onCleanup(@() rmdir(tmp, 's'));

% ---- concentration does not depend on the length unit of the probe ----
SD = probe(4, 0); n = 500; dod = 0.01 * randn(n, 8); ppf = [6 6];
ref = hmrOD2Conc(dod, SD, ppf);
same = @(x) norm(x(:) - ref(:)) < 1e-10 * norm(ref(:));
cm = SD; cm.SrcPos = SD.SrcPos / 10; cm.DetPos = SD.DetPos / 10; cm.SpatialUnit = 'cm';
m = SD; m.SrcPos = SD.SrcPos / 1000; m.DetPos = SD.DetPos / 1000; m.SpatialUnit = 'm';
noUnit = rmfield(cm, 'SpatialUnit');
fail = fail + check(all(isfinite(ref(:))) && same(hmrOD2Conc(dod, cm, ppf)), 'HbO/HbR: positions in cm match mm');
fail = fail + check(same(hmrOD2Conc(dod, m, ppf)), 'HbO/HbR: positions in m match mm');
fail = fail + check(same(hmrOD2Conc(dod, noUnit, ppf)), 'HbO/HbR: cm positions with no SpatialUnit match mm');
zero = SD; zero.SrcPos(:) = 0; zero.DetPos(:) = 0;
fail = fail + check(raises(@() hmrOD2Conc(dod, zero, ppf), 'hmrOD2Conc:noPositions'), 'all probe positions zero: a clear error');

% ---- NIRScout: each marker code gets its own column ----
d = fullfile(tmp, 'scout'); mkdir(d);
writeText(fullfile(d, 'NIRS.hdr'), sprintf(['[ImagingParameters]\nSamplingRate=5.000000\nWavelengths="760\t850"\n[Markers]\nEvents="#\n' ...
    '2.0\t1\t10\n4.0\t2\t20\n6.0\t1\t30\n#"\n[DataStructure]\nS-D-Mask="#\n1\t1\n#"\n']));
writematrix(rand(100, 2), fullfile(d, 'NIRS.wl1'), 'FileType', 'text', 'Delimiter', ' ');
writematrix(rand(100, 2), fullfile(d, 'NIRS.wl2'), 'FileType', 'text', 'Delimiter', ' ');
[~, ~, ~, ~, s, codes] = extractNIRxData(d);
fail = fail + check(isequal(codes, [1 2]) && isequal(find(s(:, 1))', [10 30]) && isequal(find(s(:, 2))', 20), 'NIRScout: triggers go in the column of their own code');

% ---- flat channels fail the screen and are not regressed on ----
fs = 5; n = 3000; S = soloProbe(); t = (0:n-1)' / fs;
shared = filter(1, [1 -0.99], randn(n, 1)); shared = shared / std(shared);
OD = 0.02 * randn(n, 20) + 0.05 * shared * ones(1, 20); I = 1000 * exp(-OD);
P = pipelineParams();
flat = I; flat(:, [10 20]) = 1000;
[~, mask] = removeBadChannels(flat, fs, P);
fail = fail + check(mask(10) == 0 && all(mask(1:9) == 1), 'a flat channel (constant intensity) fails the QCoD screen');
dodF = 0.01 * randn(n, 20); dodF(:, [9 19]) = 0.01 * randn(n, 2); dodF(:, [10 20]) = 0;
[dout, info] = shortSeparationRegression(dodF, S, 15, false);
fail = fail + check(isequal(info.shortUsed, 9) && isequal(info.shortExcluded, 10) && all(isfinite(dout(:))), 'short-channel regression leaves out a flat short channel');

% ---- through the whole scan: flat short channel; trigger past the end of the recording ----
scan = fullfile(tmp, 'scan'); mkdir(scan); out = fullfile(tmp, 'out');
SD = S; d = flat; s = zeros(n, 1); s(100) = 1; aux = zeros(n, 0); save(fullfile(scan, 'rec.nirs'), 'd', 's', 't', 'SD', 'aux', '-mat'); %#ok<NASGU>
cfg = struct('device', 0, 'numaux', 0, 'motionCorr', 'wavelet', 'trim', 1, 'trimTimes', [], 'rawdir', tmp, 'bidsOutput', false, 'useAux', false, 'overwrite', true, 'triggers', '');
L = table("X", 1, "start", 20, 'VariableNames', {'scan_id', 'code', 'label', 'onset_s'}); L = [L; {"X", 1, "manual", 99999}];
cfg.triggerList = struct('checked', "X", 'triggers', L, 'file', "triggers.csv");
warnState = warning('off', 'preprocessScan:triggerOutOfRange');
status = preprocessScan(scan, out, 'X', cfg, P, [1; 1; 1; 1]);
warning(warnState); [~, warnId] = lastwarn;
R = load(fullfile(out, 'X_preprocessed.mat'));
fail = fail + check(strcmp(status, 'processed') && all(isfinite(R.oxy(:, 1:8)), 'all') && isequal(R.ssrInfo.method, 'ssr_on_OD'), 'scan with a flat short channel: long channels are still corrected, not NaN');
fail = fail + check(nnz(R.s) == 1 && abs(R.t(find(R.s, 1)) - 20) < 1 / fs && strcmp(warnId, 'preprocessScan:triggerOutOfRange'), 'a trigger past the end of the recording is skipped with a warning');

% ---- macOS ._ files next to the data are ignored ----
mac = fullfile(tmp, 'mac'); mkdir(mac); n = 1000; t = (0:n-1)' / fs; SD = soloProbe(); d = 1000 * exp(-0.02 * randn(n, 20)); s = zeros(n, 1); aux = zeros(n, 0);
save(fullfile(mac, 'rec.nirs'), 'd', 's', 't', 'SD', 'aux', '-mat');
for x = ["._rec.nirs", "._rec.snirf", "._rec_probeInfo.mat", "._digpts.txt", "._rec.hdr"], writeText(fullfile(mac, x), 'not data'); end
status = preprocessScan(mac, fullfile(tmp, 'outMac'), 'M', rmfield(cfg, 'triggerList'), P, [1; 1; 1; 1]);
fail = fail + check(strcmp(status, 'processed'), 'macOS ._ files: the scan reads the real files');

% ---- a recording shorter than one cycle of the high-pass cutoff stops with a clear message, whatever the number of channels ----
short = fullfile(tmp, 'short'); mkdir(short); m = 61; d = 1000 * exp(-0.01 * randn(m, 368)); t = (0:m-1)' / fs; s = zeros(m, 1); aux = zeros(m, 0);
SD = probe(184, 0); save(fullfile(short, 'rec.nirs'), 'd', 's', 't', 'SD', 'aux', '-mat');
cfgS = rmfield(cfg, 'triggerList');
fail = fail + check(raises(@() preprocessScan(short, fullfile(tmp, 'outShort'), 'S', cfgS, P, [1; 1; 1; 1]), 'preprocessScan:tooShort'), 'a 12 s recording: "too short" error');
SD.MeasListAct = ones(368, 1); wn = hmrMotionCorrectWavelet(0.01 * randn(m, 368), SD, P.motionCorrection.waveletIQR);
fail = fail + check(size(wn, 1) == m, 'wavelet correction keeps the length when there are more data columns than samples');

% ---- spatial PC filter needs more than a couple of channels ----
SDf = probe(2, 0); SDf.MeasListAct = ones(4, 1); co = rand(2, 3) + 5; tf = (0:999)' / fs; If = 1000 * exp(-0.02 * randn(1000, 4));
fail = fail + check(raises(@() fNIRSFilterPipeline(If, SDf, fs, 'spatialPC', co, tf, false, struct('params', P)), 'fNIRSFilterPipeline:spatialPCChannels'), 'spatial PC filter with 2 channels: a clear error');

% ---- .tri onsets are measured from the first sample ----
dir3 = fullfile(tmp, 'tri'); mkdir(dir3); SD = probe(2, 0); t = 100 + (0:999)' / fs; d = 1000 + rand(1000, 4); s = zeros(1000, 1); aux = zeros(1000, 0);
save(fullfile(dir3, 'rec.nirs'), 'd', 's', 't', 'SD', 'aux', '-mat');
writeText(fullfile(dir3, 'rec_lsl.tri'), sprintf('2026-01-01T00:00:00;500;3\n'));
T = readTriggers(dir3);
fail = fail + check(height(T) == 1 && abs(T{1, 3} - 100) < 1e-9, '.tri trigger: onset counted from the first sample when the clock starts at 100 s');

% ---- folderRename does not move a folder inside one that already has the new name ----
r = fullfile(tmp, 'rename'); mkdir(fullfile(r, 'A')); mkdir(fullfile(r, 'IPC_A'));
fail = fail + check(raises(@() folderRename(r, 'IPC', 0, 0, true), 'folderRename:exists') && isfolder(fullfile(r, 'A')) && ~isfolder(fullfile(r, 'IPC_A', 'A')), 'folderRename: a name clash stops before anything moves');

% ---- SNIRF stim data with as many triggers as columns ----
f = fullfile(tmp, 'sq.snirf'); tt = (0:999)' / fs; h5create(f, '/nirs/data1/time', size(tt)); h5write(f, '/nirs/data1/time', tt);
x = [0.5 1 1; 20 1 1; 30 1 1]; h5create(f, '/nirs/stim1/data', size(x)); h5write(f, '/nirs/stim1/data', x);
tr = readSnirfStims(f);
fail = fail + check(isequal(tr.Onset(:)', [0.5 20 30]), 'SNIRF: 3 triggers x 3 columns keep their onsets');

if fail == 0, fprintf('ALL EDGE INPUT TESTS PASSED\n'); else, error('%d edge input test(s) failed', fail); end
end

function SD = probe(nL, nS)
    nC = nL + nS; SD = struct('Lambda', [760 850], 'SpatialUnit', 'mm', 'nSrcs', nC, 'nDets', nC);
    SD.SrcPos = [(1:nC)' * 40, zeros(nC, 2)]; SD.DetPos = SD.SrcPos + [[30 * ones(nL, 1); 8 * ones(nS, 1)], zeros(nC, 2)];
    ch = (1:nC)'; SD.MeasList = [[ch ch ones(nC, 2)]; [ch ch ones(nC, 1) 2 * ones(nC, 1)]];
end
function SD = soloProbe(), SD = probe(8, 2); end
function ok = raises(fn, id), ok = false; try, fn(); catch e, ok = strcmp(e.identifier, id); end, end
function writeText(f, txt), fid = fopen(f, 'w'); fwrite(fid, txt); fclose(fid); end
function f = check(cond, msg), f = ~cond; if cond, r = 'PASS'; else, r = 'FAIL'; end; fprintf('  [%s] %s\n', r, msg); end

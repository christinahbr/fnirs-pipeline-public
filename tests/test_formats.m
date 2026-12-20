function test_formats()
% Short channels, accelerometers and file formats.
%  * synthetic: probe units (mm / cm / m / missing / wrong), short detectors listed in a NIRScout .hdr, ssr.doSSR = 'auto',
%    accelerometer trimming keeps the samples x 4 x 3 layout, folders without a prefix.
%   cd fnirs-pipeline/tests; matlab -batch "test_formats"
here = fileparts(mfilename('fullpath')); root = fileparts(here);
addpath(genpath(fullfile(root, 'toolbox')));
tmp = tempname; mkdir(tmp); cleanup = onCleanup(@() rmdir(tmp, 's'));
fail = 0;

% ---- probe units ----
SD = probe(30, 8);   % mm
fail = fail + check(probeUnitScale(SD) == 1, 'positions in mm read as mm');
c = SD; c.SrcPos = c.SrcPos / 10; c.DetPos = c.DetPos / 10; c.SpatialUnit = 'cm';
fail = fail + check(probeUnitScale(c) == 10 && isequal(findShortChannels_(c), findShortChannels_(SD)), 'positions in cm (NIRx probeInfo): same short channels');
c = SD; c.SrcPos = c.SrcPos / 1000; c.DetPos = c.DetPos / 1000; c.SpatialUnit = 'm';
fail = fail + check(probeUnitScale(c) == 1000 && isequal(findShortChannels_(c), findShortChannels_(SD)), 'positions in m (allowed by SNIRF): same short channels');
c = rmfield(SD, 'SpatialUnit'); c.SrcPos = c.SrcPos / 10; c.DetPos = c.DetPos / 10;
[sc, u] = probeUnitScale(c);
fail = fail + check(sc == 10 && strcmp(u, 'cm'), 'no SpatialUnit: unit inferred from channel lengths');
c = SD; c.SpatialUnit = 'cm'; warning('off', 'probeUnitScale:unitMismatch'); [sc, ~, note] = probeUnitScale(c); warning('on', 'probeUnitScale:unitMismatch');
fail = fail + check(sc == 1 && contains(note, 'only makes sense in mm'), 'wrong SpatialUnit (says cm, positions in mm): corrected, with a note');

% ---- short detectors listed in a NIRScout .hdr ----
h = fullfile(tmp, 'hdr1'); mkdir(h); writeText(fullfile(h, 'x.hdr'), sprintf('[ImagingParameters]\nShortBundles=1\nShortDetIndex="17"\n'));
fail = fail + check(isequal(readHdrShortDetectors(h), 17), '.hdr ShortDetIndex="17" -> detector 17 is short');
h = fullfile(tmp, 'hdr0'); mkdir(h); writeText(fullfile(h, 'x.hdr'), sprintf('[ImagingParameters]\nShortBundles=0\nShortDetIndex=""\n'));
fail = fail + check(isempty(readHdrShortDetectors(h)), '.hdr ShortBundles=0 -> no short detectors');
L = probe(30, 30); L.ShortDetIndex = 9;      % no channel is short by distance, but detector 9 is listed
fail = fail + check(isequal(findShortChannels_(L), 9), 'listed short detector counts as short even at 30 mm');

% ---- ssr.doSSR = 'auto' ----
[d, t] = synthData(probe(30, 30));
[~, ~, i1] = fNIRSFilterPipeline(d, probe(30, 30), 5, 'wavelet', [], t, struct('doSSR', 'auto'));
fail = fail + check(~i1.didSSR && strcmp(i1.method, 'ssr_skipped_no_short_channels'), 'auto + probe without short channels: skipped and recorded, no error');
[d2, t2] = synthData(probe(30, 8));
[~, ~, i2] = fNIRSFilterPipeline(d2, probe(30, 8), 5, 'wavelet', [], t2, struct('doSSR', 'auto'));
fail = fail + check(i2.didSSR, 'auto + probe with short channels: SSR runs');
ok = false; try, fNIRSFilterPipeline(d, probe(30, 30), 5, 'wavelet', [], t, struct('doSSR', true)); catch, ok = true; end
fail = fail + check(ok, 'doSSR = true + no short channels: stops with an error');
P = pipelineParams('', struct('ssr', struct('doSSR', 'auto')));
ok = false; try, pipelineParams('', struct('ssr', struct('doSSR', 'maybe'))); catch e, ok = strcmp(e.identifier, 'pipelineParams:badSSR'); end
fail = fail + check(strcmp(P.ssr.doSSR, 'auto') && ok, 'parameter set accepts ssr.doSSR "auto" and rejects other text');

% ---- accelerometer trimming keeps samples x 4 x 3 ----
aux = randn(100, 4, 3); s = zeros(100, 1); s(20) = 1;
[~, ~, ~, a2] = trimData(2, randn(100, 4), s, (0:99)'/5, [], 5, 2, aux, 1, [1; 1; 1; 1]);
fail = fail + check(isequal(size(a2), [81 4 3]) && isequal(a2, aux(20:end, :, :)), 'trimming keeps the accelerometer layout (samples x 4 x 3)');

% ---- folders without a prefix ----
n = fullfile(tmp, 'noprefix'); mkdir(fullfile(n, 'alice', 'rest')); mkdir(fullfile(n, 'bob', 'rest'));
[dd, tt] = synthData(probe(30, 8)); SDs = probe(30, 8); %#ok<ASGLU>
for who = {'alice', 'bob'}, d = dd; t = tt; s = zeros(numel(t), 1); aux = zeros(numel(t), 1); SD = SDs; save(fullfile(n, who{1}, 'rest', 'rec.nirs'), 'd', 's', 't', 'SD', 'aux', '-mat'); end
o = preprocessStudy(struct('rawdir', n, 'dataprefix', '', 'subjectsPerGroup', 1, 'scansPerSubject', 1, 'device', 2, 'motionCorr', 'none'));
fail = fail + check(height(o.scans) == 2 && all(strcmp(o.scans.status, 'processed')), 'dataprefix '''' processes every folder (no prefix needed)');

% ---- .snirf written in row-major order (C/C++/Python writers): h5read returns every array transposed ----
tmpd = tempname; mkdir(tmpd); delTmp = onCleanup(@() rmdir(tmpd, 's'));
f = fullfile(tmpd, 'rowmajor.snirf'); fs = 5; n = 400; nCh = 3;                % 3 channels = 3 rows: the hardest case for orientation
on = [10 20 30 40 50]'; writeSnirf(f, n, fs, nCh, struct('stim', [on, 5 * ones(5, 1), ones(5, 1)]', 'rowMajor', true, 'timeStartStep', false, 'extraSource', true));
[d, sr, t, SDs, ~, trig] = snirfExtract(f);
fail = fail + check(height(trig) == 5 && isequal(trig.Onset, on) && size(d, 1) == n && abs(sr - fs) < 1e-9 && isequal(size(SDs.SrcPos), [4 3]) && isequal(size(SDs.DetPos), [3 3]), ...
    'row-major .snirf: 5 triggers of one code (was read as 3 with wrong onsets), samples x channels, positions (3 x 4 stored, with a 4th source no channel uses) read as optodes x xyz');
f2 = fullfile(tmpd, 'startstep.snirf'); writeSnirf(f2, n, fs, 40, struct('stim', [on(1:3), [1;1;1], [2;2;2]], 'rowMajor', false, 'timeStartStep', true, 'extraSource', false));
[d2, sr2, t2, ~, ~, trig2] = snirfExtract(f2);
fail = fail + check(isequal(size(d2), [n 80]) && numel(t2) == n && abs(sr2 - fs) < 1e-9 && height(trig2) == 3 && isequal(trig2.Onset, on(1:3)), ...
    'time stored as [start, step] with samples x channels data (was transposed into garbage); square 3x3 stim array read in time order');
[T2, i2] = readTriggers(tmpd, 3); %#ok<ASGLU>

% ---- all-zero probe positions: no channel counts as short; the quality report agrees with the regression ----
SDz = probe(30, 8); SDz.SrcPos(:) = 0; SDz.DetPos(:) = 0;
fail = fail + check(isempty(findShortChannels(SDz, 15)), 'all-zero probe positions: geometry unknown, so no channel is called short (was: every channel)');
SDh = probe(30, 30); SDh.ShortDetIndex = 2;
fail = fail + check(isequal(findShortChannels(SDh, 15), 2), 'detectors listed as short in the .hdr count as short even at 30 mm (shared by the regression and the quality report)');

if fail == 0, fprintf('ALL FORMAT TESTS PASSED\n'); else, error('%d format test(s) failed', fail); end
end

% short channels exactly as fNIRSFilterPipeline finds them (its local function, reached through a doSSR='auto' run)
function idx = findShortChannels_(SD)
    n = size(SD.MeasList, 1); [d, t] = synthData(SD);
    [~, ~, info] = fNIRSFilterPipeline(d(:, 1:n), SD, 5, 'ssrOnly', [], t, struct('doSSR', 'auto'));
    idx = info.shortIdx;
end

function SD = probe(longMM, shortMM)
    nL = 8; nS = 2; nC = nL + nS;
    SD = struct('Lambda', [760 850], 'SpatialUnit', 'mm', 'nSrcs', nC, 'nDets', nC);
    SD.SrcPos = [(1:nC)' * 40, zeros(nC, 2)];
    SD.DetPos = SD.SrcPos + [[longMM * ones(nL, 1); shortMM * ones(nS, 1)], zeros(nC, 2)];
    ch = (1:nC)'; SD.MeasList = [[ch ch ones(nC, 2)]; [ch ch ones(nC, 1) 2 * ones(nC, 1)]];
    SD.MeasListAct = ones(2 * nC, 1); SD.MeasListVis = SD.MeasListAct;
end

function [d, t] = synthData(SD)
    n = 1500; t = (0:n-1)' / 5; rng(3); m = size(SD.MeasList, 1);
    shared = filter(1, [1 -0.99], randn(n, 1)); shared = shared / std(shared);
    d = 1000 * exp(-(0.02 * randn(n, m) + 0.05 * shared * ones(1, m)));
end

% mean of the native samples falling in each optical sample's interval, from cumulative sums (a different computation from auxToGrid)
% Minimal .snirf. rowMajor = true writes every array transposed, as a C/C++/Python writer's file looks to h5read.
function writeSnirf(f, n, fs, nCh, o)
    Y = 1000 + rand(n, 2 * nCh);
    if o.timeStartStep, tt = [0; 1 / fs]; else, tt = (0:n-1)' / fs; end
    put(f, '/nirs/data1/time', tt);
    if o.rowMajor, put(f, '/nirs/data1/dataTimeSeries', Y'); else, put(f, '/nirs/data1/dataTimeSeries', Y); end
    for k = 1:2 * nCh
        g = sprintf('/nirs/data1/measurementList%d/', k); c = mod(k - 1, nCh) + 1;
        put(f, [g 'sourceIndex'], c); put(f, [g 'detectorIndex'], c); put(f, [g 'wavelengthIndex'], 1 + (k > nCh)); put(f, [g 'dataType'], 1); put(f, [g 'dataTypeIndex'], 1);
    end
    put(f, '/nirs/probe/wavelengths', [760; 850]);
    nS = nCh + o.extraSource; src = [(1:nS)' * 40, zeros(nS, 2)]; det = [(1:nCh)' * 40 + 30, zeros(nCh, 2)];
    if o.rowMajor, src = src'; det = det'; end
    put(f, '/nirs/probe/sourcePos3D', src); put(f, '/nirs/probe/detectorPos3D', det);
    h5create(f, '/nirs/stim1/name', [1 1], 'Datatype', 'string'); h5write(f, '/nirs/stim1/name', "1");
    h5create(f, '/nirs/metaDataTags/LengthUnit', [1 1], 'Datatype', 'string'); h5write(f, '/nirs/metaDataTags/LengthUnit', "mm");
    put(f, '/nirs/stim1/data', o.stim);
end
function put(f, p, x), h5create(f, p, size(x)); h5write(f, p, x); end

function writeText(f, txt), fid = fopen(f, 'w'); fwrite(fid, txt); fclose(fid); end
function f = check(cond, msg), f = ~cond; if cond, r = 'PASS'; else, r = 'FAIL'; end; fprintf('  [%s] %s\n', r, msg); end

% preprocessScan: steps 1-5 for ONE scan, the same for every study design. Called by preprocessStudy.
%
%   status = preprocessScan(scanfolder, outpath, saveName, cfg, P, sInfo)
%
%   scanfolder : folder with the raw files of one scan, or (BIDS layout) the scan's own file (*_nirs.snirf / *_nirs.nirs)
%   outpath    : output folder. Folder layout: created on success; if it already exists the scan is skipped, so a stopped run can be
%                restarted. BIDS layout (cfg.bidsOutput): the folder is shared by a subject's scans; the scan is skipped if its
%                desc-preprocessed file exists.
%   saveName   : output file stem, e.g. 'IPC_101_rest' -> IPC_101_rest_preprocessed.mat; BIDS: 'sub-01_task-rest' ->
%                sub-01_task-rest_desc-preprocessed_nirs.mat (also desc-nonoisych)
%   cfg        : device (0 / [] = detect from the files), numaux, motionCorr ([] = parameter set), trim, trimTimes, rawdir, bidsOutput,
%                triggerList (optional; corrected triggers from triggerReport, loaded by preprocessStudy)
%   P          : parameter set from pipelineParams (saved with every output as pipelineParamsUsed)
%   sInfo      : [group or subject index; subject index in group; scan index; number of scans], used to look up trimTimes
%   status     : 'processed' | 'exists' | 'no data'
function status = preprocessScan(scanfolder, outpath, saveName, cfg, P, sInfo)
    bids = isfield(cfg, 'bidsOutput') && cfg.bidsOutput;
    overwrite = isfield(cfg, 'overwrite') && cfg.overwrite;
    if bids
        outName = @(desc) fullfile(outpath, [saveName '_desc-' desc '_nirs.mat']);
        mniName = fullfile(outpath, [saveName '_desc-mni_channels.csv']);
        if isfile(outName('preprocessed')) && ~overwrite, status = 'exists'; return; end
    else
        outName = @(desc) fullfile(outpath, [saveName legacySuffix(desc) '.mat']);
        mniName = fullfile(outpath, 'channel_mnicoords.csv');
        if isfile(outName('preprocessed')) && ~overwrite, status = 'exists'; return; end   % the output file, not just the folder
    end
    srcFile = '';
    if isfile(scanfolder), srcFile = scanfolder; scanfolder = fileparts(srcFile); end   % BIDS: one file per scan
    src = scanfolder; if ~isempty(srcFile), src = srcFile; end
    device = cfg.device;
    if isempty(device) || device == 0, device = detectDevice(scanfolder, srcFile); end
    scdir = dir(scanfolder); scdir = scdir(~startsWith({scdir.name}, '.'));
    if isempty(scdir) || device == 0 || (device == 2 && isempty(srcFile) && isempty(dataFiles(fullfile(scanfolder, '*.nirs'))))
        status = 'no data'; return;                      % nothing is written, so the scan is checked again on the next run
    end
    pipelineParamsUsed = P;

    % 1) extract data values
    pp = dataFiles(fullfile(scanfolder, '*_probeInfo.mat'));
    if isempty(pp) && device == 1
        error('preprocessScan:noProbeInfo', 'Scan %s does not contain a probeInfo object', scanfolder);
    elseif isempty(pp)
        coords = [];
    else
        load(fullfile(pp(1).folder, pp(1).name), 'probeInfo');
        coords = probeInfo.probes.coords_c3;
    end

    if device == 1
        [d, ~, samprate, wavelengths, s, nirxCodes] = extractNIRxData(scanfolder);
        if ~isempty(nirxCodes), sLabels = "code " + string(nirxCodes); sCodes = nirxCodes; end
        if probeInfo.probes.nChannel0 ~= size(d, 2)/2
            error('preprocessScan:channelCount', 'number of data channels in hdr file does not match number of channels in probeInfo file (%s)', scanfolder);
        end
        [SD, aux, t] = getMiscNirsVars(d, samprate, wavelengths, probeInfo);
        shortDet = readHdrShortDetectors(scanfolder);           % NIRScout short bundles listed in the .hdr
        if ~isempty(shortDet), SD.ShortDetIndex = shortDet; end
    elseif device == 2
        [d, samprate, s, SD, aux, t] = extractTechEnData(src);
    elseif device == 3
        % read directly (no Homer3); every trigger is kept: one column of s per trigger name, marked at the nearest sample
        % (fNIRSpreProcessing kept only the first trigger, and only if its onset fell exactly on a sample time)
        [d, samprate, t, SD, aux, trigInfo, nativeAux] = snirfExtract(src);
        s = triggersToS(trigInfo, t);
        sLabels = string(unique(trigInfo.Condition, 'stable'))'; if isempty(sLabels), sLabels = "none"; end
        sCodes = str2double(sLabels);                                      % Aurora stim names are the trigger values
    else
        error('preprocessScan:device', 'Unknown device value: %d', device);
    end

    % channel positions (MNI coordinates), optional
    mni_ch_table = [];
    try
        if isfield(SD, 'SrcPos') && all(SD.SrcPos(:) == 0) && isempty(pp) && isfile(fullfile(cfg.rawdir, 'SD_fix.mat'))
            load(fullfile(cfg.rawdir, 'SD_fix.mat'), 'SD');
            mni_ch_table = getMNIcoords(fullfile(cfg.rawdir, 'digpts.txt'), SD);
        elseif isfield(SD, 'SrcPos') && all(SD.SrcPos(:) == 0) && ~isempty(pp)
            [SD, ~, ~] = getMiscNirsVars(d, samprate, SD.Lambda, probeInfo);
            digloc = dataFiles(fullfile(scanfolder, '*digpts.txt'));
            mni_ch_table = getMNIcoords(fullfile(digloc(1).folder, digloc(1).name), SD);
        else
            digloc = dataFiles(fullfile(scanfolder, '*digpts.txt'));
            if ~isempty(digloc) && device > 1
                mni_ch_table = getMNIcoords(fullfile(digloc(1).folder, digloc(1).name), SD);
            end
        end
    catch
        mni_ch_table = [];   % dig points / SD info not usable: no MNI table
    end

    % corrected triggers (triggerReport's triggers.csv) replace the file triggers, so s matches segments.csv
    if ~exist('sLabels', 'var'), sLabels = "s column " + string(1:size(s, 2)); sCodes = nan(1, size(s, 2)); end
    [s, sLabels, sCodes, triggerSource] = applyTriggerList(s, sLabels, sCodes, t, cfg, saveName);

    % 2) trim (trim 1 = none; 2/3 = first/last trigger; 4/5 = trimTimes(group or subject, scan, subject in group))
    tBefore = t;
    auxDevice = device; if auxDevice == 3, auxDevice = 2; end      % snirfExtract returns aux in the .nirs layout
    [d, s, t, aux] = trimData(cfg.trim, d, s, t, cfg.trimTimes, samprate, auxDevice, aux, max(cfg.numaux, double(~isempty(aux) && any(aux(:) ~= 0))), sInfo);
    trimShift = tBefore(numel(tBefore) - numel(t) + 1) - t(1);  % maps the file's clock (native accelerometer times) to the output's t; 0 without trimming
    % (trimming resets t to start at 0; until 2026-11-01 this subtracted tBefore(1), which misaligned the accelerometers when a file's clock did not start at 0)

    minDur = 1 / P.bandpass.hz(1);       % shorter than one cycle of the high-pass cutoff: the filter cannot do its job
    if numel(t) / samprate < minDur
        error('preprocessScan:tooShort', 'Recording too short: %.0f s (%d samples) after any trimming; the %g Hz high-pass filter needs at least %.0f s (one cycle).', numel(t) / samprate, numel(t), P.bandpass.hz(1), minDur);
    end

    % 3) noisy channels (saturation and QCoD screen)
    QCoDthresh = qcodThreshold(P, samprate);
    dRaw = d;   % kept for the quality report (NaN fractions before inpainting)
    [d, channelmask] = removeBadChannels(d, samprate, P);
    SD.MeasListAct = [channelmask'; channelmask'];
    SD.MeasListVis = SD.MeasListAct;

    % 4) motion correction, bandpass, SSR, Hb conversion (all settings from the parameter set)
    motionCorr = cfg.motionCorr;
    if isempty(motionCorr), motionCorr = P.motionCorrection.method; end
    if ischar(motionCorr) || isstring(motionCorr), pipelineParamsUsed.motionCorrection.method = char(motionCorr); end   % the saved settings name the method that ran (before 2026-12-21 they kept the parameter set's method when the run chose another)
    % Prefer the NATIVE-rate accelerometer/gyroscope channels of a SNIRF file next to the .nirs file; the .nirs copy is resampled to the
    % optical rate and loses brief movements. Falls back to the resampled copy if there is no SNIRF or no aux.
    auxForPipeline = aux;
    try
        sf = dataFiles(fullfile(scanfolder, '*.snirf'));
        if ~isempty(srcFile)                                      % BIDS: only the .snirf of this same scan
            [~, stem] = fileparts(srcFile); sf = dataFiles(fullfile(scanfolder, [stem '.snirf']));
        end
        if device == 2 && ~isempty(sf)
            nativeAux = loadSnirfAux(fullfile(sf(1).folder, sf(1).name));
        end
        if exist('nativeAux', 'var') && ~isempty(nativeAux.ch)
            for k = 1:numel(nativeAux.ch), nativeAux.ch(k).t = nativeAux.ch(k).t - trimShift; end   % same time origin as the trimmed optical data
            auxForPipeline = nativeAux;
        end
    catch
    end
    pipeOpts = struct('aux', auxForPipeline, 'bandpassHz', P.bandpass.hz, 'params', P);
    if isfield(cfg, 'useAux') && ~isempty(cfg.useAux), pipeOpts.useAux = logical(cfg.useAux); end   % false = no accelerometer regression (comparison runs)
    [dconverted, dnormed, ssrInfo, auxInfo] = fNIRSFilterPipeline(d, SD, samprate, motionCorr, coords, t, P.ssr, pipeOpts);

    % motion windows flagged for quality control and sensitivity analyses; nothing is corrected here
    try
        motionFlags = flagMotionWindows(d, SD, samprate, struct('params', P));
    catch mfME
        motionFlags = struct('error', mfME.message);
    end

    % 5) The former final check for "uncertain" channels (qualityAssessment) was removed on 2026-12-02: it removed no channels
    % beyond the noisy-channel screen in my conversation data and has no published precedent.

    % output
    if ~exist(outpath, 'dir'), mkdir(outpath); end
    try
        qcReport = fnirsQualityReport(d, SD, samprate, struct('dRaw', dRaw, 'channelmask', channelmask, ...
            'ssrInfo', ssrInfo, 'auxInfo', auxInfo, 'aux', aux, 'qcodThresh', QCoDthresh, 'params', P, ...
            'shortThreshMM', P.ssr.shortThreshMM, 'motionFlags', motionFlags, 'scanName', saveName, 'outdir', outpath));
    catch qcME
        qcReport = struct('error', qcME.message);
        warning('Quality report failed for %s: %s', saveName, qcME.message);
    end

    numchannels = size(dconverted, 3);
    oxy      = reshape(dconverted(:, 1, :), [], numchannels);
    deoxy    = reshape(dconverted(:, 2, :), [], numchannels);
    totaloxy = reshape(dconverted(:, 3, :), [], numchannels);
    z_oxy      = reshape(dnormed(:, 1, :), [], numchannels);
    z_deoxy    = reshape(dnormed(:, 2, :), [], numchannels);
    z_totaloxy = reshape(dnormed(:, 3, :), [], numchannels);
    vars = {'oxy', 'deoxy', 'totaloxy', 'z_oxy', 'z_deoxy', 'z_totaloxy', ...
            's', 'samprate', 't', 'SD', 'aux', 'ssrInfo', 'auxInfo', 'qcReport', 'motionFlags', 'pipelineParamsUsed', 'events', 'triggerSource', 'triggerColumns'};
    triggerColumns = table(sCodes(:), sLabels(:), 'VariableNames', {'code', 'label'});   % what each column of s is (code NaN = no number)
    events = eventsTable(s, sLabels, sCodes, t);   % one row per trigger in s, onset in s from the first sample of these outputs
    save(outName('preprocessed'), vars{:});

    % remove noisy channels
    oxy(:, ~channelmask) = NaN;   deoxy(:, ~channelmask) = NaN;   totaloxy(:, ~channelmask) = NaN;
    z_oxy(:, ~channelmask) = NaN; z_deoxy(:, ~channelmask) = NaN; z_totaloxy(:, ~channelmask) = NaN;
    save(outName('nonoisych'), vars{:});

    if bids, evName = fullfile(outpath, [saveName '_desc-preprocessed_events.tsv']); else, evName = fullfile(outpath, [saveName '_events.tsv']); end
    writetable(events(:, {'onset', 'duration', 'trial_type', 'value'}), evName, 'FileType', 'text', 'Delimiter', '\t');   % BIDS events file

    if ~isempty(mni_ch_table)
        try
            writetable(mni_ch_table, mniName, 'Delimiter', ',');
        catch
        end
    end
    status = 'processed';
end

% Replaces s with the corrected triggers for this scan when preprocessStudy loaded triggerReport's triggers.csv. One column per trigger
% code (or per text label, for .snirf stim names that are not numbers), in code order; each trigger is marked at the sample nearest its
% onset (onset_s is measured from the recording start). Scans the trigger check did not cover keep their file triggers.
function [s, labels, codes, src] = applyTriggerList(s, labels, codes, t, cfg, saveName)
    src = "raw files";
    if ~isfield(cfg, 'triggerList') || isempty(cfg.triggerList), return, end
    L = cfg.triggerList;
    if ~any(L.checked == string(saveName))
        warning('preprocessScan:notInTriggerReport', '%s is not in %s; its triggers come from the raw files. Run triggerReport again to check it.', saveName, L.file);
        src = "raw files (scan not in the trigger report)"; return
    end
    T = L.triggers(L.triggers.scan_id == string(saveName), :);
    src = "corrected list: " + string(L.file);
    if isempty(T), s = zeros(numel(t), 1); labels = "none"; codes = NaN; return, end
    key = string(T.code); txt = isnan(T.code); key(txt) = T.label(txt);
    [~, ord] = sortrows(table(txt, T.code, key)); keys = unique(key(ord), 'stable');
    s = zeros(numel(t), numel(keys)); labels = keys'; codes = str2double(keys)';
    t0 = t(:) - t(1);
    step = median(diff(t0));
    for k = 1:height(T)
        if T.onset_s(k) < -step || T.onset_s(k) > t0(end) + step    % outside this recording: not placed on the first or last sample
            warning('preprocessScan:triggerOutOfRange', '%s: trigger at %g s is outside the recording (0-%g s) and was skipped', saveName, T.onset_s(k), t0(end));
            continue
        end
        [~, idx] = min(abs(t0 - T.onset_s(k)));
        c = find(keys == key(k)); s(idx, c) = 1;
        if ~startsWith(T.label(k), "manual") && strlength(T.label(k)) > 0 && labels(c) == key(k) && ~txt(k), labels(c) = T.label(k); end
    end
    for c = 1:numel(keys), if ~isnan(codes(c)) && labels(c) == keys(c), labels(c) = "code " + keys(c); end, end
end

% One row per trigger in s (BIDS events columns): onset (s from the first sample of the output), duration 0, trial_type (the column's
% label), value (the trigger code when the column is a numeric code, otherwise the column number).
function E = eventsTable(s, labels, codes, t)
    [r, c] = find(s ~= 0);
    [r, o] = sort(r); c = c(o);
    codes = codes(:); val = codes(c); val(isnan(val)) = c(isnan(val));
    t = t(:); labels = labels(:);
    E = table(t(r) - t(1), zeros(numel(r), 1), labels(c), val(:), 'VariableNames', {'onset', 'duration', 'trial_type', 'value'});
    if isempty(r), E = table(zeros(0, 1), zeros(0, 1), strings(0, 1), zeros(0, 1), 'VariableNames', {'onset', 'duration', 'trial_type', 'value'}); end
end

% fNIRSpreProcessing output names: _preprocessed, _preprocessed_nonoisych (its third output, _preprocessed_nouncertainch, was dropped 2026-12-02)
function sfx = legacySuffix(desc)
    if strcmp(desc, 'preprocessed'), sfx = '_preprocessed'; else, sfx = ['_preprocessed_' desc]; end
end

% Device from the files present: a .nirs file -> 2 (and a .snirf next to it supplies full-rate accelerometers), a .snirf file -> 3,
% NIRScout / NIRSport1 raw files (.hdr + .wl1) -> 1; 0 if none of these.
function device = detectDevice(folder, srcFile)
    device = 0;
    if ~isempty(srcFile)
        [~, ~, ext] = fileparts(srcFile);
        if strcmpi(ext, '.nirs'), device = 2; elseif strcmpi(ext, '.snirf'), device = 3; end
        return
    end
    if ~isempty(dataFiles(fullfile(folder, '*.nirs'))), device = 2;
    elseif ~isempty(dataFiles(fullfile(folder, '*.snirf'))), device = 3;
    elseif ~isempty(dataFiles(fullfile(folder, '*.hdr'))) && ~isempty(dataFiles(fullfile(folder, '*.wl1'))), device = 1;
    end
end

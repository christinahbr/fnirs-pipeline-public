% rep = fnirsQualityReport(d, SD, fs, opts)
%
% Per-scan quality report covering LONG channels, SHORT channels and the accelerometer/gyroscope (aux) data.
%
% INPUT
%   d    : raw intensity as passed to fNIRSFilterPipeline (after bad-channel handling), T x 2N
%   SD   : Homer SD struct (MeasList, SrcPos, DetPos, SpatialUnit, MeasListAct)
%   fs   : optical sampling rate (Hz)
%   opts : optional struct
%     .dRaw          intensity before removeBadChannels (NaN fractions are taken from this)
%     .channelmask   1 x N mask from removeBadChannels (0 = flagged bad)
%     .ssrInfo, .auxInfo   structs returned by fNIRSFilterPipeline
%     .aux           T x 4 x 3 (accel1, gyro1, accel2, gyro2 x xyz) or empty
%     .params (pipelineParams; all defaults below come from it)   .shortThreshMM   .qcodThresh   .sciThresh   .motionZ
%     .motionFlags   struct from flagMotionWindows (adds motion_flag_frac per channel and to the summary)
%     .motionZ       (default 5) motion threshold, in robust z per live aux slice (relative to the scan's own baseline)
%     .scanName, .outdir   if outdir is given, three CSV files are written
% OUTPUT  rep.channels (table, one row per channel), rep.aux (table, one row per aux channel),
%         rep.motion (struct), rep.summary (one-row table)
%
% Metrics: QCoD per wavelength (same measure removeBadChannels uses); scalp coupling index (SCI: correlation of
% the two wavelengths in the 0.5-2.4 Hz cardiac band; Pollonini 2014 - low SCI = poor optode contact);
% NaN fraction; mean intensity; for short channels, how many long channels used them as SSR reference.
function rep = fnirsQualityReport(d, SD, fs, opts)
    if nargin < 4 || isempty(opts), opts = struct(); end
    get = @(f, def) getfield_default(opts, f, def);
    if isfield(opts, 'params'), P = opts.params; else, P = pipelineParams(); end     % thresholds come from the parameter set, not from this file
    shortThr = get('shortThreshMM', P.ssr.shortThreshMM); qcodThr = get('qcodThresh', qcodThreshold(P, fs)); sciThr = get('sciThresh', P.qc.sciThresh);
    dRaw = get('dRaw', d); mask = get('channelmask', []); ssrInfo = get('ssrInfo', []); auxInfo = get('auxInfo', []);
    aux = get('aux', []); scan = get('scanName', ''); outdir = get('outdir', '');

    N = size(d, 2) / 2;
    link = SD.MeasList(SD.MeasList(:,4) == 1, 1:2);
    dist = arrayfun(@(i) norm(SD.SrcPos(link(i,1),:) - SD.DetPos(link(i,2),:)), 1:N)' * probeUnitScale(SD);   % mm (mm / cm / m)
    isShort = false(N, 1); isShort(findShortChannels(SD, shortThr)) = true;   % same rule as the short-channel regression
    act = true(N,1); if isfield(SD,'MeasListAct') && numel(SD.MeasListAct) == size(SD.MeasList,1)
        act = SD.MeasListAct(1:N) ~= 0 & SD.MeasListAct(N+1:2*N) ~= 0; end
    flagged = false(N,1); if ~isempty(mask) && numel(mask) == N, flagged = mask(:) == 0; end

    qc1 = nan(N,1); qc2 = nan(N,1); sci = nan(N,1);
    cb = P.qc.cardiacBandHz; Wn = min(cb(2), P.nyquistFraction*fs/2); [bb, aa] = butter(P.qc.cardiacFilterOrder, [cb(1) Wn] / (fs/2));
    for c = 1:N
        x1 = d(:,c); x2 = d(:,c+N);
        if any(isnan(x1)) || any(isnan(x2)), continue, end
        qc1(c) = qcod(x1, fs); qc2(c) = qcod(x2, fs);
        y1 = filtfilt(bb, aa, x1 - mean(x1)); y2 = filtfilt(bb, aa, x2 - mean(x2));
        if std(y1) > 0 && std(y2) > 0, r = corrcoef(y1, y2); sci(c) = r(1,2); end
    end
    nanFrac = max(mean(isnan(dRaw(:,1:N)),1), mean(isnan(dRaw(:,N+1:2*N)),1))';
    ssrRole = repmat({''}, N, 1);
    if isstruct(ssrInfo) && isfield(ssrInfo,'refShort') && ~isempty(ssrInfo.refShort)
        for c = find(isShort)'
            n = sum(ssrInfo.refShort == c); excl = isfield(ssrInfo,'shortExcluded') && any(ssrInfo.shortExcluded == c);
            if excl, ssrRole{c} = 'excluded (inactive)'; elseif n > 0, ssrRole{c} = sprintf('reference for %d long channels', n); elseif isfield(ssrInfo,'regressor') && any(strcmp(ssrInfo.regressor, {'mean','pca'})), ssrRole{c} = 'used for all long channels'; else, ssrRole{c} = 'not used'; end
        end
        for c = find(~isShort)'
            if c <= numel(ssrInfo.refShort) && ~isnan(ssrInfo.refShort(c))
                ssrRole{c} = sprintf('uses short ch %d', ssrInfo.refShort(c));
                if isfield(ssrInfo,'refDistMM') && c <= numel(ssrInfo.refDistMM) && isfinite(ssrInfo.refDistMM(c)), ssrRole{c} = sprintf('%s (%.0f mm)', ssrRole{c}, ssrInfo.refDistMM(c)); end
            elseif isfield(ssrInfo,'regressor') && any(strcmp(ssrInfo.regressor, {'mean','pca'})) && ~any(ssrInfo.shortIdx == c)
                ssrRole{c} = sprintf('uses the %s of %d short channels', strrep(strrep(ssrInfo.regressor, 'pca', 'principal components'), 'mean', 'average'), numel(ssrInfo.shortUsed));
            elseif isfield(ssrInfo,'skippedLong') && any(ssrInfo.skippedLong == c)
                ssrRole{c} = sprintf('uncorrected (nearest short ch %d unusable)', ssrInfo.nearestShort(c));
            end
        end
    end
    typ = repmat({'long'}, N, 1); typ(isShort) = {'short'};
    mflag = nan(N,1); mf = get('motionFlags', []);
    if isstruct(mf) && isfield(mf,'fracChan') && numel(mf.fracChan) == N, mflag = mf.fracChan(:); end
    qcodPass = qc1 >= qcodThr & qc2 >= qcodThr;
    rep.channels = table((1:N)', link(:,1), link(:,2), dist, typ, qc1, qc2, qcodPass, sci, sci >= sciThr, ...
        mean(d(:,1:N),1,'omitnan')', mean(d(:,N+1:2*N),1,'omitnan')', nanFrac, mflag, act, flagged, ssrRole, ...
        'VariableNames', {'channel','source','detector','dist_mm','type','qcod_wl1','qcod_wl2','qcod_pass','sci','sci_pass', ...
                          'mean_int_wl1','mean_int_wl2','nan_frac','motion_flag_frac','active','flagged_bad','ssr_role'});

    [rep.aux, rep.motion] = auxReport(aux, fs, get('motionZ', P.qc.motionZ), P.qc.suspectFraction);
    rep.motion.aux_regression_used = isstruct(auxInfo) && isfield(auxInfo,'used') && auxInfo.used;
    if isstruct(auxInfo) && isfield(auxInfo,'medianR2'), rep.motion.aux_median_R2 = auxInfo.medianR2; else, rep.motion.aux_median_R2 = NaN; end

    S = struct();
    for g = {'long','short'}
        sel = strcmp(typ, g{1}); k = g{1};
        S.(['n_' k]) = sum(sel); S.(['n_flagged_' k]) = sum(flagged & sel); S.(['n_qcod_fail_' k]) = sum(~qcodPass & sel);
        S.(['median_qcod_' k]) = median(min(qc1(sel), qc2(sel)), 'omitnan'); S.(['median_sci_' k]) = median(sci(sel), 'omitnan');
        S.(['n_sci_fail_' k]) = sum(sci(sel) < sciThr);
        S.(['median_motion_flag_frac_' k]) = median(mflag(sel), 'omitnan');
    end
    if height(rep.aux) == 0
        S.aux_channels_present = 0; S.aux_units_present = 0;
    else
        S.aux_channels_present = sum(strcmp(rep.aux.status, 'ok') | strcmp(rep.aux.status, 'suspect'));
        S.aux_units_present = numel(unique(rep.aux.unit(~strcmp(rep.aux.status,'absent'))));
    end
    S.motion_fraction = rep.motion.fraction_time_in_motion; S.motion_events = rep.motion.n_events;
    S.gyro_speed_p95 = rep.motion.gyro_speed_p95; S.gyro_speed_p99 = rep.motion.gyro_speed_p99;
    S.aux_regression_used = rep.motion.aux_regression_used; S.aux_median_R2 = rep.motion.aux_median_R2;
    rep.summary = struct2table(S); rep.summary.scan = {scan}; rep.summary = movevars(rep.summary, 'scan', 'Before', 1);

    if ~isempty(outdir)
        if ~exist(outdir, 'dir'), mkdir(outdir); end
        writetable(rep.channels, fullfile(outdir, [scan '_qc_channels.csv']));
        writetable(rep.aux,      fullfile(outdir, [scan '_qc_aux.csv']));
        writetable(rep.summary,  fullfile(outdir, [scan '_qc_summary.csv']));
    end
end

function q = qcod(x, fs)
    [p, ~] = pwelch(x - mean(x), [], [], [], fs);
    k = round(length(p)/4); Q1 = sum(p(1:k)); Q4 = sum(p(3*k+1:end)); q = (Q1 - Q4) / (Q1 + Q4);
end

function [T, M] = auxReport(aux, fs, motionZ, suspectFrac)
    labels = {'accel','gyro','accel','gyro'}; units = [1 1 2 2]; axn = {'x','y','z'};
    rows = {}; E = []; M = struct('fraction_time_in_motion', NaN, 'n_events', NaN, 'longest_event_s', NaN, 'events_per_min', NaN, 'gyro_speed_p95', NaN, 'gyro_speed_p99', NaN, 'note', '');
    if isempty(aux) || ~isnumeric(aux)
        T = cell2table(cell(0,9), 'VariableNames', {'slice','sensor','unit','axis','status','std','nan_frac','clip_frac','range'});
        M.note = 'no aux data'; return
    end
    aux = double(aux); if ndims(aux) < 3, aux = reshape(aux, size(aux,1), size(aux,2), 1); end
    nS = size(aux,2); nA = size(aux,3); live = false(1,nS);
    for s = 1:nS
        for a = 1:nA
            x = aux(:,s,a); nf = mean(isnan(x)); xv = x(~isnan(x)); sd = std(xv);
            if isempty(xv) || all(xv == 0), st = 'absent'; clip = NaN;
            elseif sd == 0, st = 'flat'; clip = NaN;
            else
                clip = max(mean(xv == max(xv)), mean(xv == min(xv)));
                if nf > suspectFrac || clip > suspectFrac, st = 'suspect'; else, st = 'ok'; end
                live(s) = true;
            end
            if s <= 4 && nS == 4, lab = labels{s}; un = units(s); else, lab = sprintf('aux%d', s); un = s; end
            if numel(xv), rg = max(xv) - min(xv); else, rg = NaN; end
            axl = ''; if a <= 3, axl = axn{a}; else, axl = sprintf('%d', a); end
            rows(end+1,:) = {sprintf('%d', s), lab, un, axl, st, sd, nf, clip, rg}; %#ok<AGROW>
        end
    end
    T = cell2table(rows, 'VariableNames', {'slice','sensor','unit','axis','status','std','nan_frac','clip_frac','range'});
    if any(live)
        e = zeros(size(aux,1),1);
        for s = find(live)
            sl = reshape(aux(:,s,:), size(aux,1), []); sl(isnan(sl)) = 0;
            z = [0; sqrt(sum(diff(sl,1,1).^2, 2))]; e = e + (z - median(z)) / max(1.4826*median(abs(z - median(z))), eps);
        end
        mot = e > motionZ * sum(live);
        d = diff([0; mot(:); 0]); st = find(d == 1); en = find(d == -1) - 1;
        M.fraction_time_in_motion = mean(mot); M.n_events = numel(st);
        if ~isempty(st), M.longest_event_s = max(en - st + 1) / fs; else, M.longest_event_s = 0; end
        M.events_per_min = numel(st) / (size(aux,1)/fs/60);
        M.note = sprintf(['motion = summed robust z of aux movement > %g. This is RELATIVE to the quiet baseline of this scan ' ...
                          '(uncalibrated); compare scans using the gyro speed percentiles (physical units, deg/s).'], motionZ*sum(live));
        gs = find(live & ismember(1:nS, [2 4]));          % gyroscope slices in the NIRSport2 layout
        if ~isempty(gs)
            sp = zeros(size(aux,1),1); for s = gs, g = reshape(aux(:,s,:), size(aux,1), []); g(isnan(g)) = 0; sp = max(sp, sqrt(sum(g.^2,2))); end
            M.gyro_speed_p95 = prctile(sp, 95); M.gyro_speed_p99 = prctile(sp, 99);
        end
    else
        M.note = 'no live aux sensors';
    end
end

function v = getfield_default(s, f, d)
    if isfield(s, f) && ~isempty(s.(f)), v = s.(f); else, v = d; end
end

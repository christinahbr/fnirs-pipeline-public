% preprocessStudy: preprocess every scan of a study, for any design (single subjects, dyads, triads, ...; one or several scans).
% Replaces fNIRSpreProcessing's four design scripts (preprocessSoloSingle / SoloMulti / HyperSingle / HyperMulti), which processed
% each scan identically and differed only in how many folder levels they walked through.
%
%   out = preprocessStudy(cfg)
%
% Required cfg fields
%   rawdir            folder that contains all the data folders
%   dataprefix        prefix every group, subject and scan folder starts with (e.g. 'IPC'); '' = no prefix, every folder is used
%                     (except hidden folders and the output folders PreProcessedFiles, trigger_check and derivatives)
%   subjectsPerGroup  1 = single-subject study (no group level); 2 = dyads, 3 = triads, ...
%                     [] = hyperscan with the group size read from the first group (every group must match it)
%   scansPerSubject   number of scans per subject; [] = do not check (subjects may differ)
% Optional cfg fields
%   device            0 (default) = detect from each scan's files; 1 = NIRScout / NIRSport1 (.hdr/.wl1 + probeInfo), 2 = .nirs file,
%                     3 = .snirf (read directly; Homer3 not needed)
%   layout            'auto' (default) = BIDS if rawdir has dataset_description.json or sub-* folders, otherwise folders;
%                     'bids' | 'folders' | 'list' (cfg.scanList)
%   scanList          for any other organization: a CSV file or table with columns group (may be empty for single subjects),
%                     subject, scan, path (scan folder or file; relative to rawdir or absolute). Setting it selects layout 'list'.
%   planOnly          true = only find and check the scans (out.scans), process nothing (used by triggerReport)
%   useAux            true (default) = regress accelerometer/gyroscope motion when the recording has it; false = do not (for comparison)
%   outputDir         where outputs go (default rawdir/PreProcessedFiles, or rawdir/derivatives/fnirs-pipeline for BIDS); use a local
%                     folder to keep outputs out of the data folder or to compare settings side by side
%   overwrite         false (default) = skip scans whose output file exists (a stopped run continues where it left off);
%                     true = redo them
%   groupColumn       BIDS hyperscanning: column of participants.tsv that names each subject's group / dyad (default 'group')
%   numaux            number of auxiliary inputs (default 0; leave it, since accelerometers and gyroscopes are found automatically)
%   motionCorr        method name ('wavelet', 'tpca', 'tddr', 'none', ...; see motionCorrMethod); [] (default) = the parameter set's
%                     motionCorrection.method
%   trim              cut the start of each recording: 1 (default) = none, 2 = start at the first trigger, 3 = start at the last
%                     trigger, 4/5 = start at the frame given in trimTimes
%   trimTimes         start frame (sample number) of each scan, as an array: subject x scan for single subjects,
%                     group x scan x subject for groups; 0 = do not trim that scan
%   compInfo          options for combining all scans into one .mat file after preprocessing, as in fNIRSpreProcessing:
%                     {chanCheck; IDlength; compile; numscans; zdim; ch_reject} (default: no compile; manualPreProc.m explains each)
%   datasetName       path of the study's overrides .json file, or a folder name in settings/ (default '' = defaults only)
%   paramOverrides    struct of further parameter overrides for this run (default none)
%   shortChannels     short-channel regression: 'auto' = use short channels when the probe has them, 'yes' = always (error for a scan that has
%                     none), 'no' = never, '' (default) = the parameter set's ssr.doSSR (default 'auto')
%   ssrVersions       run the whole study once per short-channel regressor and write each version to its own subfolder of the
%                     output folder, e.g. {'nearest','mean','pca'} writes <output>/ssr-nearest, <output>/ssr-mean and <output>/ssr-pca
%                     (default {} = one run with the parameter set's ssr.regressor). Every other setting is the same in each version, so
%                     the versions differ only in how the scalp signal is built. Each version reruns every step, so the run takes that
%                     many times as long. out.versions holds each version's output; the other fields of out are the first version's.
%   folders           names of top-level (group or subject) folders to process (default: all starting with dataprefix)
%   triggers          corrected triggers from triggerReport: 'auto' (default) = use triggers.csv in triggerReport's default output
%                     folder (rawdir/trigger_check, or rawdir/derivatives/trigger-check for BIDS) if it exists; a path to a triggers.csv
%                     (its trigger_report.csv must be next to it); 'none' = use the triggers in the raw files. With corrected triggers,
%                     the trigger matrix s in the outputs matches segments.csv, including manual additions, removals and moves. Scans
%                     the report did not check keep their file triggers, with a warning. Every output also gets an events.tsv listing
%                     the triggers in s.
%   allowCountMismatch  false (default) = stop before processing if any group or subject does not match subjectsPerGroup / scansPerSubject;
%                     true = list the mismatches as a warning and process what is there
%
% BIDS layout (recommended for new studies; NIRS-BIDS, Luke et al. 2025, doi:10.1038/s41597-024-04136-9):
%   rawdir/dataset_description.json, rawdir/participants.tsv (with a group column for hyperscanning)
%   rawdir/sub-<label>/[ses-<label>/]nirs/sub-<label>[_ses-<label>]_task-<label>[_run-<index>]_nirs.snirf   (one file per scan;
%   _nirs.nirs files and _nirs folders holding NIRScout raw files are also accepted). Output: rawdir/derivatives/fnirs-pipeline/
%   sub-<label>/[ses-<label>/]nirs/<same name>_desc-preprocessed_nirs.mat (+ desc-nonoisych).
% Folder layout (as in fNIRSpreProcessing):
%   subjectsPerGroup = 1:  rawdir/SUBJECT/SCAN/raw files     or, with one scan, rawdir/SUBJECT/raw files
%   subjectsPerGroup > 1:  rawdir/GROUP/SUBJECT/SCAN/raw files  or, with one scan, rawdir/GROUP/SUBJECT/raw files
% A subject folder that holds raw files itself (.nirs, .snirf, .hdr, .wl1, .wl2) is one scan; otherwise its prefixed subfolders are its scans.
%
% Output (rawdir/PreProcessedFiles, same names as fNIRSpreProcessing): <name>_preprocessed.mat and _preprocessed_nonoisych.mat
% per scan (the third output, _preprocessed_nouncertainch.mat, was removed on 2026-12-02), where <name> is the scan folder name (hyperscan: GROUP_<scan folder name>); see preprocessScan.
% out.scans is a table of every scan found with its status; out.problems lists count mismatches; out.shortChannels summarizes each
% short channel across scans (also written to short_channel_summary.csv in the output folder). When short-channel regression is on by
% default ("auto") and the montage lists short channels, a notice after the first scan asks the user to confirm the short-channel
% optodes were attached, and a warning at the end flags a study in which most short-channel recordings failed the channel screen.
function out = preprocessStudy(cfg)
    cfg = withDefaults(cfg);
    if ~isempty(cfg.ssrVersions), out = runSsrVersions(cfg); return, end
    if ~isempty(cfg.shortChannels)
        modes = struct('auto', 'auto', 'yes', true, 'no', false);
        sc = lower(char(cfg.shortChannels));
        if ~isfield(modes, sc), error('preprocessStudy:shortChannels', 'shortChannels must be ''auto'', ''yes'', ''no'' or '''''); end
        cfg.paramOverrides.ssr.doSSR = modes.(sc);
    end
    P = pipelineParams(cfg.datasetName, cfg.paramOverrides);
    hyper = isempty(cfg.subjectsPerGroup) || cfg.subjectsPerGroup > 1;

    cfg.bidsOutput = isBids(cfg);
    if ~isempty(cfg.scanList) || strcmpi(cfg.layout, 'list')
        cfg.bidsOutput = false;
        [plan, problems] = planList(cfg, hyper);
    elseif cfg.bidsOutput
        [plan, problems] = planBids(cfg, hyper);
        if cfg.compInfo{1} == '1' || cfg.compInfo{3} == '1'
            error('preprocessStudy:bidsCompile', 'The compile step uses the folder-layout names; with a BIDS dataset, load the derivatives files instead (compile off).');
        end
    else
        [plan, problems] = planScans(cfg, hyper);
    end
    if ~isempty(problems)
        msg = sprintf('The folders do not match the design you specified:\n  %s', strjoin(problems, '\n  '));
        if cfg.allowCountMismatch
            warning('preprocessStudy:countMismatch', '%s\nProcessing what is there (allowCountMismatch = true).', msg);
        else
            error('preprocessStudy:countMismatch', '%s\nFix the folders (0_checkData/checkStudy.m lists every scan), correct subjectsPerGroup / scansPerSubject, or set allowCountMismatch = true.', msg);
        end
    end
    if isempty(plan), error('preprocessStudy:noData', 'No scans found in %s with prefix %s', cfg.rawdir, cfg.dataprefix); end
    if cfg.planOnly, out = struct('scans', plan, 'problems', {problems}, 'params', P, 'bids', cfg.bidsOutput, 'hyper', hyper); return, end

    cfg = loadTriggerList(cfg);
    fprintf('\n\t Preprocessing %d scans (%s) ...\n', height(plan), designName(cfg, hyper));
    Elapsedtime = tic;
    status = cell(height(plan), 1);
    noticeDone = false;                                % short-channel notice: shown once, after the first scan with a quality report
    for r = 1:height(plan)
        fprintf('\t %d/%d  %s\n', r, height(plan), plan.saveName{r});
        sInfo = [plan.topIndex(r); plan.subjIndex(r); plan.scanIndex(r); plan.nScans(r)];
        try
            status{r} = preprocessScan(plan.scanfolder{r}, plan.outpath{r}, plan.saveName{r}, cfg, P, sInfo);
        catch ME                                       % one bad scan does not stop the run; it is listed at the end
            status{r} = ['error: ' ME.message];
            fprintf('\t   ERROR (%s): %s\n', plan.saveName{r}, ME.message);
        end
        if ~noticeDone
            try, noticeDone = shortChannelNotice(fullfile(plan.outpath{r}, [plan.saveName{r} '_qc_channels.csv']), plan.saveName{r}, P); catch, noticeDone = true; end
        end
    end
    plan.status = status;
    st = regexprep(status, '^error:.*', 'error');
    [u, ~, j] = unique(st);
    fprintf('\n\t Done: %s\n', strjoin(arrayfun(@(k) sprintf('%d %s', nnz(j == k), u{k}), 1:numel(u), 'UniformOutput', false), ', '));
    if any(strcmp(st, 'exists')), fprintf('\t (''exists'' = output already there, skipped; set overwrite = true or delete it to redo)\n'); end
    if any(strcmp(st, 'error'))
        fprintf('\t Scans with errors:\n'); fprintf('\t   %s\n', plan.saveName{strcmp(st, 'error')});
    end
    try, shortSummary = shortChannelSummary(plan, outRoot(cfg, cfg.bidsOutput), P); catch, shortSummary = table(); end

    % 6) compile lost channels & data (optional, as in fNIRSpreProcessing)
    compInfo = cfg.compInfo;
    if compInfo{1} == '1' || compInfo{3} == '1'
        preprocdir = fullfile(outRoot(cfg, false));
        currdir = topFolders(cfg);
        hyperscan = hyper;
        dataprefix = cfg.dataprefix;
        IDlength = str2double(compInfo{2});
        numscans = str2double(compInfo{4});
        if isnan(numscans), numscans = cfg.scansPerSubject; end
        [~, ~, snames] = countScans(currdir, dataprefix, hyperscan, numscans, IDlength);
        doCompile = compInfo{3} == '1';
        zdim = str2double(compInfo{5}); if isnan(zdim), zdim = 0; end
        ch_reject = str2double(compInfo{6});
        if ch_reject == 3   % removed on 2026-12-02 with the uncertain-channel check
            error('preprocessStudy:chReject', ['Compile option "which output to compile" = 3 (noisy and uncertain channels removed) is no longer ' ...
                'available: the uncertain-channel check was removed on 2026-12-02. Use 2 (noisy channels removed).']);
        elseif ~ismember(ch_reject, [1 2])
            if doCompile
                error('preprocessStudy:chReject', 'Compile option "which output to compile" must be 1 (all channels) or 2 (noisy removed); got "%s".', compInfo{6});
            end
            ch_reject = 2;   % channel-loss check alone: count the channels missing from the _nonoisych output
        end
        % The channel-loss check works on the compiled data, so the data are compiled in memory for it even when
        % compile is off; the _compile.mat file is saved only when compile is on.
        [deoxy3D, oxy3D] = compileNIRSdata(preprocdir, dataprefix, hyperscan, ch_reject, numscans, zdim, snames);
        if compInfo{1} == '1'
            qualityRep;   % script: adds lost-channel masks to oxy3D/deoxy3D and writes two .csv reports
        end
        if doCompile
            save(fullfile(preprocdir, [dataprefix '_compile.mat']), 'oxy3D', 'deoxy3D');
        end
    end

    fprintf('\n\t Elapsed time: %g seconds\n', toc(Elapsedtime));
    out = struct('scans', plan, 'problems', {problems}, 'params', P, 'shortChannels', shortSummary);
end

function cfg = withDefaults(cfg)
    if ~isfield(cfg, 'dataprefix') || isempty(cfg.dataprefix), cfg.dataprefix = ''; end
    req = {'rawdir', 'dataprefix', 'subjectsPerGroup', 'scansPerSubject'};
    miss = req(~isfield(cfg, req));
    if ~isempty(miss), error('preprocessStudy:missing', 'cfg is missing: %s', strjoin(miss, ', ')); end
    def = struct('numaux', 0, 'motionCorr', [], 'trim', 1, 'trimTimes', [], 'compInfo', {{'0'; '0'; '0'; '0'; '0'; '0'}}, ...
                 'datasetName', '', 'paramOverrides', struct(), 'shortChannels', '', 'folders', {{}}, 'allowCountMismatch', false, ...
                 'device', 0, 'layout', 'auto', 'groupColumn', 'group', 'scanList', [], 'planOnly', false, 'useAux', true, 'outputDir', '', 'overwrite', false, 'triggers', 'auto', 'ssrVersions', {{}});
    f = fieldnames(def);
    for k = 1:numel(f)
        if ~isfield(cfg, f{k}), cfg.(f{k}) = def.(f{k}); end
    end
    cfg.dataprefix = strtrim(char(cfg.dataprefix));
    if isempty(cfg.trim) || cfg.trim == 0, cfg.trim = 1; end
    cfg.compInfo = cellfun(@(x) char(string(x)), cfg.compInfo(:), 'UniformOutput', false);
    cfg.compInfo(cellfun(@(x) isempty(strtrim(x)), cfg.compInfo)) = {'0'};   % a blank answer in the compile pop-up = 0 (it used to stop the run)
    if numel(cfg.compInfo) < 6, cfg.compInfo(end+1:6) = {'0'}; end
end

function d = topFolders(cfg)
    d = prefixedFolders(cfg.rawdir, cfg.dataprefix);
    if ~isempty(cfg.folders)
        names = cellstr(cfg.folders);
        missing = setdiff(names, {d.name});
        if ~isempty(missing), error('preprocessStudy:folderNotFound', 'Not found in %s: %s', cfg.rawdir, strjoin(missing, ', ')); end
        d = d(ismember({d.name}, names));
    end
end

function d = prefixedFolders(parent, prefix)
    d = dir(fullfile(parent, [prefix '*']));
    d = d([d.isdir] & ~startsWith({d.name}, '.') & ~ismember(lower({d.name}), {'preprocessedfiles', 'trigger_check', 'derivatives'}));   % output folders, not data
end

function tf = hasRawFiles(folder)
    f = dir(folder); f = f(~[f.isdir] & ~startsWith({f.name}, '.'));
    [~, ~, ext] = cellfun(@fileparts, {f.name}, 'UniformOutput', false);
    tf = any(ismember(lower(ext), {'.nirs', '.snirf', '.hdr', '.wl1', '.wl2'}));
end

% Every scan to process, with its folders, output names and indices for trimTimes; plus any group/subject count mismatches.
function [plan, problems] = planScans(cfg, hyper)
    top = topFolders(cfg);
    rows = {}; problems = {};
    groupSize = cfg.subjectsPerGroup;
    for i = 1:numel(top)
        if hyper
            group = top(i).name;
            subjects = prefixedFolders(fullfile(cfg.rawdir, group), cfg.dataprefix);
            if isempty(groupSize), groupSize = numel(subjects); end   % read from the first group
            if numel(subjects) ~= groupSize
                problems{end+1} = sprintf('%s has %d subject folders, expected %d', group, numel(subjects), groupSize); %#ok<AGROW>
            end
            subjParent = fullfile(cfg.rawdir, group);
        else
            group = ''; subjects = top(i); subjParent = cfg.rawdir;
        end
        for j = 1:numel(subjects)
            subj = subjects(j).name;
            subjfolder = fullfile(subjParent, subj);
            if hasRawFiles(subjfolder)                                  % raw files directly in the subject folder: one scan
                scans = struct('name', subj, 'folder', subjParent); scanLevel = false;
            else
                scans = prefixedFolders(subjfolder, cfg.dataprefix); scanLevel = true;
            end
            label = strjoin([{group}, {subj}], '/'); if ~hyper, label = subj; end
            if ~isempty(cfg.scansPerSubject) && numel(scans) ~= cfg.scansPerSubject
                problems{end+1} = sprintf('%s has %d scans, expected %d', label, numel(scans), cfg.scansPerSubject); %#ok<AGROW>
            elseif isempty(scans)
                problems{end+1} = sprintf('%s has no scans (empty folder?)', label); %#ok<AGROW>
            end
            for k = 1:numel(scans)
                if scanLevel
                    scanfolder = fullfile(subjfolder, scans(k).name);
                    rel = {group, subj, scans(k).name};
                else
                    scanfolder = subjfolder;
                    rel = {group, subj};
                end
                rel = rel(~cellfun(@isempty, rel));
                saveName = scans(k).name;
                if hyper, saveName = [group '_' saveName]; end
                rows(end+1, :) = {i, j, k, numel(scans), label, scanfolder, fullfile(outRoot(cfg, false), rel{:}), saveName, group}; %#ok<AGROW>
            end
        end
    end
    vn = {'topIndex', 'subjIndex', 'scanIndex', 'nScans', 'subject', 'scanfolder', 'outpath', 'saveName', 'group'};
    if isempty(rows), plan = cell2table(cell(0, 9), 'VariableNames', vn); else, plan = cell2table(rows, 'VariableNames', vn); end
    % Scan folders with the same name in different subject folders (S01/rest and S02/rest, or partners' GROUP/alice/rest and
    % GROUP/bob/rest) would share one output name, which is also the scan's id in the trigger check, so one subject would get the
    % other's triggers. Add the subject folder to those names (fixed 2026-11-01 for hyperscanning, 2026-12-16 for single subjects).
    if ~isempty(plan)
        [~, ~, j] = unique(plan.saveName); dup = accumarray(j, 1) > 1; dup = dup(j);
        for r = find(dup)'
            [~, sub] = fileparts(fileparts(plan.scanfolder{r})); [~, sc] = fileparts(plan.scanfolder{r});
            plan.saveName{r} = [sub '_' sc]; if hyper, plan.saveName{r} = [plan.group{r} '_' plan.saveName{r}]; end
        end
    end
end

% Scans listed in a CSV / table (group, subject, scan, path): for data organized some other way, e.g. GROUP/fNIRS/SCAN/SUBJECT.
function [plan, problems] = planList(cfg, hyper)
    L = cfg.scanList;
    if ischar(L) || isstring(L)                                % read every column as text (group 001 must not become 1)
        opts = detectImportOptions(L, 'Delimiter', ','); opts = setvartype(opts, 'string'); L = readtable(L, opts);
    end
    for v = {'group', 'subject', 'scan', 'path'}
        if ~ismember(v{1}, L.Properties.VariableNames), error('preprocessStudy:scanList', 'scanList needs columns group, subject, scan, path (missing: %s)', v{1}); end
        L.(v{1}) = string(L.(v{1})); L.(v{1})(ismissing(L.(v{1}))) = "";
    end
    if ~hyper, L.group = L.subject; end
    problems = {}; rows = {};
    [groups, ~, gi] = unique(L.group, 'stable'); groupSize = cfg.subjectsPerGroup;
    for g = 1:numel(groups)
        [subs, ~, si] = unique(L.subject(gi == g), 'stable'); Lg = L(gi == g, :);
        if hyper
            if isempty(groupSize), groupSize = numel(subs); end
            if numel(subs) ~= groupSize, problems{end+1} = sprintf('group %s has %d subjects, expected %d', groups(g), numel(subs), groupSize); end %#ok<AGROW>
        end
        for j = 1:numel(subs)
            Ls = Lg(si == j, :);
            if ~isempty(cfg.scansPerSubject) && height(Ls) ~= cfg.scansPerSubject
                problems{end+1} = sprintf('%s has %d scans, expected %d', subs(j), height(Ls), cfg.scansPerSubject); %#ok<AGROW>
            end
            for k = 1:height(Ls)
                pth = char(Ls.path(k)); if ~isAbsolute(pth), pth = fullfile(cfg.rawdir, pth); end
                if ~exist(pth, 'file'), problems{end+1} = sprintf('%s: path not found: %s', Ls.scan(k), pth); end %#ok<AGROW>
                rel = cellstr([groups(g), subs(j), Ls.scan(k)]); if ~hyper, rel = rel(2:3); end
                name = char(Ls.scan(k)); if hyper, name = [char(groups(g)) '_' char(subs(j)) '_' name]; else, name = [char(subs(j)) '_' name]; end
                rows(end+1, :) = {g, j, k, height(Ls), char(subs(j)), pth, fullfile(outRoot(cfg, false), rel{:}), name, char(groups(g))}; %#ok<AGROW>
            end
        end
    end
    vn = {'topIndex', 'subjIndex', 'scanIndex', 'nScans', 'subject', 'scanfolder', 'outpath', 'saveName', 'group'};
    if isempty(rows), plan = cell2table(cell(0, 9), 'VariableNames', vn); else, plan = cell2table(rows, 'VariableNames', vn); end
end

function tf = isAbsolute(p), tf = startsWith(p, filesep) || ~isempty(regexp(p, '^[A-Za-z]:', 'once')); end

% output root: cfg.outputDir if given, else rawdir/PreProcessedFiles (folders, scan list) or rawdir/derivatives/fnirs-pipeline (BIDS)
% Start-of-run notice when short-channel regression is on by default ("auto"): after the first scan with a quality report, list the
% short channels the montage defines and the ones being regressed out, and ask the user to confirm the optodes were attached. A montage
% with short channels records them even when the optodes were never put on. Not shown when the study set ssr.doSSR explicitly (true).
% Returns true once the question is settled (shown, not needed, or no short channels), so it runs only once per run.
function done = shortChannelNotice(qcFile, scanName, P)
    done = false; d = P.ssr.doSSR;
    if ~((ischar(d) || isstring(d)) && strcmpi(d, 'auto')), done = true; return, end
    if ~isfile(qcFile), return, end
    q = readtable(qcFile, 'TextType', 'string');
    if ~all(ismember({'type','channel','active'}, q.Properties.VariableNames)), return, end
    done = true; sh = q(q.type == "short", :);
    if isempty(sh), return, end
    used = sh.channel(sh.active == 1); bar = repmat('=', 1, 100);
    fprintf(['\n\t%s\n\t SHORT-CHANNEL REGRESSION IS ON (ssr.doSSR = "auto", the default)\n' ...
             '\t The montage lists %d short channels: %s.\n' ...
             '\t In the first scan (%s), %d of them passed the channel screen and are regressed out of the long channels%s.\n' ...
             '\t Please confirm that the short-channel optodes were attached to the cap. Selecting a montage with short channels\n' ...
             '\t records them even when the optodes were never put on. If they were not attached, stop the run (Ctrl+C) and set\n' ...
             '\t "ssr": {"doSSR": false} in your study''s overrides file, or choose No for short-channel regression in the pop-up.\n\t %s\n\n'], ...
             bar, height(sh), strjoin(string(sh.channel), ', '), scanName, numel(used), iif(isempty(used), '', [': ' char(strjoin(string(used), ', '))]), bar);
end

% Study-level short-channel check, from each scan's _qc_channels.csv: for every short channel, the share of scans in which it passed
% the channel screen, its median scalp-coupling index (heartbeat) and its median light level relative to the long channels. Writes
% short_channel_summary.csv in the output folder and warns when most short-channel recordings failed: the pattern seen when the montage
% lists short channels whose optodes were not attached (the montage does not match the hardware). Short channels that pass are not
% proof that they were attached.
function T = shortChannelSummary(plan, root, P)
    T = table(); rows = {};
    for r = 1:height(plan)
        f = fullfile(plan.outpath{r}, [plan.saveName{r} '_qc_channels.csv']);
        if ~isfile(f), continue, end
        q = readtable(f, 'TextType', 'string');
        if ~all(ismember({'type','channel','active','sci'}, q.Properties.VariableNames)), continue, end
        sh = q(q.type == "short", :); if isempty(sh), continue, end
        intCols = intersect({'mean_int_wl1','mean_int_wl2'}, q.Properties.VariableNames);
        if isempty(intCols), rel = nan(height(sh), 1);
        else
            lg = mean(q{q.type == "long", intCols}, 2, 'omitnan'); rel = mean(sh{:, intCols}, 2, 'omitnan') / median(lg, 'omitnan');
        end
        rows{end+1} = table(repmat(string(plan.saveName{r}), height(sh), 1), sh.channel, sh.active, sh.sci, rel, ...
            'VariableNames', {'scan','channel','active','sci','rel_intensity'}); %#ok<AGROW>
    end
    if isempty(rows), return, end
    A = vertcat(rows{:});
    [g, ch] = findgroups(A.channel);
    T = table(ch, splitapply(@numel, A.active, g), splitapply(@(x) mean(x, 'omitnan'), A.active, g), ...
        splitapply(@(x) median(x, 'omitnan'), A.sci, g), splitapply(@(x) median(x, 'omitnan'), A.rel_intensity, g), ...
        'VariableNames', {'channel','n_scans','share_passed','median_sci','median_intensity_vs_long'});
    try, if ~exist(root, 'dir'), mkdir(root); end, writetable(T, fullfile(root, 'short_channel_summary.csv')); catch, end
    failShare = 1 - mean(A.active, 'omitnan');
    fprintf('\n\t Short channels: %d of %d short-channel recordings (%.0f%%) failed the channel screen (short_channel_summary.csv).\n', ...
        sum(A.active == 0), height(A), 100 * failShare);
    if failShare > 0.5
        bad = T.channel(T.share_passed < 0.2);
        warning('preprocessStudy:shortChannels', ['Most short-channel recordings failed the channel screen%s. The selected montage may not ' ...
            'match the hardware: it lists short channels, but the short-channel optodes may not have been attached. Check with whoever ' ...
            'collected the data. If they were not attached, set ssr.doSSR to false and rerun (short-channel regression is currently %s). ' ...
            'Passing the channel screen does not confirm that a short channel was attached.'], ...
            iif(~isempty(bad), sprintf(' (channels %s failed in more than 80%% of scans)', strjoin(string(bad), ', ')), ''), ssrState(P));
    end
end
function s = ssrState(P)
    d = P.ssr.doSSR;
    if ischar(d) || isstring(d), s = sprintf('set to "%s"', d); elseif d, s = 'on'; else, s = 'off'; end
end
function out = iif(c, a, b), if c, out = a; else, out = b; end, end

% ssrVersions: one full run per short-channel regressor, each in <output>/ssr-<regressor>. The rest of cfg is unchanged.
function out = runSsrVersions(cfg)
    v = cellstr(string(cfg.ssrVersions)); v = lower(strtrim(v(:)'));
    if numel(unique(v)) < numel(v), error('preprocessStudy:ssrVersions', 'ssrVersions lists a regressor twice: %s', strjoin(v, ', ')); end
    ok = {'nearest', 'correlated', 'mean', 'pca', 'tcca'}; bad = v(~ismember(v, ok));
    if ~isempty(bad), error('preprocessStudy:ssrVersions', 'ssrVersions must name short-channel regressors (%s); got %s', strjoin(ok, ', '), strjoin(bad, ', ')); end
    if strcmpi(char(cfg.shortChannels), 'no'), error('preprocessStudy:ssrVersions', 'ssrVersions needs short-channel regression, but shortChannels is "no"'); end
    if isempty(cfg.shortChannels)
        P0 = pipelineParams(cfg.datasetName, cfg.paramOverrides);
        if islogical(P0.ssr.doSSR) && ~P0.ssr.doSSR, error('preprocessStudy:ssrVersions', 'ssrVersions needs short-channel regression, but the parameter set has ssr.doSSR = false'); end
    end
    root = outRoot(cfg, isBids(cfg)); out = struct('versions', struct());
    for k = 1:numel(v)
        c = cfg; c.ssrVersions = {}; c.outputDir = fullfile(root, ['ssr-' v{k}]); c.paramOverrides.ssr.regressor = v{k};
        fprintf('\n\t ===== Short-channel version %d/%d: %s  ->  %s\n', k, numel(v), v{k}, c.outputDir);
        o = preprocessStudy(c); out.versions.(v{k}) = o;
        if k == 1, f = fieldnames(o); for j = 1:numel(f), out.(f{j}) = o.(f{j}); end, end
    end
    out.ssrVersions = v;
end
function r = outRoot(cfg, bids)
    if ~isempty(cfg.outputDir), r = cfg.outputDir;
    elseif bids, r = fullfile(cfg.rawdir, 'derivatives', 'fnirs-pipeline');
    else, r = fullfile(cfg.rawdir, 'PreProcessedFiles'); end
end

function tf = isBids(cfg)
    switch lower(cfg.layout)
        case 'bids', tf = true;
        case 'folders', tf = false;
        otherwise, tf = isfile(fullfile(cfg.rawdir, 'dataset_description.json')) || ~isempty(dir(fullfile(cfg.rawdir, 'sub-*')));
    end
end

% Every scan of a BIDS dataset: sub-*/[ses-*/]nirs/*_nirs.{snirf,nirs} files and *_nirs folders (NIRScout raw files).
% If a scan exists as both .snirf and .nirs, the .snirf is used (the BIDS raw format; the data are identical, tests/test_formats.m).
function [plan, problems] = planBids(cfg, hyper)
    problems = {};
    subs = dir(fullfile(cfg.rawdir, 'sub-*')); subs = subs([subs.isdir]);
    if ~isempty(cfg.folders), subs = subs(ismember({subs.name}, cellstr(cfg.folders))); end
    names = {subs.name};
    group = names;                                           % single subjects: each subject is its own "group"
    if hyper
        pt = fullfile(cfg.rawdir, 'participants.tsv');
        if ~isfile(pt), error('preprocessStudy:bidsGroups', 'Hyperscanning with BIDS needs participants.tsv with a ''%s'' column naming each subject''s group', cfg.groupColumn); end
        T = readtable(pt, 'FileType', 'text', 'Delimiter', '\t', 'TextType', 'string');
        if ~ismember(cfg.groupColumn, T.Properties.VariableNames), error('preprocessStudy:bidsGroups', 'participants.tsv has no ''%s'' column', cfg.groupColumn); end
        group = cell(size(names));
        for k = 1:numel(names)
            r = find(string(T.participant_id) == names{k}, 1);
            if isempty(r), problems{end+1} = sprintf('%s is not in participants.tsv', names{k}); group{k} = ''; %#ok<AGROW>
            else, group{k} = char(string(T.(cfg.groupColumn)(r))); end
        end
    end
    [groups, ~, gi] = unique(group, 'stable');
    groupSize = cfg.subjectsPerGroup;
    rows = {};
    for g = 1:numel(groups)
        members = find(gi == g);
        if hyper
            if isempty(groupSize), groupSize = numel(members); end
            if numel(members) ~= groupSize
                problems{end+1} = sprintf('group %s has %d subjects, expected %d', groups{g}, numel(members), groupSize); %#ok<AGROW>
            end
        end
        for j = 1:numel(members)
            sname = names{members(j)};
            sessions = dir(fullfile(cfg.rawdir, sname, 'ses-*')); sessions = sessions([sessions.isdir]);
            if isempty(sessions), rel = {{sname}}; else, rel = cellfun(@(x) {sname, x}, {sessions.name}, 'UniformOutput', false); end
            scans = {};
            for r = 1:numel(rel)
                nd = fullfile(cfg.rawdir, rel{r}{:}, 'nirs');
                f = [dir(fullfile(nd, '*_nirs.snirf')); dir(fullfile(nd, '*_nirs.nirs')); dir(fullfile(nd, '*_nirs'))];
                f = f(~startsWith({f.name}, '.'));
                f = f([f.isdir] | endsWith({f.name}, {'.snirf', '.nirs'}));
                stems = regexprep({f.name}, '_nirs(\.snirf|\.nirs)?$', '');
                [~, keep] = unique(stems, 'stable');          % .snirf listed first, so it wins over a .nirs of the same scan
                for k = keep'
                    scans(end+1, :) = {fullfile(nd, f(k).name), fullfile(outRoot(cfg, true), rel{r}{:}, 'nirs'), stems{k}}; %#ok<AGROW>
                end
            end
            if ~isempty(cfg.scansPerSubject) && size(scans, 1) ~= cfg.scansPerSubject
                problems{end+1} = sprintf('%s has %d scans, expected %d', sname, size(scans, 1), cfg.scansPerSubject); %#ok<AGROW>
            end
            for k = 1:size(scans, 1)
                rows(end+1, :) = {g, j, k, size(scans, 1), sname, scans{k, 1}, scans{k, 2}, scans{k, 3}, groups{g}}; %#ok<AGROW>
            end
        end
    end
    vn = {'topIndex', 'subjIndex', 'scanIndex', 'nScans', 'subject', 'scanfolder', 'outpath', 'saveName', 'group'};
    if isempty(rows), plan = cell2table(cell(0, 9), 'VariableNames', vn); else, plan = cell2table(rows, 'VariableNames', vn); end
    dd = fullfile(outRoot(cfg, true), 'dataset_description.json');
    if ~isempty(rows) && ~isfile(dd) && ~cfg.planOnly                % planning only (checkStudy, triggerReport) writes nothing
        if ~exist(fileparts(dd), 'dir'), mkdir(fileparts(dd)); end
        fid = fopen(dd, 'w'); fprintf(fid, '{\n  "Name": "fnirs-pipeline preprocessing",\n  "BIDSVersion": "1.10.0",\n  "DatasetType": "derivative",\n  "GeneratedBy": [{"Name": "fnirs-pipeline"}]\n}\n'); fclose(fid);
    end
end

function s = designName(cfg, hyper)
    if hyper && isempty(cfg.subjectsPerGroup), g = 'hyperscan, group size from folders';
    elseif hyper, g = sprintf('%d subjects per group', cfg.subjectsPerGroup);
    else, g = 'single subjects'; end
    if isempty(cfg.scansPerSubject), sc = 'scans per subject not checked';
    else, sc = sprintf('%d scan(s) per subject', cfg.scansPerSubject); end
    s = [g ', ' sc];
end

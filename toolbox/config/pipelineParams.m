% P = pipelineParams(dataset, overrides)
%
% The single source of every threshold and setting in the pipeline. It reads settings/defaults.json, then (optionally) a study's
% overrides file, then an optional struct of overrides. It returns the merged, checked settings as one struct P, plus a record of
% where they came from (P.provenance). Functions in toolbox/ take their thresholds from here (directly, or via opts.params) and do
% not carry defaults of their own. Setting names in an overrides file or struct must match defaults.json exactly: a misspelled
% name stops with an error instead of being ignored. Keys named "note" or "readme" in a .json file are comments and are skipped.
%
%   dataset   : path to a study's overrides .json file (kept in the study's own repo), e.g.
%               fullfile(studyRepo, 'fnirs_overrides.json'); or the name of a folder in settings/ that holds overrides.json
%               ('example_study'); or '' (defaults only)
%   overrides : nested struct, e.g. struct('bandpass', struct('hz', [0.01 0.5])); applied after the file (e.g. for sensitivity analyses)
%
% The environment variable FNIRS_PARAM_OVERRIDES (a JSON object, e.g. '{"bandpass":{"hz":[0.008,0.2]}}') is applied last, after the
% struct. This lets a job on a computing cluster select a sensitivity setting without editing code. It is checked like any override
% and recorded in P.provenance.envOverrides. Set it in MATLAB with setenv('FNIRS_PARAM_OVERRIDES', '...') or in the shell before
% starting MATLAB.
% P.provenance records the files used, the toolbox git commit (empty if not a git checkout) and a timestamp; save P with every output.
function P = pipelineParams(dataset, overrides)
    if nargin < 1, dataset = ''; end
    if nargin < 2, overrides = struct(); end
    root = fileparts(fileparts(fileparts(mfilename('fullpath'))));            % repo root (toolbox/config/..)
    defFile = fullfile(root, 'settings', 'defaults.json');
    if ~isfile(defFile), error('pipelineParams:noDefaults', 'defaults file not found: %s', defFile); end
    P = readJson(defFile); used = {defFile};
    dataset = char(dataset);
    if ~isempty(dataset)
        if endsWith(lower(dataset), '.json')
            ovFile = dataset;                                                   % a study's own overrides file
            if ~isfile(ovFile), error('pipelineParams:noDataset', 'overrides file not found: %s', ovFile); end
        else
            ovFile = fullfile(root, 'settings', dataset, 'overrides.json');
            if ~isfile(ovFile), error('pipelineParams:noDataset', 'unknown dataset ''%s'' (no %s; pass the path of a .json overrides file instead)', dataset, ovFile); end
        end
        P = mergeStruct(P, dropRetired(readJson(ovFile), ovFile)); used{end+1} = ovFile;
    end
    if ~isempty(fieldnames(overrides)), P = mergeStruct(P, dropRetired(rowify(overrides), 'the overrides struct')); end
    envJson = strtrim(getenv('FNIRS_PARAM_OVERRIDES'));
    if ~isempty(envJson)
        try, E = rowify(jsondecode(envJson));
        catch ME, error('pipelineParams:badEnvOverrides', 'FNIRS_PARAM_OVERRIDES is not valid JSON (%s): %s', ME.message, envJson); end
        if ~isstruct(E), error('pipelineParams:badEnvOverrides', 'FNIRS_PARAM_OVERRIDES must be a JSON object: %s', envJson); end
        P = mergeStruct(P, dropRetired(E, 'FNIRS_PARAM_OVERRIDES'));
    end
    validate(P);
    P.provenance = struct('files', {used}, 'dataset', dataset, 'gitCommit', gitCommit(root), 'gitDirty', gitDirty(root), 'created', char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss')), ...
        'overridesApplied', ~isempty(fieldnames(overrides)) || ~isempty(envJson), 'envOverrides', envJson);
end
% Settings that were removed from the pipeline. Old overrides files may still contain them; they are ignored with a warning
% instead of stopping with an unknown-parameter error.
%   qa : settings of the "uncertain channel" check (qualityAssessment), removed 2026-12-02
function S = dropRetired(S, src)
    retired = {'qa'};
    for k = 1:numel(retired)
        if isstruct(S) && isfield(S, retired{k})
            warning('pipelineParams:retired', 'Ignoring ''%s'' in %s: this setting was removed from the pipeline (see the README, "What changed from fNIRSpreProcessing").', retired{k}, src);
            S = rmfield(S, retired{k});
        end
    end
end
function S = readJson(f)
    S = stripNotes(rowify(jsondecode(fileread(f))));
end
function S = stripNotes(S)
    fn = fieldnames(S);
    for k = 1:numel(fn)
        if any(strcmp(fn{k}, {'note','readme'})), S = rmfield(S, fn{k}); elseif isstruct(S.(fn{k})), S.(fn{k}) = stripNotes(S.(fn{k})); end
    end
end
function S = rowify(S)               % jsondecode returns numeric arrays as columns; parameters are row vectors
    if isstruct(S), fn = fieldnames(S); for k = 1:numel(fn), S.(fn{k}) = rowify(S.(fn{k})); end
    elseif isnumeric(S) && iscolumn(S) && numel(S) > 1, S = S';
    end
end
function A = mergeStruct(A, B)
    fn = fieldnames(B);
    for k = 1:numel(fn)
        if ~isfield(A, fn{k}), error('pipelineParams:unknownField', 'override field ''%s'' is not a known parameter', fn{k}); end
        if isstruct(B.(fn{k})) && isstruct(A.(fn{k})), A.(fn{k}) = mergeStruct(A.(fn{k}), B.(fn{k})); else, A.(fn{k}) = B.(fn{k}); end
    end
end
function validate(P)
    req = {'badChannels.satlength_s','badChannels.qcodIntercept','badChannels.qcodSlopePerHz','bandpass.hz','bandpass.highpassOrder','bandpass.lowpassOrder', ...
           'motionDetection.stdThresh','motionDetection.ampThresh','motionDetection.tMotion_s','motionDetection.tMask_s','motionDetection.bandpassHz', ...
           'motionCorrection.method','motionCorrection.waveletIQR','motionCorrection.splineP','motionCorrection.spatialPCSigmaDeg','motionCorrection.tpca.nSV','motionCorrection.tpca.maxIter','motionCorrection.splineSGFrame_s','tcca.timelag_s','tcca.step_s','tcca.ct','ppf','nyquistFraction', ...
           'ssr.doSSR','ssr.shortThreshMM','ssr.excludeBadShort','ssr.fallbackToNextShort','ssr.regressor','aux.maxComponents','aux.varExplained','aux.nativeDetrendSec', ...
           'qc.sciThresh','qc.cardiacBandHz','qc.cardiacFilterOrder','qc.suspectFraction','qc.motionZ','isc.nPerm','isc.filterOrder','isc.minValid','isc.seed','isc.edgeSec','isc.edgeTrimSensitivitySec','isc.nearStartExcludeSec','isc.robust', ...
           'isc.motionCensor.enabled','isc.motionCensor.union'};
    for k = 1:numel(req)
        parts = strsplit(req{k}, '.'); v = P;
        for j = 1:numel(parts), if ~isstruct(v) || ~isfield(v, parts{j}), error('pipelineParams:missing', 'required parameter missing: %s', req{k}); end, v = v.(parts{j}); end
    end
    bp = P.bandpass.hz; if numel(bp) ~= 2 || ~(bp(1) > 0 && bp(2) > bp(1)), error('pipelineParams:badBand', 'bandpass.hz must be [high-pass low-pass] with 0 < hp < lp'); end
    if ~(P.motionDetection.stdThresh > 0 && P.motionDetection.ampThresh > 0), error('pipelineParams:badMotion', 'motion thresholds must be positive'); end
    if numel(P.ppf) ~= 2, error('pipelineParams:badPPF', 'ppf must have 2 elements'); end
    d = P.ssr.doSSR; if ~(islogical(d) || (isnumeric(d) && isscalar(d)) || ((ischar(d) || isstring(d)) && strcmpi(d, 'auto'))), error('pipelineParams:badSSR', 'ssr.doSSR must be true, false or "auto"'); end
    if ~((ischar(P.ssr.regressor) || isstring(P.ssr.regressor)) && any(strcmpi(P.ssr.regressor, {'nearest','correlated','mean','pca','tcca'}))), error('pipelineParams:badSSRregressor', 'ssr.regressor must be "nearest", "correlated", "mean", "pca" or "tcca"'); end
    sp = P.motionCorrection.splineP; if ~(isnumeric(sp) && isscalar(sp) && sp >= 0 && sp <= 1), error('pipelineParams:badSplineP', 'motionCorrection.splineP must be a number from 0 to 1'); end
    motionCorrMethod(P.motionCorrection.method);   % stops with a clear message for an unknown or removed method
end
function [st, out] = runGit(root, args)   % "cd && git", not "git -C": older git versions (for example 1.7, on some clusters) have no -C option
    [st, out] = system(sprintf('cd "%s" && git %s', root, args));
end
function d = gitDirty(root)      % true if the toolbox working tree has uncommitted changes (the commit hash alone would not describe the code that ran)
    d = NaN;
    try
        [st, out] = runGit(root, 'status --porcelain');
        if st == 0, d = ~isempty(strtrim(out)); end
    catch
    end
end
function h = gitCommit(root)
    h = '';
    try
        [st, out] = runGit(root, 'rev-parse HEAD');
        if st == 0 && ~isempty(regexp(strtrim(out), '^[0-9a-f]{40}$', 'once')), h = strtrim(out); return, end
    catch
    end
    try                              % fallback without running git: read .git/HEAD (detached hash, loose ref, or packed-refs)
        head = strtrim(fileread(fullfile(root, '.git', 'HEAD')));
        if ~isempty(regexp(head, '^[0-9a-f]{40}$', 'once')), h = head; return, end
        ref = regexprep(head, '^ref:\s*', '');
        f = fullfile(root, '.git', ref);
        if isfile(f), h = strtrim(fileread(f)); return, end
        L = splitlines(fileread(fullfile(root, '.git', 'packed-refs')));
        k = find(endsWith(L, [' ' ref]), 1);
        if ~isempty(k), h = strtok(L{k}); return, end
    catch
    end
end

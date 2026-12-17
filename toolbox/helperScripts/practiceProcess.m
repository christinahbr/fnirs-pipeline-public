%% practiceProcess: preprocess ONE scan and look at what the pipeline did
% For learning the pipeline, not for processing a study (use runNIRSPreproc or preprocessStudy for that). It runs the same code as a
% full run (preprocessScan), so the output is exactly what a full run would give for this scan. It then shows which channels were
% removed and why, whether short-channel and accelerometer regression ran, how much of the scan was flagged as motion, and the
% preprocessed signal. Last, it processes the same scan with only filtering and conversion to HbO/HbR, to show what the correction
% steps changed.
% Outputs go to a temporary folder, not next to your data. Run it section by section (Ctrl+Enter) to read the output as you go.
%
% Updated 2026-10-30: the previous version repeated the pipeline's steps by hand with older settings (no study settings, no short-channel
% or accelerometer regression), so its results differed from a real run.

%% Inputs
scanfolder    = '';        % folder holding ONE scan's raw files (.snirf, .nirs, or NIRScout .hdr/.wl1/.wl2); '' = choose in a dialog
overridesFile = '';        % your study's overrides .json file; '' = the defaults in datasets/defaults.json (see README, "Setting up a new study")
motionCorr    = [];        % [] = the setting in the parameter files ('wavelet', the default); or a method name to try another (listed in manualPreProc.m)
shortChannels = '';        % '' = the study setting (ssr.doSSR in the overrides file; default 'auto'); 'auto' = if the probe has short channels; 'yes' = always; 'no' = never
plotChannel   = [];        % channel to plot in detail; [] = the first long channel that was kept
triggersFile  = '';        % triggers.csv from triggerReport, to use your corrected triggers as a full run would; '' = the raw file's triggers
scanId        = '';        % this scan's scan_id in trigger_report.csv (needed with triggersFile; see README, "Checking triggers and building a segmentation sheet")
outdir = fullfile(tempdir, 'fnirs_practice');

thisFile = mfilename('fullpath'); if isempty(thisFile), thisFile = matlab.desktop.editor.getActiveFilename; end   % Run Section may leave mfilename empty
addpath(genpath(fileparts(fileparts(thisFile))));      % the toolbox
if isempty(scanfolder), scanfolder = uigetdir('', 'Choose the folder of ONE scan'); end
if isequal(scanfolder, 0), scanfolder = ''; disp('Canceled: no folder chosen.'), return, end
[~, name] = fileparts(scanfolder);

%% 1) Settings: datasets/defaults.json + your study's overrides + this run's choices
sc = struct('auto', 'auto', 'yes', true, 'no', false); ov = struct();
if ~isempty(shortChannels), ov.ssr.doSSR = sc.(shortChannels); end
P = pipelineParams(overridesFile, ov);
fprintf('Bandpass %g-%g Hz; motion correction %s; short-channel regression: %s\n', P.bandpass.hz, ...
    string(P.motionCorrection.method), string(P.ssr.doSSR));

%% 2) Run the pipeline on this scan (the same function a full run calls for every scan)
cfg = struct('device', 0, 'numaux', 0, 'motionCorr', motionCorr, 'trim', 1, 'trimTimes', [], 'rawdir', fileparts(scanfolder), ...
             'bidsOutput', false, 'useAux', true, 'overwrite', true, 'triggers', triggersFile);    % device 0 = detect; trim 1 = none
if ~isempty(triggersFile), cfg = loadTriggerList(cfg); name = scanId; end   % corrected triggers, as preprocessStudy does
status = preprocessScan(scanfolder, fullfile(outdir, 'corrected'), name, cfg, P, [1; 1; 1; 1]);
fprintf('Status: %s. Outputs in %s\n', status, fullfile(outdir, 'corrected'));
if ~strcmp(status, 'processed'), error('No data were processed; check that the folder holds one scan''s raw files.'); end
A  = load(fullfile(outdir, 'corrected', [name '_preprocessed.mat']));              % every channel
Nn = load(fullfile(outdir, 'corrected', [name '_preprocessed_nonoisych.mat']));    % noisy channels set to NaN

%% 3) What happened to the channels
C = A.qcReport.channels; isShort = C.type == "short";
noisy = all(isnan(Nn.oxy), 1)';
fprintf('\n%d channels: %d long, %d short\n', height(C), nnz(~isShort), nnz(isShort));
listOrNone = @(x) strtrim([sprintf('%d ', x) repmat('none', 1, isempty(x))]);
fprintf('Removed as noisy (saturation or QCoD screen): %s\n', listOrNone(find(noisy & ~isShort)));
disp(C(:, {'channel', 'source', 'detector', 'dist_mm', 'type', 'qcod_pass', 'sci'}));   % full table: <scan>_qc_channels.csv

%% 4) Short channels, accelerometers, motion
fprintf('Short-channel regression: %s %s\n', A.ssrInfo.method, A.ssrInfo.notes);
if A.auxInfo.used
    fprintf('Accelerometer regression: used (%s), %d components, median share of signal removed %.3f\n', A.auxInfo.source, ...
        A.auxInfo.nComponents, A.auxInfo.medianR2);
else
    fprintf('Accelerometer regression: not used (%s)\n', A.auxInfo.reason);
end
if isfield(A.motionFlags, 'fracAny')
    fprintf('Samples flagged as motion in at least one channel: %.1f%% (flags are for QC; the data were corrected, not cut)\n', 100 * A.motionFlags.fracAny);
end
% Short channels are still in the columns of oxy/deoxy: drop them before analysis, e.g. A.z_oxy(:, ~isShort)

%% 5) Plot the preprocessed signal
long = find(~isShort & ~noisy);
if isempty(long), error('Every long channel was removed in this scan, so there is nothing to plot. Try another scan, or look at the table above.'); end
if isempty(plotChannel), plotChannel = long(1); end
trig = find(any(A.s ~= 0, 2));
figure('Name', [name ': preprocessed HbO'], 'Color', 'w');
subplot(2, 1, 1);
imagesc(A.t, 1:numel(long), Nn.z_oxy(:, long)'); set(gca, 'CLim', [-3 3]); colorbar; colormap(gca, parula);
xlabel('Time (s)'); ylabel('Kept long channel'); title('HbO, z-scored, kept long channels');
subplot(2, 1, 2); hold on;
plot(A.t, A.oxy(:, plotChannel), 'Color', [0.85 0.2 0.2]); plot(A.t, A.deoxy(:, plotChannel), 'Color', [0.2 0.3 0.85]);
for k = trig', xline(A.t(k), ':', 'Color', [0.5 0.5 0.5]); end
xlabel('Time (s)'); ylabel('Concentration change'); legend({'HbO', 'HbR'}, 'Location', 'best');
title(sprintf('Channel %d (dotted lines = triggers)', plotChannel)); box off;

%% 6) The same scan with only band-pass filtering and conversion to HbO/HbR (motionCorr 'none'), to see what the correction steps changed
% Short-channel and accelerometer regression are switched off here, so the difference shows everything the correction steps removed
% together.
cfg0 = cfg; cfg0.motionCorr = 'none'; cfg0.useAux = false; P0 = pipelineParams(overridesFile, struct('ssr', struct('doSSR', false)));
preprocessScan(scanfolder, fullfile(outdir, 'uncorrected'), name, cfg0, P0, [1; 1; 1; 1]);
B = load(fullfile(outdir, 'uncorrected', [name '_preprocessed.mat']), 'oxy');
figure('Name', [name ': motion correction'], 'Color', 'w'); hold on;
plot(A.t, B.oxy(:, plotChannel), 'Color', [0.6 0.6 0.6]); plot(A.t, A.oxy(:, plotChannel), 'Color', [0.85 0.2 0.2]);
xlabel('Time (s)'); ylabel('HbO'); legend({'filtering only', 'full preprocessing'}, 'Location', 'best');
title(sprintf('Channel %d: what motion correction and the regressions removed', plotChannel)); box off;


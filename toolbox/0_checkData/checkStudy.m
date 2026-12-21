%% checkStudy: check the folders and the triggers of a study before preprocessing
% Replaces prePREprocessing.m (2026-10-30). Nothing here changes your raw files. Run it section by section (Ctrl+Enter).
% See the README sections "Data organization" and "Checking triggers and building a segmentation sheet".

%% Inputs
rawdir           = '';    % folder that holds all the data folders; '' = choose in a dialog
dataprefix       = '';    % prefix every data folder starts with (e.g. 'IPC'); '' = use every folder
subjectsPerGroup = 1;     % 1 = single subjects, 2 = dyads, 3 = triads, ...
scansPerSubject  = 1;     % scans per subject; [] = do not check
spec             = '';    % optional trigger spec CSV (expected codes and counts, segments to cut); '' = report what is there; makeTriggerSpec builds one with pop-ups
manual           = '';    % optional manual trigger corrections CSV (add / remove / move); '' = none

thisFile = mfilename('fullpath'); if isempty(thisFile), thisFile = matlab.desktop.editor.getActiveFilename; end   % Run Section may leave mfilename empty
addpath(genpath(fileparts(fileparts(thisFile))));      % the toolbox
if isempty(rawdir), rawdir = uigetdir('', 'Choose the folder that holds all the data folders'); end
if isequal(rawdir, 0), rawdir = ''; disp('Canceled: no folder chosen.'), return, end
cfg = struct('rawdir', rawdir, 'dataprefix', dataprefix, 'subjectsPerGroup', subjectsPerGroup, 'scansPerSubject', scansPerSubject);

%% 1) Folders: does every group / subject have the expected number of scans?
% Lists every scan the pipeline would process and any group or subject that does not match the design. Fix the folders (or the
% numbers above) until no problems are listed. If the data are organized some other way, use a scan list instead (README).
c = cfg; c.planOnly = true; c.allowCountMismatch = true;
plan = preprocessStudy(c);
disp(plan.scans(:, intersect({'group', 'subject', 'saveName', 'scanfolder'}, plan.scans.Properties.VariableNames, 'stable')));
if isempty(plan.problems), fprintf('Folders match the design: %d scans.\n', height(plan.scans));
else, fprintf('Folder problems:\n'); fprintf('  %s\n', plan.problems{:}); end

%% 2) Triggers: report, corrections and segmentation sheet
% Writes trigger_report.csv, triggers.csv and (with a spec) segments.csv to rawdir/trigger_check (BIDS: derivatives/trigger-check).
% Preprocessing then uses the corrected triggers in triggers.csv automatically. Re-run this section after editing the manual CSV.
t = cfg; t.spec = spec; t.manual = manual; t.writeEvents = true;
out = triggerReport(t);
flagged = out.report(strlength(string(out.report.flags)) > 0, {'scan_id', 'n_triggers', 'codes', 'flags', 'details'});
if isempty(flagged), fprintf('No trigger problems flagged.\n'); else, fprintf('%d scans flagged:\n', height(flagged)); disp(flagged); end

clc; clear
% runNIRSPreproc: preprocess a whole study by answering pop-ups. Open this file in MATLAB and press Run.
% Full instructions: README.md, "Quick start" and "Running the pipeline". Check your folders and triggers first (0_checkData/checkStudy.m).
%
% The pop-ups, in order. The first option of each list reads "Default (...)" and is preselected; the value in brackets comes from
% settings/defaults.json or, if you give one, your overrides file.
%   1. Study Info:
%      - Folder prefix [blank]. Only data folders whose names start with this text are processed; blank = every folder.
%      - Subjects per group [1 for single subjects, 2 for dyads].
%      - Scans per subject.
%      - Path of your study's overrides .json file [blank = the defaults in settings/defaults.json]. See README, "Setting up a new study".
%   2. Motion correction [Default (Wavelet)]
%   3. Bandpass [Default (0.008-0.2 Hz)]; the two other bands from docs/CHOOSING_A_BANDPASS.md, or type in another
%   4. Short-channel regression [Default (Automatic)]. The study setting is ssr.doSSR in your overrides file.
%   5. Short-channel method [Default (Nearest short channel)], or nearest, average and principal components side by side
%      (skipped when short-channel regression is off)
%   6. Accelerometer regression [Default (Yes, when the recording has accelerometer data)]
%   7. Device [Default (Detect from the files)]
%   8. Compile options [leave the defaults; 0 = do not compile]. Compiling combines all scans into one .mat file after preprocessing.
%   9. Trimming [Default (No trim)]
%  10. The folder that holds all your data (called rawdir below)
% Settings without a pop-up (bad-channel thresholds, filter orders, z-scoring and others) are in the overrides file
% (docs/PARAMETERS.md lists them all).
% Cancel in any of them stops the script before anything is processed.
%
% Output: two .mat files per scan, in rawdir/PreProcessedFiles/ (or, for a BIDS dataset, in rawdir/derivatives/fnirs-pipeline/):
%   _preprocessed (all channels) and _preprocessed_nonoisych (noisy channels set to NaN; usually the one to analyze), plus per-scan
%   quality tables and an events.tsv. See README, "Using the outputs".
% A scan that fails is reported and the others are still processed; the table printed at the end lists every scan's status.

%% INPUTS: 
% To make all folders active in your path
%Adding folders to directory if not already
thisFile = mfilename('fullpath'); if isempty(thisFile), thisFile = matlab.desktop.editor.getActiveFilename; end   % Run Section may leave mfilename empty
addpath(genpath(fileparts(thisFile)));   % every toolbox folder, wherever MATLAB's current folder is

%Study specifics: dataprefix, hyper, multi, etc.
definput = {'','1','1',''};
studyInfo = inputdlg({'Folder prefix: only folders whose names start with it are used (blank = every folder)','Subjects per group (1 = single subjects, 2 = dyads, 3 = triads, ...)',...
    'Scans per subject (1-n)','Path of your study''s overrides .json file (blank = defaults in settings/defaults.json)'},...
              'Study Info', [1 60], definput,'on');     
if isempty(studyInfo), disp('Canceled: nothing was processed.'), return, end   % Cancel in any pop-up stops here
dataprefix=strtrim(char(studyInfo(1)));
subjectsPerGroup=str2num(cell2mat(studyInfo(2)));
scansPerSubject=str2num(cell2mat(studyInfo(3)));
numaux=0;   % the auxiliary-inputs field was removed from the pop-up on 2026-12-19: accelerometers and gyroscopes are found from their channel names
datasetName=strtrim(char(studyInfo(4)));

% The defaults below come from the parameter set (settings/defaults.json, changed by your overrides file), so each pop-up's first
% option reads "Default (...)" with the value the run uses if you keep it.
P = pipelineParams(datasetName);
paramOverrides = struct();

%Motion correction
mcorrNames = {'wavelet','tpca','tddr','spatialPC','cbsi','spline','splineWavelet','splineSG','ssrOnly','none'};   % method names (motionCorrMethod)
mcorrTypes = {'Wavelet (db2)','Targeted PCA','TDDR','Spatial PC filter (needs a probeInfo file)','CBSI','Spline (needs the Curve Fitting Toolbox)',...
    'Spline, then wavelet (needs the Curve Fitting Toolbox)','Spline + Savitzky-Golay (needs the Curve Fitting Toolbox)','Short-channel regression only','None'};
d = find(strcmpi(mcorrNames, char(P.motionCorrection.method)), 1);
if isempty(d), d = 1; end
order = [d, setdiff(1:numel(mcorrNames), d, 'stable')]; labels = mcorrTypes(order); labels{1} = ['Default (' mcorrTypes{d} ')'];
[k,~] = listdlg('Name', 'Motion correction', 'PromptString', 'Which motion correction?', ...
    'SelectionMode', 'single', 'ListSize',[420,210], 'InitialValue', 1, 'ListString', labels);
if isempty(k), disp('Canceled: nothing was processed.'), return, end
if k == 1, motionCorr = []; else, motionCorr = mcorrNames{order(k)}; end   % [] = the parameter set's method

%Bandpass
bands = [0.008 0.2; 0.005 0.15; 0.01 0.5];   % the three bands discussed in docs/CHOOSING_A_BANDPASS.md
bandText = @(b) sprintf('%g-%g Hz', b(1), b(2));
dflt = P.bandpass.hz(:)'; others = bands(~ismember(bands, dflt, 'rows'), :);
labels = [{['Default (' bandText(dflt) ')']}, arrayfun(@(r) bandText(others(r, :)), 1:size(others, 1), 'UniformOutput', false), {'Another band (type it in)'}];
[k,~] = listdlg('Name', 'Bandpass', 'PromptString', {'Which bandpass filter?', 'See docs/CHOOSING_A_BANDPASS.md.'}, ...
    'SelectionMode', 'single', 'ListSize',[420,90], 'InitialValue', 1, 'ListString', labels);
if isempty(k), disp('Canceled: nothing was processed.'), return, end
if k == numel(labels)
    b = inputdlg({'Low cutoff (Hz)','High cutoff (Hz)'}, 'Bandpass', [1 40], {num2str(dflt(1)), num2str(dflt(2))});
    if isempty(b), disp('Canceled: nothing was processed.'), return, end
    b = str2double(b(:))';
    if any(~isfinite(b)) || b(1) <= 0 || b(2) <= b(1), error('runNIRSPreproc:band', 'The band needs a low cutoff above 0 and a high cutoff above the low cutoff.'); end
    paramOverrides.bandpass.hz = b;
elseif k > 1
    paramOverrides.bandpass.hz = others(k - 1, :);
end

%Short channels: regress them out of the long channels (short-channel regression)?
dss = P.ssr.doSSR; if ischar(dss) || isstring(dss), dName = 'Automatic: use short channels if the montage lists them'; elseif dss, dName = 'Yes'; else, dName = 'No'; end
scTypes = {['Default (' dName ')'],'Automatic: use short channels if the montage lists them','Yes: always (a scan without them gets an error and is skipped)','No'};
[sc,~] = listdlg('Name', 'Short channels', 'PromptString', {'Regress short channels out of the long channels?','Short channels are found from the probe geometry','(< 15 mm) or the .hdr short-detector list.'},...
    'SelectionMode', 'single', 'ListSize',[420,110], 'InitialValue', 1, 'ListString', scTypes);
if isempty(sc), disp('Canceled: nothing was processed.'), return, end
scCodes = {'','auto','yes','no'}; shortChannels = scCodes{sc};   % '' = keep the study's ssr.doSSR
ssrOff = strcmp(shortChannels, 'no') || (isempty(shortChannels) && islogical(dss) && ~dss);

%How the scalp signal is built from the short channels (skipped when short-channel regression is off)
ssrVersions = {};
if ~ssrOff
    rNames = {'nearest','correlated','mean','pca'};
    rTypes = {'Nearest short channel','Most correlated short channel','Average of all short channels','Principal components of all short channels'};
    d = find(strcmpi(rNames, char(P.ssr.regressor)), 1);
    if isempty(d), labels = {['Default (' char(P.ssr.regressor) ')']}; order = 0; else, order = [d, setdiff(1:4, d, 'stable')]; labels = rTypes(order); labels{1} = ['Default (' rTypes{d} ')']; end
    labels{end+1} = 'Nearest, average and principal components, each written to its own folder';
    [k,~] = listdlg('Name', 'Short-channel method', 'PromptString', {'How should the scalp signal be built from the short channels?', 'See docs/SHORT_CHANNELS_AND_ACCELEROMETERS.md.'}, ...
        'SelectionMode', 'single', 'ListSize',[460,110], 'InitialValue', 1, 'ListString', labels);
    if isempty(k), disp('Canceled: nothing was processed.'), return, end
    if k == numel(labels), ssrVersions = {'nearest','mean','pca'};
    elseif k > 1, paramOverrides.ssr.regressor = rNames{order(k)}; end
end

%Accelerometer regression
[k,~] = listdlg('Name', 'Accelerometers', 'PromptString', 'Regress accelerometer / gyroscope motion out of the signal?', ...
    'SelectionMode', 'single', 'ListSize',[420,60], 'InitialValue', 1, ...
    'ListString', {'Default (Yes, when the recording has accelerometer data)','No'});
if isempty(k), disp('Canceled: nothing was processed.'), return, end
useAux = k == 1;

%What device was used, NIRScout, NIRSport, or if you have SNIRF file
supported_devices = {'Default (Detect from the files)','NIRx NIRScout or NIRSport1 (.hdr/.wl1 + probeInfo)','.nirs file (e.g. NIRSport2 / Aurora export)','.snirf file (NIRx Aurora or other)'};
[device,~] = listdlg('Name', 'Device', 'PromptString', 'Which device or file type was used?',...
    'SelectionMode', 'single', 'ListSize',[420,110], 'InitialValue', 1, 'ListString', supported_devices);
if isempty(device), disp('Canceled: nothing was processed.'), return, end
device = device - 1;   % 0 = detect from each scan's files, 1 = NIRScout/NIRSport1, 2 = .nirs, 3 = .snirf

%Compile data info
% Compiling combines every scan into one .mat file (folder layout only). Leave the defaults to skip it.
% ID length = the number of characters between the prefix and the scan label in a scan name, which the compile step cuts off.
nScansText = num2str(scansPerSubject); if isempty(nScansText), nScansText = '1'; end   % as entered in the first pop-up
compInfo = inputdlg({'Channel-loss check: count removed channels per subject and scan and write two .csv reports? (0=no, 1=yes)',...
    'ID length: characters between prefix and scan label (e.g., IPC_103_rest=5; CF005_rest=4; SNV_rest=1)',...
    'Compile all scans into one .mat file? (0=no, 1=yes)','Number of scans per subject (1-n)','Compile the z-scored data? (0=no, 1=yes)',...
    'Which output to compile? (1=all channels, 2=noisy channels removed)'},...
              'Compile data info', [1 75], {'0','5','0',nScansText,'0','2'});   % defaults = do not compile (blank answers are read as 0 too)
if isempty(compInfo), disp('Canceled: nothing was processed.'), return, end

%Type of data trim, if wanted
% Trimming cuts the start of each recording. Options 4 and 5 read a start frame (sample number) for every scan from a file; see README,
% "Trimming".
trimTypes = {'Default (No trim)','Start at the first trigger','Start at the last trigger',...
    'Start frames from a .mat file (variable trimTimes)','Start frames from a spreadsheet'};
[trim,~] = listdlg('Name', 'Trimming', 'PromptString', 'Do you want to trim the start of scans?',...
    'SelectionMode', 'single', 'ListSize',[420,120], 'InitialValue', 1, 'ListString', trimTypes);   % No trim preselected (README, "Trimming")
if isempty(trim), disp('Canceled: nothing was processed.'), return, end

%Directory selection
rawdir=uigetdir('','Choose the folder that holds all your data');
if isequal(rawdir,0), disp('Canceled: nothing was processed.'), return, end

%select location of trim times (if applicable)
if trim == 4 
    [trimTs, trimPath] = uigetfile('*.mat','Choose the .mat file with trimTimes (start frames)');
    if isequal(trimTs,0), disp('Canceled: nothing was processed.'), return, end
    load(strcat(trimPath,trimTs))
elseif trim == 5
    numscans=scansPerSubject; if isempty(numscans), numscans=str2num(compInfo{4}); end   % scans per subject (was read from the compile pop-up, which may be blank)
    [trimTs, trimPath] = uigetfile('*.*','Choose the spreadsheet of start frames');
    if isequal(trimTs,0), disp('Canceled: nothing was processed.'), return, end
    trimTimes =  trimConvert(trimTs, trimPath, numscans);
else
    trimTimes=[];
end
clear trimPath trimTs trimTypes

%Check if there is data in the rawdir
currdir=dir(strcat(rawdir,filesep,dataprefix,'*'));
if length(currdir)<1
    error(['ERROR: No data files found with ',dataprefix,' prefix']);
end

%Preprocess every scan; the same code handles any design (preprocessStudy checks the folders against the counts given above)
cfg = struct('rawdir', rawdir, 'dataprefix', dataprefix, 'subjectsPerGroup', subjectsPerGroup, 'scansPerSubject', scansPerSubject, ...
    'device', device, 'numaux', numaux, 'motionCorr', motionCorr, 'trim', trim, 'trimTimes', trimTimes, 'compInfo', {compInfo}, ...
    'datasetName', datasetName, 'shortChannels', shortChannels, 'paramOverrides', paramOverrides, 'useAux', useAux, 'ssrVersions', {ssrVersions});
out = preprocessStudy(cfg);   % prints a summary; out.scans lists every scan with its status
disp(out.scans(:, {'saveName', 'status'}))   % with several short-channel versions: the first version's table (out.versions has each)
% If something fails, see README.md, "Troubleshooting".

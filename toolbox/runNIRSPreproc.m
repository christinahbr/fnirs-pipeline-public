clc; clear
% runNIRSPreproc: preprocess a whole study by answering pop-ups. Open this file in MATLAB and press Run.
% Full instructions: README.md, "Quick start" and "Running the pipeline". Check your folders and triggers first (0_checkData/checkStudy.m).
%
% The pop-ups, in order (recommended answers for a first run in brackets):
%   1. Study Info:
%      - Folder prefix [blank]. Only data folders whose names start with this text are processed; blank = every folder.
%      - Subjects per group [1 for single subjects, 2 for dyads].
%      - Scans per subject.
%      - Number of auxiliary inputs [0]. Accelerometers and gyroscopes are found automatically, so leave this at 0.
%      - Path of your study's overrides .json file [blank = the defaults in datasets/defaults.json]. See README, "Setting up a new study".
%   2. Motion correction [Wavelet, preselected]
%   3. Short-channel regression [Use the study setting, preselected]. The study setting is ssr.doSSR in your overrides file.
%   4. Device [Detect from the files, preselected]
%   5. Compile options [leave the defaults; 0 = do not compile]. Compiling combines all scans into one .mat file after preprocessing.
%   6. Trimming [No trim]
%   7. The folder that holds all your data (called rawdir below)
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
    'Scans per subject (1-n)','Path of your study''s overrides .json file (blank = defaults in datasets/defaults.json)'},...
              'Study Info', [1 60], definput,'on');     
if isempty(studyInfo), disp('Canceled: nothing was processed.'), return, end   % Cancel in any pop-up stops here
dataprefix=strtrim(char(studyInfo(1)));
subjectsPerGroup=str2num(cell2mat(studyInfo(2)));
scansPerSubject=str2num(cell2mat(studyInfo(3)));
numaux=0;   % the auxiliary-inputs field was removed from the pop-up on 2026-12-19: accelerometers and gyroscopes are found from their channel names
datasetName=strtrim(char(studyInfo(4)));

%Type of motion correction
mcorrTypes = {'Wavelet (uses db2; default)','Targeted PCA','TDDR','Baseline volatility','Spatial PC filter (needs a probeInfo file)',...
    'CBSI','Short channel regression only','None'};
mcorrNames = {'wavelet','tpca','tddr','baselineVolatility','spatialPC','cbsi','ssrOnly','none'};   % method names (motionCorrMethod)
[k,~] = listdlg('Name', 'Motion correction', 'PromptString', 'What kind of motion correction do you want to do?',...
'SelectionMode', 'single', 'ListSize',[420,165], 'InitialValue', 1, 'ListString', mcorrTypes);   % wavelet preselected
if isempty(k), disp('Canceled: nothing was processed.'), return, end
motionCorr = mcorrNames{k};

%Short channels: regress them out of the long channels (short-separation regression)?
scTypes = {'Use the study setting (ssr.doSSR; default: automatic)','Automatic: use short channels if the probe has them','Yes: always (stop if a scan has none)','No'};
[sc,~] = listdlg('Name', 'Short channels', 'PromptString', {'Regress short channels out of the long channels?','Short channels are found from the probe geometry','(< 15 mm) or the .hdr short-detector list.'},...
    'SelectionMode', 'single', 'ListSize',[420,110], 'InitialValue', 1, 'ListString', scTypes);
if isempty(sc), disp('Canceled: nothing was processed.'), return, end
scCodes = {'','auto','yes','no'}; shortChannels = scCodes{sc};   % '' = keep the study's ssr.doSSR
clear scTypes scCodes sc

%What device was used, NIRScout, NIRSport, or if you have SNIRF file
supported_devices = {'Detect from the files (recommended)','NIRx NIRScout or NIRSport1 (.hdr/.wl1 + probeInfo)','.nirs file (e.g. NIRSport2 / Aurora export)','.snirf file (NIRx Aurora or other)'};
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
trimTypes = {'No trim','Start at the first trigger','Start at the last trigger',...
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
    'datasetName', datasetName, 'shortChannels', shortChannels);
out = preprocessStudy(cfg);   % prints a summary; out.scans lists every scan with its status
disp(out.scans(:, {'saveName', 'status'}))
% If something fails, see README.md, "Troubleshooting".

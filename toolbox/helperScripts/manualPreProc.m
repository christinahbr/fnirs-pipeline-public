%% manualPreProc: preprocess a whole study with the settings typed below instead of answering pop-ups
% Does the same as runNIRSPreproc. Edit the INPUTS section, then press Run. The compile settings (chanCheck to ch_reject) only matter
% if you want all scans combined into one .mat file or a channel-loss report; set compile=0 and chanCheck=0 to skip both.
% INPUTS 
dataprefix='SIM'; % (character) Text that every data folder name starts with, e.g. 'ST' for ST_101, ST_102, etc. '' = every folder
subjectsPerGroup=1; % 1 = single subjects (rawdir/SUBJECT/...); 2 = dyads, 3 = triads, ... (rawdir/GROUP/SUBJECT/...)
scansPerSubject=5;  % scans per subject; 1 = raw files directly in each subject folder. [] = do not check
datasetName='';     % path of the study's overrides .json file (e.g. '/path/to/my_study/fnirs_overrides.json'); '' = settings/defaults.json only
numaux=0;         % Number of aux inputs: leave 0 (accelerometers/gyroscopes are found automatically)
motionCorr='wavelet';   % 'wavelet' (default), 'tpca' (targeted PCA), 'tddr' (TDDR), 'spline', 'splineWavelet', 'splineSG', 'spatialPC' (needs a probeInfo file),
                        % 'cbsi', 'ssrOnly' (short-channel regression only), 'none' (not recommended).
shortChannels='';  % short-channel regression: '' = the study setting (ssr.doSSR in the overrides file; default 'auto'), 'auto' = if the probe has short channels, 'yes' = always, 'no' = never
bandpassHz=[];    % bandpass in Hz, e.g. [0.01 0.5]; [] = the study setting (bandpass.hz; default [0.008 0.2]). See docs/CHOOSING_A_BANDPASS.md
ssrRegressor='';  % how the scalp signal is built from the short channels: 'nearest', 'correlated', 'mean', 'pca'; '' = the study setting (ssr.regressor; default 'nearest')
ssrVersions={};   % e.g. {'nearest','mean','pca'} = one version per regressor, each in its own output subfolder (ssr-nearest, ...); {} = one version
useAux=true;      % true = regress accelerometer / gyroscope motion when the recording has it (default); false = do not
device=0;         % 0 = detect from each scan's files, 1 = NIRScout / NIRSport1 (.hdr + probeInfo), 2 = .nirs file (e.g. NIRSport2 / Aurora export), 3 = .snirf (read directly, no Homer3)
trim=1;           % cut the start of each recording: 1 = no trim, 2 = start at the first trigger, 3 = start at the last trigger,
                  % 4 = start frames from a .mat file holding trimTimes, 5 = start frames from a spreadsheet (README, "Trimming")
chanCheck=1;      % 0 or 1. 1 = write tables of the channels lost per subject and per channel (works with or without compile)
IDlength=5;       % characters between the prefix and the scan label in a scan name (e.g., IPC_103_rest=5; CF005_rest=4; SNV_rest=1)
compile=1;        % 0 or 1. 1 = combine all scans into one .mat file after preprocessing (folder layout only, not BIDS)
numscans=5;       % Number of scans per subject to compile (1-n)
zdim=0;           % 0 or 1. 1 = compile the z-scored data, 0 = the unscaled concentrations
ch_reject=2;      % which output to compile: 1 = all channels, 2 = noisy channels removed
rawdir='/path/to/data';        % Folder that holds all the data (a BIDS dataset is detected automatically)

%% Select location of trim times (if applicable)
% Change nothing below here
compInfo={num2str(chanCheck);num2str(IDlength);num2str(compile);num2str(numscans);...
    num2str(zdim);num2str(ch_reject)}; %DO NOT CHANGE

if trim == 4 
    [trimTs, trimPath] = uigetfile('*.mat','Choose the .mat file with trimTimes (start frames)');
    load(strcat(trimPath,trimTs))
elseif trim == 5
    numscans=scansPerSubject; if isempty(numscans), numscans=str2num(compInfo{4}); end   % scans per subject (was read from the compile pop-up, which may be blank)
    [trimTs, trimPath] = uigetfile('*.*','Choose the spreadsheet of start frames');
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

%Adding folders to directory if not already
thisFile = mfilename('fullpath'); if isempty(thisFile), thisFile = matlab.desktop.editor.getActiveFilename; end   % Run Section may leave mfilename empty
addpath(genpath(fileparts(fileparts(thisFile))));   % every toolbox folder, wherever MATLAB's current folder is

%Preprocess every scan; the same code handles any design (preprocessStudy checks the folders against the counts given above)
cfg = struct('rawdir', rawdir, 'dataprefix', dataprefix, 'subjectsPerGroup', subjectsPerGroup, 'scansPerSubject', scansPerSubject, ...
    'device', device, 'numaux', numaux, 'motionCorr', motionCorr, 'trim', trim, 'trimTimes', trimTimes, 'compInfo', {compInfo}, ...
    'datasetName', datasetName, 'shortChannels', shortChannels, 'useAux', useAux, 'ssrVersions', {ssrVersions});
if ~isempty(bandpassHz), cfg.paramOverrides.bandpass.hz = bandpassHz; end
if ~isempty(ssrRegressor), cfg.paramOverrides.ssr.regressor = ssrRegressor; end
preprocessStudy(cfg);

clear
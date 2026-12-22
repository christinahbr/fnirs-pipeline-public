
%.snirf files are read directly (Homer3 is not needed); the Homer2 functions and inpaint_nans used are included in the toolbox

function functionPreProc(dataprefix, subjectsPerGroup, scansPerSubject, motionCorr, device, numaux, datasetName, shortChannels)
% functionPreProc: preprocess a whole study from the command line. The study settings are arguments; pop-ups then ask for the data
% folder, the compile options and trimming. For a version that asks everything in pop-ups, and for more information, see
% runNIRSPreproc.m in the toolbox folder.
% Example: functionPreProc('ST', 2, 1, 'wavelet', 0, 0)   (dyads, one scan each, wavelet correction, device detected from the files)

%inputs: 
%       dataprefix: string. Text that every data folder name starts with, e.g. 'ST' for ST_101, ST_102, etc.
%       '' = every folder
%       subjectsPerGroup: 1 = single subjects; 2 = dyads, 3 = triads, ...
%       scansPerSubject: number of scans per subject (1 = raw files directly in each subject folder)
%       (Before 2026-10-29 these two arguments were hyperscan 0/1 and multiscan 0/1; preprocessStudy stops with a message if
%       the folders do not match the counts, so an old-style call does not run silently.)
%       motionCorr: method name: 'wavelet' (default), 'tpca' (targeted PCA), 'tddr' (TDDR), 'spline', 'splineWavelet', 'splineSG', 'spatialPC' (needs a probeInfo
%                   file), 'cbsi', 'ssrOnly' (short-channel regression only), 'none' (not recommended).
%       device: 0 = detect from each scan's files, 1 = NIRScout / NIRSport1, 2 = .nirs file, 3 = .snirf file
%       numaux: number of auxiliary inputs; use 0. Accelerometers and gyroscopes are found automatically, and other auxiliary
%               inputs (EEG, pulse, etc.) are not used.
%       datasetName: optional, path of the study's overrides .json file (default '' = the defaults in settings/defaults.json)
%       shortChannels: optional short-channel regression setting. '' (default) = the study setting (ssr.doSSR in the overrides file;
%               default 'auto'); 'auto' = only if the probe has short channels; 'yes' = always; 'no' = never
%
%outputs: two preprocessed .mat files per scan (all channels; noisy channels removed),
%           in a new folder called 'PreProcessedFiles' inside the data folder, sorted by subject.

%Adding folders to directory if not already
thisFile = mfilename('fullpath'); if isempty(thisFile), thisFile = matlab.desktop.editor.getActiveFilename; end   % Run Section may leave mfilename empty
addpath(genpath(fileparts(fileparts(thisFile))));   % every toolbox folder, wherever MATLAB's current folder is

if nargin < 7, datasetName = ''; end
if nargin < 8, shortChannels = ''; end
if scansPerSubject < 1
    error('functionPreProc:args', 'scansPerSubject must be 1 or more. The arguments changed on 2026-10-29: functionPreProc(dataprefix, subjectsPerGroup, scansPerSubject, motionCorr, device, numaux)');
end

%Directory selection
rawdir=uigetdir('','Choose the folder that holds all your data');
if isequal(rawdir,0), disp('Canceled: nothing was processed.'), return, end
currdir=dir(strcat(rawdir,filesep,dataprefix,'*'));
if length(currdir)<1
    error(['ERROR: No data files found with ',dataprefix,' prefix']);
end

%Compile data info
nScansText = num2str(scansPerSubject); if isempty(nScansText), nScansText = '1'; end
compInfo = inputdlg({'Channel-loss check: count removed channels per subject and scan and write two .csv reports? (0=no, 1=yes)',...
    'ID length: characters between prefix and scan label (e.g., IPC_103_rest=5; CF005_rest=4; SNV_rest=1)',...
    'Compile all scans into one .mat file? (0=no, 1=yes)','Number of scans per subject (1-n)','Compile the z-scored data? (0=no, 1=yes)',...
    'Which output to compile? (1=all channels, 2=noisy channels removed)'},...
              'Compile data info', [1 75], {'0','5','0',nScansText,'0','2'});   % defaults = do not compile
if isempty(compInfo), disp('Canceled: nothing was processed.'), return, end

%Type of data trim, if wanted
trimTypes = {'No trim','Start at the first trigger','Start at the last trigger',...
    'Start frames from a .mat file (variable trimTimes)','Start frames from a spreadsheet'};
[trim,~] = listdlg('Name', 'Trimming', 'PromptString', 'Do you want to trim the start of scans?',...
    'SelectionMode', 'single', 'ListSize',[420,120], 'InitialValue', 1, 'ListString', trimTypes);
if isempty(trim), disp('Canceled: nothing was processed.'), return, end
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

%Preprocess every scan; the same code handles any design (preprocessStudy checks the folders against the counts given above)
cfg = struct('rawdir', rawdir, 'dataprefix', dataprefix, 'subjectsPerGroup', subjectsPerGroup, 'scansPerSubject', scansPerSubject, ...
    'device', device, 'numaux', numaux, 'motionCorr', motionCorr, 'trim', trim, 'trimTimes', trimTimes, 'compInfo', {compInfo}, ...
    'datasetName', datasetName, 'shortChannels', shortChannels);
preprocessStudy(cfg);

end

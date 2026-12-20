%% compileOnly: combine already preprocessed scans into one .mat file (<prefix>_compile.mat), without preprocessing again
% Use it when the preprocessing run had compiling switched off. It works on the nested-folder layout only (not BIDS) and reads
% rawdir/PreProcessedFiles. Edit the settings below, then press Run; a pop-up asks for the data folder.

%% Set properties
dataprefix='HM';   % text that every data folder name starts with
IDlength=5;        % characters between the prefix and the scan label in a scan name (e.g., IPC_103_rest=5; CF005_rest=4; SNV_rest=1)
ch_reject=2; % which output to compile: 1=all channels, 2=noisy channels removed
hyperscan=1; %0 = single subjects, 1 = groups (dyads)
numscans=3; %number of scans per subject (e.g., 3) OR the scans that you want to compile (e.g., [1,3])
zdim=0; %0 = compile the unscaled concentrations, 1 = compile the z-scored data
chanCheck=1; %0=no, 1=yes: also add lost-channel counts by subject and scan, and write them as .csv reports

%% Select your data storage location
rawdir=uigetdir('','Choose the folder that holds all your data (the one containing PreProcessedFiles)');
if isequal(rawdir,0), disp('Canceled: nothing was compiled.'), return, end

currdir=dir(strcat(rawdir,filesep,dataprefix,'*'));
if length(currdir)<1
    error(['ERROR: No data files found with ',dataprefix,' prefix']);
end

%% Make all folders active in your path

thisFile = mfilename('fullpath'); if isempty(thisFile), thisFile = matlab.desktop.editor.getActiveFilename; end   % Run Section may leave mfilename empty
addpath(genpath(fileparts(fileparts(thisFile))));   % the whole toolbox (the old folder names here no longer exist)

%% Get scan names
preprocdir = strcat(rawdir,filesep,'PreProcessedFiles');
[~, ~,snames] = countScans(currdir, dataprefix, hyperscan, numscans, IDlength);  

%% Compile Data & Save
[deoxy3D,oxy3D] = compileNIRSdata(preprocdir,dataprefix,hyperscan,ch_reject,numscans,zdim,snames);

if chanCheck
    qualityRep;
end

save(strcat(preprocdir,filesep,dataprefix,'_compile.mat'),'oxy3D', 'deoxy3D');

%% channelLossOnly: count how many channels each scan kept after preprocessing, without preprocessing again
% It reads the _nonoisych outputs and writes two .csv tables to the PreProcessedFiles folder: channels kept per subject and scan,
% and, for each channel, the number of subjects that kept it. (The _nouncertainch output and its two tables were removed on
% 2026-12-02 with the uncertain-channel check.) Edit the settings below, then press Run; a pop-up asks
% for the PreProcessedFiles folder. Nested-folder layout only (not BIDS).
% The tables are QAreport_allsubj_channelskept.csv and QAreport_allch_channelskept.csv. They count channels KEPT; the compile step's
% ..._cleanchannels.csv and ..._allchannels.csv tables count channels REMOVED.

%% Set properties
dataprefix='HM';   % text that every data folder name starts with
hyperscan=1; %0 = single subjects, 1 = groups (dyads)
multiscan=1; %0 = one scan per subject, 1 = several scans per subject
IDlength=5;        % characters between the prefix and the scan label in a scan name (e.g., IPC_103_rest=5; CF005_rest=4; SNV_rest=1)
numscans=3;        % number of scans per subject
channelnum=42;     % number of channels in the probe

%% Select your data storage location
preprocdir=uigetdir('','Choose the PreProcessedFiles folder');
if isequal(preprocdir,0), disp('Canceled: no reports were written.'), return, end
foldersOnly=@(d) d([d.isdir] & ~startsWith({d.name},'.'));   % not the compiled .mat file or the .csv reports
currdir=foldersOnly(dir(strcat(preprocdir,filesep,dataprefix,'*')));
if length(currdir)<1
    error(['ERROR: No data files found with ',dataprefix,' prefix']);
end

%% Make all folders active in your path
thisFile = mfilename('fullpath'); if isempty(thisFile), thisFile = matlab.desktop.editor.getActiveFilename; end   % Run Section may leave mfilename empty
addpath(genpath(fileparts(fileparts(thisFile))));   % the whole toolbox (the old folder names here no longer existed)

%% Get scan names
[~, ~,snames] = countScans(currdir, dataprefix, hyperscan, numscans, IDlength);  

numSubs=length(currdir);

%% Run channel loss check
if hyperscan
    qatable1a = array2table(cell(1,2));
    qatable1a.Properties.VariableNames={'Dyad','subjname'};
else
    qatable1a = array2table(cell(1,1));
    qatable1a.Properties.VariableNames={'subjname'};
end
qatable1b = array2table(zeros(1,length(snames)));
qatable1b.Properties.VariableNames=snames;
qatable1 = [qatable1a qatable1b];
qatable_copy = qatable1;

chtable1a = array2table((1:channelnum)');
chtable1a.Properties.VariableNames={'channelnum'};
chtable1b = array2table(zeros(channelnum,length(snames)));
chtable1b.Properties.VariableNames=snames;
chtable1 = [chtable1a chtable1b];
    
fprintf('\n\t Generating data quality reports ...\n')
    reverseStr = '';
if hyperscan
    for i=1:numSubs
        msg = sprintf('\n\t group number %d/%d ...',i,length(currdir));
        fprintf([reverseStr,msg]);
        reverseStr = repmat(sprintf('\b'),1,length(msg));

        group=currdir(i).name;
        groupdir=foldersOnly(dir(strcat(preprocdir,filesep,group,filesep,dataprefix,'*')));
        
        for j=1:length(groupdir)
            subjname = groupdir(j).name;
            subjnamelength = length(subjname);
            qatable_copy.subjname{1} = subjname;
            qatable_copy.Dyad{1} = group;
            qatable1 = [qatable1; qatable_copy];
            subjdir = foldersOnly(dir(strcat(preprocdir,filesep,group,filesep,subjname,filesep,dataprefix,'*')));
            
            if multiscan
                for k=1:length(subjdir)
                    scanname = subjdir(k).name;
                    currscan = snames(k);
                    scandir = dir(strcat(preprocdir,filesep,group,filesep,subjname,filesep,scanname,filesep,'*_nonoisych.mat'));
                    if ~isempty(scandir)
                        load(fullfile(scandir(1).folder,scandir(1).name),'z_oxy')
                        goodchannels = ~isnan(z_oxy(1,:));
                    if numel(goodchannels)~=channelnum, error('channelnum is %d, but the recordings have %d channels; correct it at the top of this script', channelnum, numel(goodchannels)); end
                        sumgoodchannels = sum(goodchannels);
                        qatable1.(currscan{1})(end) = sumgoodchannels;
                        chtable1.(currscan{1})(:) = chtable1.(currscan{1})(:) + goodchannels';
                    end
                end
                       
            else  
                scandir = dir(strcat(preprocdir,filesep,group,filesep,subjname,filesep,'**',filesep,'*_nonoisych.mat'));   % also when the scan has its own folder
                currscan = snames(1);
                if ~isempty(scandir)
                    load(fullfile(scandir(1).folder,scandir(1).name),'z_oxy') 
                    goodchannels = ~isnan(z_oxy(1,:));
                    if numel(goodchannels)~=channelnum, error('channelnum is %d, but the recordings have %d channels; correct it at the top of this script', channelnum, numel(goodchannels)); end
                    sumgoodchannels = sum(goodchannels);
                    qatable1.(currscan{1})(end) = sumgoodchannels;
                    chtable1.(currscan{1})(:) = chtable1.(currscan{1})(:) + goodchannels';
                end
            end
        end
    end
else
    for i=1:numSubs
        msg = sprintf('\n\t subject number %d/%d ...',i,length(currdir));
        fprintf([reverseStr,msg]);
        reverseStr = repmat(sprintf('\b'),1,length(msg));
        subjname = currdir(i).name;
        subjnamelength = length(subjname);
        qatable_copy.subjname{1} = subjname;
        qatable1 = [qatable1; qatable_copy];
        subjdir = foldersOnly(dir(strcat(preprocdir,filesep,subjname,filesep,dataprefix,'*')));

        if multiscan
            for k=1:length(subjdir)
                scanname = subjdir(k).name;
                currscan = snames(k);
                scandir = dir(strcat(preprocdir,filesep,subjname,filesep,scanname,filesep,'*_nonoisych.mat'));
                if ~isempty(scandir)
                    load(fullfile(scandir(1).folder,scandir(1).name),'z_oxy')
                    goodchannels = ~isnan(z_oxy(1,:));
                    if numel(goodchannels)~=channelnum, error('channelnum is %d, but the recordings have %d channels; correct it at the top of this script', channelnum, numel(goodchannels)); end
                    sumgoodchannels = sum(goodchannels);
                    qatable1.(currscan{1})(end) = sumgoodchannels;
                    chtable1.(currscan{1})(:) = chtable1.(currscan{1})(:) + goodchannels';
                end
            end
                       
        else  
            scandir = dir(strcat(preprocdir,filesep,subjname,filesep,'**',filesep,'*_nonoisych.mat'));   % also when the scan has its own folder
            currscan = snames(1);
            if ~isempty(scandir)
                load(fullfile(scandir(1).folder,scandir(1).name),'z_oxy') 
                goodchannels = ~isnan(z_oxy(1,:));
                    if numel(goodchannels)~=channelnum, error('channelnum is %d, but the recordings have %d channels; correct it at the top of this script', channelnum, numel(goodchannels)); end
                sumgoodchannels = sum(goodchannels);
                qatable1.(currscan{1})(end) = sumgoodchannels;
                chtable1.(currscan{1})(:) = chtable1.(currscan{1})(:) + goodchannels';
            end
        end
    end
end

qatable1(1,:)=[];   % the empty row the table was started with
qaoutpath_noisy=strcat(preprocdir,filesep,'QAreport_allsubj_channelskept.csv');
writetable(qatable1,qaoutpath_noisy,'Delimiter',',');

choutpath_noisy=strcat(preprocdir,filesep,'QAreport_allch_channelskept.csv');
writetable(chtable1,choutpath_noisy,'Delimiter',',');

clear

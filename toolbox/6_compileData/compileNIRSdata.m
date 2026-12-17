%Compiles the dyadic data for n scans.
%NOTE: Even if you don't have the scan make sure you have an empty folder
%so the script does not error out.
%Compiles your choice of channel rejection from preprocessing (i.e. ch_reject):
%   1 = all channels (_preprocessed.mat), 2 = noisy channels removed (_preprocessed_nonoisych.mat).
%   Option 3 (noisy and uncertain channels removed, _preprocessed_nouncertainch.mat) was removed on 2026-12-02 together with
%   the uncertain-channel check. The file is chosen by its name, not by its position in the folder.

%
% Triggers: every trigger code is kept. 'triggers' (single subjects) or 'triggers1', 'triggers2', ... (groups) is time x code x
% subject (or group), and the table 'triggerCodes' says which code each column holds (code = the number, NaN when the trigger has a
% text name; label). The columns are the same for every subject and scan, so a code that a scan does not have is a column of zeros.

function [deoxy3D,oxy3D]= compileNIRSdata(preprocdir,dataprefix,hyperscan,ch_reject,numscans,zdim,snames)
checkChReject(ch_reject);

%find all of the preprocessed folders
currdir=listFolders(preprocdir,dataprefix);   % folders only: not an earlier _compile.mat or the .csv reports
trig={};   % triggers of every scan, (scan, subject in group, group or subject)

if length(numscans) < 2
    numscans=1:numscans;
end

if hyperscan
    nSubs=length(listFolders(strcat(preprocdir,filesep,currdir(1).name),dataprefix));
    
    for sj=1:nSubs
        subN=strcat('sub',num2str(sj));
        tN=strcat('t',num2str(sj));
        sN=strcat('triggers',num2str(sj));
        auxN=strcat('aux',num2str(sj));

        sk=1;
        for sc=numscans
            oxyC=nan(1,1,length(currdir)); deoxyC=nan(1,1,length(currdir));
            tC=nan(1,1,length(currdir)); auxC=nan(1,1,length(currdir));         
    
            for i=1:length(currdir)
                dyad=currdir(i).name; %define dyad
                dyaddir=listFolders(strcat(preprocdir,filesep,dyad),dataprefix);
                subject=dyaddir(sj).name;
                
                if numscans==1
                    subfiles=oneScanFiles(strcat(dyaddir(sj).folder,filesep,subject),dataprefix);
                else
                    subfolder=listFolders(strcat(dyaddir(sj).folder,filesep,subject),dataprefix); 
                    subfiles=dir(strcat(subfolder(sc).folder,filesep,subfolder(sc).name,filesep,'*.mat'));
                end
                
                if ~isempty(subfiles) %In case you are missing scans
                    if zdim && ~isempty(subfiles) %In case you are missing scans
                        load(strcat(pickOutput(subfiles,ch_reject)),'z_oxy','z_deoxy','t','samprate','aux')
                        deoxyC(1:length(z_deoxy),1:width(z_deoxy),i)=z_deoxy;
                        oxyC(1:length(z_oxy),1:width(z_oxy),i)=z_oxy;
                    elseif ~zdim && ~isempty(subfiles)
                        load(strcat(pickOutput(subfiles,ch_reject)),'oxy','deoxy','t','samprate','aux')
                        deoxyC(1:length(deoxy),1:width(deoxy),i)=deoxy;
                        oxyC(1:length(oxy),1:width(oxy),i)=oxy;
                    end

                    if exist('aux','var')
                        if ~sum(aux)==0
                            if numel(size(aux))>=3
                                [~,~,d]=size(aux);
                                newAux=[];
                                for ax=1:d
                                    newAux=[newAux,aux(:,:,ax)];
                                end
                                auxC(1:length(aux),1:width(newAux),i)=newAux;
                            else
                                auxC(1:length(aux),1:width(aux),i)=aux;
                            end
                        end
                    end

                    tC(1:length(t),1,i)=t;
                    trig{sk,sj,i}=outputTriggers(pickOutput(subfiles,ch_reject));
                end
            end  
            deoxy3D(sk).name=snames{sk};
            deoxy3D(sk).(subN)=deoxyC;
            deoxy3D(sk).(tN)=tC;
            deoxy3D(sk).(sN)=[];   % filled below, when every code in the study is known
    
            oxy3D(sk).name=snames{sk};
            oxy3D(sk).(subN)=oxyC;
            oxy3D(sk).(tN)=tC;
            oxy3D(sk).(sN)=[];   % filled below, when every code in the study is known

            if ~isempty(auxC)
                oxy3D(sk).(auxN)=auxC;
                deoxy3D(sk).(auxN)=auxC;
            end

            if sj==max(nSubs)
                deoxy3D(sk).samprate=samprate;
                oxy3D(sk).samprate=samprate;
            end
            sk=sk+1;
        end
    end
else
    sk=1;
    for sc=numscans
        oxyC=nan(1,1,1); deoxyC=nan(1,1,1);
        tC=nan(1,1,1); auxC=nan(1,1,1);   
    
        for i=1:length(currdir)
            subject=currdir(i).name; %define subject
     
            if numscans==1
                subfiles=oneScanFiles(strcat(preprocdir,filesep,subject),dataprefix);
            else
                subfolder=listFolders(strcat(preprocdir,filesep,subject),dataprefix);
                subfiles=dir(strcat(subfolder(1).folder,filesep,subfolder(sc).name,filesep,'*.mat'));
            end
                
            if isempty(subfiles), continue, end   % no output for this subject: leave it empty (it used to get the previous subject's triggers)
            if ~isempty(subfiles)
                if zdim
                    load(strcat(pickOutput(subfiles,ch_reject)),'z_oxy','z_deoxy','t','samprate','aux') 
                    deoxyC(1:length(z_deoxy),1:width(z_deoxy),i)=z_deoxy;
                    oxyC(1:length(z_oxy),1:width(z_oxy),i)=z_oxy;
                else
                    load(strcat(pickOutput(subfiles,ch_reject)),'oxy','deoxy','t','samprate','aux') 
                    deoxyC(1:length(deoxy),1:width(deoxy),i)=deoxy;
                    oxyC(1:length(oxy),1:width(oxy),i)=oxy;
                end
            end
                
            if exist('aux','var')
                aux=reshape(aux,length(aux),[]);
                auxC(1:length(aux),1:width(aux),i)=aux;
            end
            if exist('t','var')
                tC(1:length(t),1,i)=t';
            end
            trig{sk,1,i}=outputTriggers(pickOutput(subfiles,ch_reject));
        end
        deoxy3D(sk).name=snames{sk};
        deoxy3D(sk).subdata=deoxyC;
        deoxy3D(sk).t=tC;
        deoxy3D(sk).triggers=[];   % filled below, when every code in the study is known
      
        oxy3D(sk).name=snames{sk};
        oxy3D(sk).subdata=oxyC;
        oxy3D(sk).t=tC;
        oxy3D(sk).triggers=[];   % filled below, when every code in the study is known

        if ~isempty(auxC) 
            deoxy3D(sk).aux=auxC;
            oxy3D(sk).aux=auxC;
        end

        deoxy3D(sk).samprate=samprate;
        oxy3D(sk).samprate=samprate;
    
        sk=sk+1;
    end  
end

[deoxy3D,oxy3D]=addTriggers(deoxy3D,oxy3D,trig,hyperscan,{currdir.name});

% Output files of a subject with one scan: directly in the subject's folder, or in that scan's own folder (SUBJECT/SCAN).
function f = oneScanFiles(folder, prefix)
    f = dir(fullfile(folder, [prefix '*.mat']));
    if isempty(f)
        d = dir(folder); d = d([d.isdir] & ~startsWith({d.name}, '.'));
        if isscalar(d), f = dir(fullfile(folder, d.name, '*.mat')); end
    end


% Subfolders whose name starts with prefix (a blank prefix lists all of them).
function d = listFolders(parent, prefix)
    d = dir(strcat(parent, filesep, prefix, '*'));
    d = d([d.isdir] & ~startsWith({d.name}, '.'));


% Triggers of one output file: s, and the code and label of each of its columns. Outputs written since 2026-12-16 say what the columns
% are (triggerColumns); for earlier ones the labels come from the events table, or else the columns are known by number only.
function T = outputTriggers(file)
    v = who('-file', file);
    L = load(file, 's', v{ismember(v, {'triggerColumns', 'events'})});
    s = L.s; n = size(s, 2);
    code = nan(n, 1); label = "s column " + (1:n)';
    if isfield(L, 'triggerColumns') && height(L.triggerColumns) == n
        code = L.triggerColumns.code; label = L.triggerColumns.label;
    elseif isfield(L, 'events')
        [r, c] = find(s ~= 0); [~, o] = sort(r); c = c(o);          % the order of the rows of events
        if height(L.events) == numel(c), label(c) = string(L.events.trial_type); end
        isCode = startsWith(label, "code "); code(isCode) = str2double(extractAfter(label(isCode), "code "));
    end
    key = string(code); key(isnan(code)) = label(isnan(code));
    T = struct('s', s, 'code', code(:), 'label', label(:), 'key', key(:));


% Adds the trigger fields: one column per code found anywhere in the study (numbers first, in order, then text names).
function [deoxy3D, oxy3D] = addTriggers(deoxy3D, oxy3D, trig, hyperscan, tops)
    nTop = numel(tops);
    C = table(zeros(0, 1), strings(0, 1), strings(0, 1), 'VariableNames', {'code', 'label', 'key'});
    for k = 1:numel(trig)
        if isempty(trig{k}), continue, end
        used = any(trig{k}.s ~= 0, 1)';
        C = [C; table(trig{k}.code(used), trig{k}.label(used), trig{k}.key(used), 'VariableNames', C.Properties.VariableNames)]; %#ok<AGROW>
    end
    C.plain = C.label == "code " + C.key;                           % a label from the study design is preferred over 'code N'
    C.num = C.code; isCol = startsWith(C.key, "s column ");
    C.num(isCol) = str2double(extractAfter(C.key(isCol), "s column "));   % column 10 after column 2
    C = sortrows(C, {'num', 'key', 'plain'}); [~, first] = unique(C.key, 'stable'); C = C(first, :);
    if isempty(C), codes = table(NaN, "none", 'VariableNames', {'code', 'label'}); else, codes = C(:, {'code', 'label'}); end

    differ = strings(0, 1);
    for sk = 1:numel(oxy3D)
        N = []; who = strings(0, 1);                                % triggers per code of every recording of this scan
        for sj = 1:size(trig, 2)
            if hyperscan, f = strcat('triggers', num2str(sj)); else, f = 'triggers'; end
            these = cell(1, nTop);
            for i = 1:min(nTop, size(trig, 3)), if sk <= size(trig, 1), these{i} = trig{sk, sj, i}; end, end
            nT = max([1, cellfun(@(x) size(x.s, 1), these(~cellfun(@isempty, these)))]);
            X = zeros(nT, height(codes), nTop);
            for i = 1:nTop
                who(end+1, 1) = tops{i}; if hyperscan, who(end) = who(end) + " subject " + sj; end %#ok<AGROW>
                if isempty(these{i}), X(1, :, i) = NaN; N(end+1, :) = nan(1, height(codes)); continue, end %#ok<AGROW> % scan missing
                [has, col] = ismember(these{i}.key, C.key);
                X(1:size(these{i}.s, 1), col(has), i) = these{i}.s(:, has);
                N(end+1, :) = sum(X(:, :, i) ~= 0, 1); %#ok<AGROW>
            end
            oxy3D(sk).(f) = X; deoxy3D(sk).(f) = X;
        end
        oxy3D(sk).triggerCodes = codes; deoxy3D(sk).triggerCodes = codes;
        names = string(codes.code); names(isnan(codes.code)) = codes.label(isnan(codes.code));
        msg = triggerConsistency(N, names); k = msg ~= "";
        differ = [differ; "  " + oxy3D(sk).name + ", " + who(k) + ": " + msg(k)]; %#ok<AGROW>
    end
    if ~isempty(differ)
        warning('compileNIRSdata:triggersDiffer', 'The triggers are not the same for every subject:\n%s\nIf that is not expected, check the recordings with 0_checkData/checkStudy.m.', strjoin(differ, newline));
    end


% Path of the output file for this channel-rejection level, chosen by name (the folder may also hold _nouncertainch files from
% runs before 2026-12-02, quality reports and other files, so the position in the listing is not reliable).
function f = pickOutput(subfiles, ch_reject)
    sfx = {'_preprocessed.mat', '_preprocessed_nonoisych.mat'};
    k = find(endsWith({subfiles.name}, sfx{ch_reject}), 1);
    if isempty(k)
        error('compileNIRSdata:noOutput', 'No *%s file in %s', sfx{ch_reject}, subfiles(1).folder);
    end
    f = fullfile(subfiles(k).folder, subfiles(k).name);


function checkChReject(ch_reject)
    if isequal(ch_reject, 3)
        error('compileNIRSdata:chReject', ['ch_reject = 3 (noisy and uncertain channels removed) is no longer available: the uncertain-channel ' ...
            'check and its _nouncertainch output were removed on 2026-12-02. Use 2 (noisy channels removed).']);
    elseif ~ismember(ch_reject, [1 2])
        error('compileNIRSdata:chReject', 'ch_reject must be 1 (all channels) or 2 (noisy channels removed); got %s.', mat2str(ch_reject));
    end


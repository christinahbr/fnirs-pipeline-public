function [scanCount, scannames, snames] = countScans(currdir, dataprefix, hyper, numscans, IDlength)
currdir=foldersOnly(currdir);
rdir=currdir(1).folder;

if length(numscans) < 2
    numscans=1:numscans;
end

if hyper
    scanCount=zeros(length(currdir),2); %If more than two it will adjust
    scannames = cell(length(currdir),length(numscans),2);
    for g=1:length(currdir)
        group=currdir(g).name;  
        groupdir=foldersOnly(dir(strcat(rdir,filesep,group,filesep,dataprefix,'*')));
    
        for p=1:length(groupdir)
            subjname = groupdir(p).name;
            subjdir = foldersOnly(dir(strcat(rdir,filesep,group,filesep,subjname,filesep,dataprefix,'*')));     
            scanCount(g,p)=length(subjdir);

            if length(numscans)==1
                scannames(g,1,p) = {subjname};
            else
                sk=1;
                for k=numscans
                    scanname = subjdir(k).name;
                    scannames(g,sk,p)={scanname};
                    sk=sk+1;
                end
            end
        end
    end

    %for the names of scans based on first subject
    snames = cell(width(scannames),1,1);
    for s=1:width(scannames)
        sc=scannames{1,s};
        sc=sc(length(dataprefix)+IDlength+1:end);
        snames(s,1)={sc};
    end
else
    scanCount=zeros(length(currdir),1);
    scannames = cell(length(currdir),length(numscans));
    if length(numscans)==1
        for k=1:length(currdir)
            scanname = currdir(k).name;
            scannames(k,1)={scanname};
            datadir=strcat(currdir(k).folder,filesep,currdir(k).name);
            if ~isempty(datadir)
                scanCount(k,1)=1;
            end
        end
    else
        for p=1:length(currdir)
            subjname = currdir(p).name;
            subjdir = foldersOnly(dir(strcat(rdir,filesep,subjname,filesep,dataprefix,'*')));
            scanCount(p,1)=length(subjdir);
    
            for k=1:length(subjdir)
                scanname = subjdir(k).name;
                scannames(p,k)={scanname};
            end
        end
    end

    %for the names of scans based on first subject
    snames=cell(width(scannames),1);
    for s=1:width(scannames)
        sc=scannames{1,s};
        sc=sc(length(dataprefix)+IDlength+1:end);
        snames(s,1)={sc};
    end
end

% The scan names become table columns, so none may be empty or repeated. A name is empty when nothing is left after removing the prefix
% and IDlength characters: then use the scan folder's whole name, or 'scan1' when each subject has one scan (the folder name would be
% the first subject's).
for s=1:numel(snames)
    if isempty(snames{s})
        if isscalar(snames), snames{s}='scan1'; else, snames{s}=scannames{1,s}; end
    end
end
snames=matlab.lang.makeUniqueStrings(snames);


% Data folders only: not '.', '..', files or the pipeline's own output folders.
function d = foldersOnly(d)
    d = d([d.isdir] & ~startsWith({d.name}, '.') & ~ismember(lower({d.name}), {'preprocessedfiles', 'trigger_check', 'derivatives'}));

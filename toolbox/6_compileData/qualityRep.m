
[~,numscans]=size(oxy3D);
if hyperscan
    % One field per position in the group (sub1, sub2, ...): dyads, triads or larger groups.
    subFields = fieldnames(oxy3D); subFields = subFields(~cellfun(@isempty, regexp(subFields, '^sub\d+$', 'once')));
    subFields = sort_nat_sub(subFields);
    nPos = numel(subFields);
    [~,numchannels,nsubs]=size(oxy3D(1).(subFields{1}));

    lostChans=zeros(numchannels,numscans);
    lostSubChans=nan(nsubs*nPos,numscans);
    for qrPos=1:nPos
        lostsubxch=nan(nsubs,numchannels,numscans);
        for sc=1:numscans
            qrX = oxy3D(sc).(subFields{qrPos});
            lostChans(:,sc)=lostChans(:,sc)+sum(isnan(qrX(1,:,:)),3)';
            lostsubxch(:,:,sc)=reshape(isnan(qrX(1,:,:)), numchannels, nsubs)';
            lostSubChans((qrPos-1)*nsubs+(1:nsubs),sc)=reshape(sum(isnan(qrX(1,:,:)),2), nsubs, 1);
        end
        for sc=1:numscans
            oxy3D(sc).(['lostsubxch' num2str(qrPos)])=lostsubxch(:,:,sc);
            deoxy3D(sc).(['lostsubxch' num2str(qrPos)])=lostsubxch(:,:,sc);
        end
    end
    Channel=1:numchannels; Channel=Channel';
    lostChans=array2table(lostChans,'VariableNames',snames);
    lostChans=[array2table(Channel),lostChans];

    Group=repmat((1:nsubs)',nPos,1);
    Subject=repelem((1:nPos)',nsubs);
    lostSubChans=array2table(lostSubChans,'VariableNames',snames);
    if nPos==2, groupName='Dyad'; else, groupName='Group'; end   % 'Dyad' as in fNIRSpreProcessing's reports
    lostSubChans=[array2table(Group,'VariableNames',{groupName}),array2table(Subject),lostSubChans];
else
    [~,numchannels,nsubs]=size(oxy3D(1).subdata);
    lostChans=zeros(numchannels,numscans);
    lostSubChans=nan(nsubs,numscans);
    lostsubxch=nan(nsubs,numchannels,numscans);

    for sc=1:numscans
        lostChans(:,sc)=sum(isnan(oxy3D(sc).subdata(1,:,:)),3)';
        lostsubxch(:,:,sc)=squeeze(isnan(oxy3D(sc).subdata(1,:,:)))';
        lostSubChans(:,sc)=squeeze(sum(isnan(oxy3D(sc).subdata(1,:,:))));
    end
    Channel=1:numchannels; Channel=Channel';
    lostChans=array2table(lostChans,'VariableNames',snames);
    lostChans=[array2table(Channel),lostChans];

    Subject=1:nsubs;Subject=Subject';
    lostSubChans=array2table(lostSubChans,'VariableNames',snames);
    lostSubChans=[array2table(Subject),lostSubChans];

    for sc=1:numscans
        oxy3D(sc).lostsubxch=lostsubxch(:,:,sc);
        deoxy3D(sc).lostsubxch=lostsubxch(:,:,sc);
    end
end

if ch_reject==1
    qaoutpaths=strcat(preprocdir,filesep,'QAreport_allsubj_allchannels.csv');
    qaoutpath=strcat(preprocdir,filesep,'QAreport_allchans_allchannels.csv');
elseif ch_reject==2
    qaoutpaths=strcat(preprocdir,filesep,'QAreport_allsubj_cleanchannels.csv');
    qaoutpath=strcat(preprocdir,filesep,'QAreport_allchans_cleanchannels.csv');
else   % option 3 (noisy and uncertain channels removed) was removed on 2026-12-02
    error('qualityRep:chReject', 'ch_reject must be 1 (all channels) or 2 (noisy channels removed); got %s.', mat2str(ch_reject));
end
writetable(lostChans,qaoutpath,'Delimiter',',');
writetable(lostSubChans,qaoutpaths,'Delimiter',',');

function f = sort_nat_sub(f)
    % sub1, sub2, ..., sub10 in numeric order
    [~, k] = sort(cellfun(@(x) str2double(x(4:end)), f)); f = f(k);
end

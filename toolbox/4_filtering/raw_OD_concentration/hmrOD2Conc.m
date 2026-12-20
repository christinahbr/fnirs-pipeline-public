% dc = hmrOD2Conc( dod, SD, ppf )
%
% UI NAME:
% OD_to_Conc
%
% dc = hmrOD2Conc( dod, SD, ppf )
% Convert OD to concentrations
%
% INPUTS:
% dod: the change in OD (#time points x #channels)
% SD:  the SD structure. The unit of the positions (mm, cm or m) comes from
%      probeUnitScale, which reads SD.SpatialUnit and checks it against the
%      channel lengths.
% ppf: partial pathlength factors for each wavelength. If there are 2
%      wavelengths of data, then this is a vector ot 2 elements.
%      Typical value is ~6 for each wavelength if the absorption change is 
%      uniform over the volume of tissue measured. To approximate the
%      partial volume effect of a small localized absorption change within
%      an adult human head, this value could be as small as 0.1.
%
% OUTPUTS:
% dc: the concentration data (#time points x 3 x #SD pairs
%     3 concentrations are returned (HbO, HbR, HbT)
%

function dc = hmrOD2Conc( dod, SD, ppf )

nWav = length(SD.Lambda);
ml = SD.MeasList;

if length(ppf)~=nWav
    errordlg('The length of PPF must match the number of wavelengths in SD.Lambda');
    dc = zeros(size(dod,1),3,length(find(ml(:,4)==1)));
    return
end

nTpts = size(dod,1);

e = GetExtinctions( SD.Lambda );
[~, unit] = probeUnitScale(SD); % the unit the positions are really in (mm, cm or m), as used to find short channels
if strcmp(unit,'mm')
    e = e(:,1:2) / 10; % convert from /cm to /mm
elseif strcmp(unit,'cm')
    e = e(:,1:2) ;
elseif strcmp(unit,'m')
    e = e(:,1:2) * 100; % convert from /cm to /m
end
einv = inv( e'*e )*e';

lst = find( ml(:,4)==1 );
if all(vecnorm(SD.SrcPos(ml(lst,1),:)-SD.DetPos(ml(lst,2),:),2,2)==0)
    error('hmrOD2Conc:noPositions','Every channel has zero length, so the probe positions are missing. Add a probeInfo file or SD_fix.mat (see README).');
end
for idx=1:length(lst)
    idx1 = lst(idx);
    idx2 = find( ml(:,4)>1 & ml(:,1)==ml(idx1,1) & ml(:,2)==ml(idx1,2) );
    rho = norm(SD.SrcPos(ml(idx1,1),:)-SD.DetPos(ml(idx1,2),:));
    dc(:,:,idx) = ( einv * (dod(:,[idx1 idx2'])./(ones(nTpts,1)*rho*ppf))' )';
end
dc(:,3,:) = dc(:,1,:) + dc(:,2,:);

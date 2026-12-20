% [shortCh, shortMeas] = findShortChannels(SD, threshMM)
%
% Short channels of a probe: channels shorter than threshMM (positions converted to mm with probeUnitScale), plus any channel on a
% detector the recording lists as short (NIRScout .hdr ShortDetIndex, copied to SD.ShortDetIndex). If every position is zero, the
% geometry is unknown and only listed detectors count. shortCh = channel numbers (order of unique source-detector pairs, wavelength 1);
% shortMeas = MeasList rows of those channels (both wavelengths). Used by fNIRSFilterPipeline and fnirsQualityReport, so the quality
% report labels channels exactly as the short-channel regression uses them (separate file since 2026-11-01).
function [shortCh, shortMeas] = findShortChannels(SD, threshMM)
    unitScale = probeUnitScale(SD);                 % -> mm (mm / cm / m, inferred if SpatialUnit is missing or wrong)
    shortDet = [];                                  % detectors the recording itself lists as short (NIRScout .hdr ShortDetIndex)
    if isfield(SD,'ShortDetIndex'), shortDet = SD.ShortDetIndex(:)'; end
    link = SD.MeasList(SD.MeasList(:,4)==1, 1:2);
    distMM = zeros(size(link,1),1);
    for i = 1:size(link,1)
        distMM(i) = norm(SD.SrcPos(link(i,1),:) - SD.DetPos(link(i,2),:)) * unitScale;
    end
    if all(distMM == 0)                             % positions missing (all zero): the geometry says nothing, so only listed detectors count
        shortCh = find(ismember(link(:,2), shortDet))';
    else
        shortCh = find(distMM < threshMM | ismember(link(:,2), shortDet))';
    end
    shortMeas = [];
    for c = shortCh
        shortMeas = [shortMeas; find(SD.MeasList(:,1)==link(c,1) & SD.MeasList(:,2)==link(c,2))]; %#ok<AGROW>
    end
    shortMeas = shortMeas';
end

% [scale, unit, note] = probeUnitScale(SD)
%
% Factor that converts the probe positions in SD (SrcPos/DetPos) to millimetres, so short channels can be found with one
% threshold whatever the file stores. Files differ: Aurora .nirs and .snirf files store mm, NIRx probeInfo files (used for
% NIRScout / NIRSport1 data) store cm, and the SNIRF standard also allows m; older .nirs files may have no SpatialUnit at all.
%
% SD.SpatialUnit is used when it gives a plausible median channel length (10-80 mm; fNIRS channels are ~30 mm). Otherwise the
% unit is inferred from the distances (the one of mm / cm / m that makes the median plausible) and the reason is returned in
% `note` (and shown as a warning when the stated unit was contradicted).
function [scale, unit, note] = probeUnitScale(SD)
    scales = struct('mm', 1, 'cm', 10, 'm', 1000);
    note = '';
    unit = '';
    if isfield(SD, 'SpatialUnit') && ~isempty(SD.SpatialUnit), unit = lower(strtrim(char(SD.SpatialUnit))); end
    link = SD.MeasList(SD.MeasList(:, 4) == 1, 1:2);
    dist = arrayfun(@(i) norm(SD.SrcPos(link(i, 1), :) - SD.DetPos(link(i, 2), :)), 1:size(link, 1));
    med = median(dist(dist > 0));
    plausible = @(s) ~isempty(med) && med * s >= 10 && med * s <= 80;
    if isfield(scales, unit) && plausible(scales.(unit))
        scale = scales.(unit); return
    end
    for u = {'mm', 'cm', 'm'}
        if plausible(scales.(u{1}))
            if isempty(unit)
                note = sprintf('SD has no SpatialUnit; positions read as %s (median channel length %.3g)', u{1}, med);
            else
                note = sprintf('SD.SpatialUnit is ''%s'' but the median channel length (%.3g) only makes sense in %s; using %s', unit, med, u{1}, u{1});
                warning('probeUnitScale:unitMismatch', '%s', note);
            end
            unit = u{1}; scale = scales.(unit); return
        end
    end
    % no unit gives a plausible length (e.g. all positions zero): keep the stated unit, default mm
    if isfield(scales, unit), scale = scales.(unit); else, unit = 'mm'; scale = 1; end
    note = sprintf('channel lengths (median %.3g) are implausible in any unit; positions read as %s', med, unit);
end

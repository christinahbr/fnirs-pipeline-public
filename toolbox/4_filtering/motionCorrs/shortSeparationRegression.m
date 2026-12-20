% [dout, info] = shortSeparationRegression(dod, SD, threshMM, excludeBadShort, fallbackToNextShort)
%
% Short-separation regression (Saager & Berger, 2005; Scholkmann et al., 2014; nearest short channel: Gagnon et al., 2012). For each
% long channel and wavelength, over the whole recording: AC = AL - alpha * AS, with alpha = dot(AS, AL) / dot(AS, AS), the least-squares
% weight of the short channel AS on the long channel AL. AS comes from the short channel whose midpoint is nearest the long channel's.
%
% Based on hmrSSR.m by NIRx Medical Technologies (support@nirx.net), which uses the same method and which earlier versions of this
% pipeline used; results are identical on the recordings compared. Rewritten without its block-by-block mode, with bad short channels
% excluded, and with short channels found by findShortChannels.
%
% When the nearest short channel is unusable (inactive in SD.MeasListAct with excludeBadShort, or flat):
%   fallbackToNextShort = true (default, decided 2026-12-07): use the nearest USABLE short channel instead, as Homer3's
%       nearest-channel option does. Reasoning: leaving those long channels uncorrected (about 6% of long channels in a 467-recording
%       study) keeps their scalp signal in the data, and scalp hemodynamics are largely shared across the head (short channels
%       correlate 0.69-0.92; Wyser et al., 2020), so a more distant short channel still removes the shared part.
%   fallbackToNextShort = false: leave that long channel uncorrected. Gagnon et al. (2012) found the benefit of a short channel
%       falls with its distance from the long channel (useful within about 1.5 cm); on a 40-long / 8-short cap every fallback is
%       more than 15 mm away (median about 70 mm), so this keeps every correction as local as the cap allows, and keeps each long
%       channel's regressor the same across sessions.
%   The short channel each long channel used and its distance are recorded (refShort, refDistMM), so readers can see how local
%   the correction was.
%
% dod                 : optical density, time x measurements in the order of SD.MeasList
% threshMM            : channels shorter than this are short (findShortChannels; also detectors listed in SD.ShortDetIndex)
% excludeBadShort     : true = short channels inactive in SD.MeasListAct are not used as regressors
% fallbackToNextShort : see above (default true)
% info                : shortUsed, shortExcluded (channel numbers), refShort (1 x channels, the short channel each long channel used;
%                       NaN = none), refDistMM (1 x channels, centre-to-centre distance to that short channel in mm, via
%                       probeUnitScale), nearestShort (1 x channels, the geometrically nearest short channel), skippedLong (long
%                       channels left uncorrected because their nearest short channel was unusable), noRef (true if no short channel
%                       was usable; data returned unchanged)
function [dout, info] = shortSeparationRegression(dod, SD, threshMM, excludeBadShort, fallbackToNextShort)
    if nargin < 5 || isempty(fallbackToNextShort), fallbackToNextShort = true; end
    dout = dod;
    link = SD.MeasList(SD.MeasList(:, 4) == 1, 1:2);
    N = size(link, 1);
    mid = (SD.SrcPos(link(:, 1), :) + SD.DetPos(link(:, 2), :)) / 2;
    short = findShortChannels(SD, threshMM);
    bad = false(1, N);
    if excludeBadShort && isfield(SD, 'MeasListAct') && numel(SD.MeasListAct) == size(SD.MeasList, 1)
        for c = short
            bad(c) = any(SD.MeasListAct(SD.MeasList(:, 1) == link(c, 1) & SD.MeasList(:, 2) == link(c, 2)) == 0);
        end
    end
    for c = short                          % a flat short channel has nothing to regress on, even with excludeBadShort off
        m = SD.MeasList(:, 1) == link(c, 1) & SD.MeasList(:, 2) == link(c, 2);
        if ~all(sum(dod(:, m) .^ 2, 1) > 0), bad(c) = true; end
    end
    used = short(~bad(short));
    mmPerUnit = probeUnitScale(SD);                        % distances reported in mm (same unit check as findShortChannels)
    info = struct('shortUsed', used, 'shortExcluded', short(bad(short)), 'refShort', nan(1, N), 'refDistMM', nan(1, N), ...
                  'nearestShort', nan(1, N), 'skippedLong', [], 'fallbackToNextShort', logical(fallbackToNextShort), 'noRef', isempty(used));
    if isempty(used), return, end
    for L = setdiff(1:N, short)
        [~, k0] = min(vecnorm(mid(L, :) - mid(short, :), 2, 2)); info.nearestShort(L) = short(k0);
        if fallbackToNextShort
            [dk, k] = min(vecnorm(mid(L, :) - mid(used, :), 2, 2)); ref = used(k);
        elseif bad(short(k0))
            info.skippedLong(end+1) = L; continue
        else
            ref = short(k0); dk = norm(mid(L, :) - mid(ref, :));
        end
        info.refShort(L) = ref; info.refDistMM(L) = dk * mmPerUnit;
        for wl = 1:max(SD.MeasList(:, 4))
            mL = SD.MeasList(:, 1) == link(L, 1) & SD.MeasList(:, 2) == link(L, 2) & SD.MeasList(:, 4) == wl;
            mS = SD.MeasList(:, 1) == link(ref, 1) & SD.MeasList(:, 2) == link(ref, 2) & SD.MeasList(:, 4) == wl;
            AL = dod(:, mL); AS = dod(:, mS);
            dout(:, mL) = AL - (dot(AS, AL) / dot(AS, AS)) * AS;
        end
    end
end

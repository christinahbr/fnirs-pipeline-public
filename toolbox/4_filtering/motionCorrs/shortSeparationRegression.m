% [dout, info] = shortSeparationRegression(dod, SD, threshMM, excludeBadShort, fallbackToNextShort, regressor)
%
% Short-channel regression (Saager & Berger, 2005; Scholkmann et al., 2014; nearest short channel: Gagnon et al., 2012). For each
% long channel and wavelength, over the whole recording: AC = AL - alpha * AS, with alpha = dot(AS, AL) / dot(AS, AS), the least-squares
% weight of the short channel AS on the long channel AL. AS comes from the short channel whose midpoint is nearest the long channel's.
%
% Based on hmrSSR.m by NIRx Medical Technologies (support@nirx.net), which uses the same method and which earlier versions of this
% pipeline used; results are identical on the recordings compared. Rewritten without its block-by-block mode, with bad short channels
% excluded, and with short channels found by findShortChannels.
%
% regressor: how the scalp signal is built from the short channels (each option is one that published toolboxes use):
%   'nearest' (default)  the nearest short channel, as above (Homer3 hmrR_GLM flagNuisanceRMethod 0; MNE-NIRS short_channel_regression).
%   'correlated'         the usable short channel with the highest correlation with the long channel, chosen per wavelength (Homer3
%                        flagNuisanceRMethod 1, its default; Homer3 chooses on HbO and HbR, here the regression runs on optical density).
%   'mean'               the average of all usable short channels, per wavelength (Homer3 flagNuisanceRMethod 2; the mean regressor of
%                        Luke et al., 2021).
%   'pca'                principal components of all usable short channels, both wavelengths together, entered at once with a constant.
%                        Up to 6 components, as AnalyzIR's ShortDistanceFilter (maxnumcomp = 6), which AnalyzIR's Connectivity module
%                        uses before computing correlations. AnalyzIR fits the weights with AR-IRLS; here they are least squares.
%   For 'mean' and 'pca' every long channel gets the same regressor(s), so refShort and refDistMM are NaN and fallbackToNextShort does
%   not apply. For 'correlated', refShort is the choice for wavelength 1 and refShortWl has one row per wavelength.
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
function [dout, info] = shortSeparationRegression(dod, SD, threshMM, excludeBadShort, fallbackToNextShort, regressor)
    if nargin < 6 || isempty(regressor), regressor = 'nearest'; end
    regressor = lower(char(regressor));
    if ~ismember(regressor, {'nearest', 'correlated', 'mean', 'pca'})
        error('shortSeparationRegression:regressor', 'ssr.regressor must be "nearest", "correlated", "mean" or "pca" (got "%s")', regressor);
    end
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
                  'nearestShort', nan(1, N), 'skippedLong', [], 'fallbackToNextShort', logical(fallbackToNextShort), 'noRef', isempty(used), ...
                  'regressor', regressor, 'refShortWl', [], 'nComponents', NaN);
    if isempty(used), return, end
    if ~strcmp(regressor, 'nearest')
        [dout, info] = pooledRegression(dod, SD, link, mid, short, used, regressor, mmPerUnit, info); return
    end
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

function [dout, info] = pooledRegression(dod, SD, link, mid, short, used, regressor, mmPerUnit, info)
    dout = dod; N = size(link, 1); nWl = max(SD.MeasList(:, 4)); col = zeros(nWl, N);
    for c = 1:N
        for wl = 1:nWl, col(wl, c) = find(SD.MeasList(:, 1) == link(c, 1) & SD.MeasList(:, 2) == link(c, 2) & SD.MeasList(:, 4) == wl, 1); end
    end
    longCh = setdiff(1:N, short);
    if strcmp(regressor, 'pca')
        maxComp = 6; X = dod(:, reshape(col(:, used), 1, []));                 % ShortDistanceFilter: truncate to maxnumcomp, then orthonormalize
        if maxComp <= size(X, 2), [U, S, V] = svd(X, 'econ'); X = U(:, 1:maxComp) * S(1:maxComp, 1:maxComp) * V(:, 1:maxComp)'; end
        X = orth(X); info.nComponents = size(X, 2); X(:, end+1) = 1;
        Y = dod(:, reshape(col(:, longCh), 1, [])); dout(:, reshape(col(:, longCh), 1, [])) = Y - X * (X \ Y);
        return
    end
    if strcmp(regressor, 'correlated'), info.refShortWl = nan(nWl, N); end
    for wl = 1:nWl
        S = dod(:, col(wl, used));
        for L = longCh
            AL = dod(:, col(wl, L));
            if strcmp(regressor, 'mean')
                AS = mean(S, 2);
            else
                r = sum((S - mean(S, 1)) .* (AL - mean(AL)), 1) ./ sqrt(sum((S - mean(S, 1)).^2, 1) * sum((AL - mean(AL)).^2));
                [~, k] = max(r); AS = S(:, k); info.refShortWl(wl, L) = used(k);
                if wl == 1, info.refShort(L) = used(k); info.refDistMM(L) = norm(mid(L, :) - mid(used(k), :)) * mmPerUnit; end
            end
            dout(:, col(wl, L)) = AL - (dot(AS, AL) / dot(AS, AS)) * AS;
        end
    end
end

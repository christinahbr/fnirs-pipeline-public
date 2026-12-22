% [dN, tInc, svs, nSV, tInc0] = hmrMotionCorrectTPCA(dod, fs, SD, tIncMan, md, nSV, maxIter)
%
% Targeted PCA motion correction as published (Yucel, Selb, Cooper & Boas 2014, J Innov Opt Health Sci 7(2):1350066,
% doi:10.1142/S1793545813500661). Port of Homer3's hmrR_MotionCorrectPCArecurse and hmrR_MotionCorrectPCA
% (FuncRegistry/UserFunctions; same algorithm as Homer2's hmrMotionCorrectPCArecurse), written for a plain matrix
% instead of Homer3's data objects. Nothing in the algorithm was changed.
%
% Each pass: detect motion on the current data (any active channel, Homer's detector with the thresholds in md); stack
% the flagged samples of all active channels; remove the leading principal components whose cumulative variance stays
% below nSV; splice the corrected segments back so the series stays continuous. Passes repeat on the corrected data
% until no motion is detected or maxIter passes have run. Every active channel is corrected inside every flagged window.
%
% INPUT
%   dod     : optical density, T x nMeas. SD.MeasListAct marks active measurements.
%   fs      : sampling rate (Hz).
%   tIncMan : T x 1, 0 = manually excluded (use ones(T,1) for none).
%   md      : motion-detection settings (tMotion_s, tMask_s, stdThresh, ampThresh), e.g. P.motionDetection.
%   nSV     : <1 -> remove components up to this fraction of variance (Yucel et al. 2014: 0.97); >=1 -> number of components.
%   maxIter : maximum number of passes (Yucel et al. 2014: 3, "further iterations do not provide further improvement";
%             Homer3's default is 5).
% OUTPUT
%   dN corrected data; tInc motion left after the last pass (1 = clean); svs normalized singular values, one column per
%   pass; nSV number of components removed; tInc0 motion detected before the first pass.
%
% Two behaviours of the Homer code are kept on purpose, because they are part of the published method as implemented:
%   - When nSV < 1, the first pass converts it into a number of components, and later passes remove that same number.
%   - With nSV < 1, if the first component alone explains more than nSV of the variance, no component is removed.
function [dN, tInc, svs, nSV, tInc0] = hmrMotionCorrectTPCA(dod, fs, SD, tIncMan, md, nSV, maxIter)
    if isempty(tIncMan), tIncMan = ones(size(dod,1), 1); end
    tIncMan = tIncMan(:);
    dN = dod; svs = [];
    tInc = hmrMotionArtifactByChannel(dod, fs, SD, tIncMan, md.tMotion_s, md.tMask_s, md.stdThresh, md.ampThresh);
    tInc = tInc(:); tInc0 = tInc;
    ii = 0;
    while any(tInc == 0) && ii < maxIter
        ii = ii + 1;
        [dN, svsii, nSV] = pcaPass(dod, SD, tIncMan, tInc, nSV);
        tInc = hmrMotionArtifactByChannel(dN, fs, SD, tIncMan, md.tMotion_s, md.tMask_s, md.stdThresh, md.ampThresh);
        tInc = tInc(:);
        dod = dN;
        svs(:, ii) = svsii; %#ok<AGROW>
    end
    if ii == 0, nSV = 0; end
end

% One pass: Homer3 hmrR_MotionCorrectPCA for a single data block.
function [dN, svs, nSV] = pcaPass(d, SD, tIncMan, tIncAuto, nSV)
    dN = d; svs = [];
    tInc = tIncMan & tIncAuto;
    lstNoInc = find(tInc == 0);
    lstAct = find(SD.MeasListAct == 1);
    if isempty(lstNoInc)
        nSV = 0;
        return
    end
    y = d(lstNoInc, lstAct);
    if any(~isfinite(y(:))), error('hmrMotionCorrectTPCA:nonFinite', 'non-finite values in the motion segments of active channels'); end
    yo = y;
    c = y.' * y;
    [V, St] = svd(c);
    svs = diag(St) / sum(diag(St));
    svsc = cumsum(svs);
    if nSV < 1 && nSV > 0                       % number of components to remove variance up to nSV
        nSV = find(~(svsc < nSV), 1) - 1;
    end
    ev = zeros(size(svs, 1), 1);
    ev(1:nSV) = 1;
    ev = diag(ev);
    yc = yo - y * V * ev * V';

    % splice the corrected segments back (Homer3 code, unchanged)
    lstMs = find(diff(tInc) == -1);
    lstMf = find(diff(tInc) == 1);
    if isempty(lstMf), lstMf = length(tInc); end
    if isempty(lstMs), lstMs = 1; end
    if lstMs(1) > lstMf(1), lstMs = [1; lstMs]; end
    if lstMs(end) > lstMf(end), lstMf(end+1, 1) = length(tInc); end
    lstMb = lstMf - lstMs;
    for ii = 2:length(lstMb)
        lstMb(ii) = lstMb(ii-1) + lstMb(ii);
    end
    T = size(d, 1);
    for ii = 1:length(lstAct)
        jj = lstAct(ii);
        lst = (lstMs(1)):(lstMf(1)-1);
        if lstMs(1) > 1
            dN(lst, jj) = yc(1:lstMb(1), ii) - yc(1, ii) + dN(lst(1), jj);
        else
            dN(lst, jj) = yc(1:lstMb(1), ii) - yc(lstMb(1), ii) + dN(lst(end), jj);
        end
        for kk = 1:(length(lstMf)-1)
            lst = (lstMf(kk)-1):lstMs(kk+1);
            dN(lst, jj) = d(lst, jj) - d(lst(1), jj) + dN(lst(1), jj);
            lst = (lstMs(kk+1)):(lstMf(kk+1)-1);
            dN(lst, jj) = yc((lstMb(kk)+1):lstMb(kk+1), ii) - yc(lstMb(kk)+1, ii) + dN(lst(1), jj);
        end
        if lstMf(end) < T
            lst = (lstMf(end)-1):T;
            dN(lst, jj) = d(lst, jj) - d(lst(1), jj) + dN(lst(1), jj);
        end
    end
end

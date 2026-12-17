% [dN, svs, nUsed] = hmrMotionCorrectTPCA(SD, d, tInc, tIncCh, nSV, mode, rule)
%
% Targeted PCA motion correction (Yucel, Selb, Cooper & Boas 2014, J Innov Opt Health Sci 7(2):1350066, doi:10.1142/S1793545813500661; the approach of Homer2's
% hmrMotionCorrectPCA), with a per-measurement option. Replaces the logic of hmrMotionCorrectPCA_Ch (removed 2026-11-24 with motionCorr 3), which stacked the motion
% segments of ALL channels, runs PCA, and then splices the result back using each channel's OWN motion windows by position
% in the stack; for a channel flagged in only some of the events that picks the wrong rows (see docs/METHOD_NOTES.md).
%
% INPUT
%   d      : optical density, T x nMeas (NOT raw intensity). SD.MeasListAct marks active measurements.
%   tInc   : T x 1, 0 where ANY active channel has motion.   tIncCh : T x nMeas, 0 where that measurement has motion.
%            (both from hmrMotionArtifactByChannel run on the same optical density)
%   nSV    : <1  -> fraction of the motion-segment variance to remove (see rule); >=1 -> number of components to remove.
%   mode   : 'channel' (default) a measurement is corrected only inside its own motion windows;
%            'global' every active measurement is corrected inside all windows of tInc (as Homer2 does).
%   rule   : 'upto' (default, Homer2) remove the leading components whose cumulative variance stays BELOW nSV. If the
%            first component alone explains more than nSV this removes NOTHING. 'atleast' removes the smallest number of
%            components whose cumulative variance reaches nSV (always >= 1).
% OUTPUT  dN corrected data; svs normalized singular values of the motion segments; nUsed number of components removed.
%
% Splicing keeps the jump into and out of each motion window as in the original data and uses the corrected increments inside;
% data after a corrected window is shifted so the series stays continuous (this removes baseline shifts).
function [dN, svs, nUsed] = hmrMotionCorrectTPCA(SD, d, tInc, tIncCh, nSV, mode, rule)
    if nargin < 6 || isempty(mode) || nargin < 7 || isempty(rule)
        Pt = pipelineParams();            % defaults from the parameter set (motionCorrection.tpca.*), not from this file
        if nargin < 6 || isempty(mode), mode = Pt.motionCorrection.tpca.mode; end
        if nargin < 7 || isempty(rule), rule = Pt.motionCorrection.tpca.rule; end
    end
    dN = d; svs = []; nUsed = 0;
    lstAct = find(SD.MeasListAct == 1); lstMot = find(tInc == 0);
    if isempty(lstMot) || isempty(lstAct), return, end
    y = d(lstMot, lstAct);
    if any(~isfinite(y(:))), error('hmrMotionCorrectTPCA: non-finite values in the motion segments of active channels'); end
    [V, St] = svd(y.' * y); svs = diag(St) / sum(diag(St)); cs = cumsum(svs);
    if nSV < 1 && nSV > 0
        if strcmp(rule, 'atleast'), nUsed = find(cs >= nSV, 1, 'first'); else, nUsed = sum(cs < nSV); end
    else
        nUsed = min(round(nSV), numel(svs));
    end
    if nUsed == 0, return, end
    yc = y - y * V(:, 1:nUsed) * V(:, 1:nUsed)';
    rowOf = zeros(size(d,1), 1); rowOf(lstMot) = 1:numel(lstMot);
    colOf = zeros(1, size(d,2)); colOf(lstAct) = 1:numel(lstAct);
    for j = lstAct(:)'
        if strcmp(mode, 'global'), m = (tInc == 0); else, m = (tIncCh(:, j) == 0); end
        if ~any(m), continue, end
        dm = diff([0; m(:); 0]); starts = find(dm == 1); ends = find(dm == -1) - 1;
        out = d(:, j); offset = 0; pos = 1;
        for s = 1:numel(starts)
            a = starts(s); b = ends(s);
            out(pos:a-1) = d(pos:a-1, j) + offset;
            rows = rowOf(a:b);
            if any(rows == 0), error('hmrMotionCorrectTPCA: a measurement motion window lies outside tInc (inconsistent inputs)'); end
            yseg = yc(rows, colOf(j));
            out(a:b) = yseg - yseg(1) + d(a, j) + offset;
            offset = out(b) - d(b, j); pos = b + 1;
        end
        out(pos:end) = d(pos:end, j) + offset;
        dN(:, j) = out;
    end
end

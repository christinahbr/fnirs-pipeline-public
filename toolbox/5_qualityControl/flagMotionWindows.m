% F = flagMotionWindows(d, SD, fs, opts)
%
% Flags time windows containing motion artifacts, per channel, for EXCLUSION from later analyses (e.g. ISC). It does not
% correct anything; it is meant to sit alongside a correction such as the wavelet step, to mark where residual
% artifacts are likely.
%
% Criteria (Homer2's hmrMotionArtifactByChannel, the same thresholds another lab reports using): a time point is flagged
% if the signal changes, within a 1 s window, by more than stdThresh (default 5) x the standard deviation of its sample-to-sample
% differences, or by more than ampThresh (default 2; absolute, in optical-density units); +/- tMask (default 1 s) around each
% hit is flagged too.
%
% INPUT
%   d    : raw intensity, T x 2N (as passed to fNIRSFilterPipeline). SD.MeasListAct marks active channels.
%   opts : .stdThresh   .ampThresh   .tMotion (s)   .tMask (s)   .params (pipelineParams)  - all default to P.motionDetection (datasets/defaults.json;
%          currently 5/2/1, inherited from fNIRSpreProcessing; Homer3 defaults 50/5/0.5; docs/METHOD_NOTES.md)
%          .bandpassHz [hp lp] or [] : bandpass the optical density before detection. DEFAULT [] = detect on unfiltered OD
%                       (Homer2/Homer3 convention; other lab pipelines also detect on unfiltered OD). Filtering first
%                       (e.g. [0.008 0.2]) is NOT recommended: the thresholds are in SD of the sample-to-sample difference, and
%                       a low-pass shrinks that SD, so far more samples cross it (docs/METHOD_NOTES.md).
% OUTPUT  F.chan (T x N logical, true = flagged, either wavelength), F.any (T x 1, true if any active channel flagged),
%         F.fracChan (1 x N), F.fracAny, F.params
function F = flagMotionWindows(d, SD, fs, opts)
    if nargin < 4 || isempty(opts), opts = struct(); end
    g = @(f, def) getdef(opts, f, def);
    if isfield(opts, 'params'), P = opts.params; else, P = pipelineParams(); end
    md = P.motionDetection;      % thresholds come from the parameter set, not from this file
    stdT = g('stdThresh', md.stdThresh); ampT = g('ampThresh', md.ampThresh); tMot = g('tMotion', md.tMotion_s); tMask = g('tMask', md.tMask_s);
    bp = md.bandpassHz; if isfield(opts, 'bandpassHz'), bp = opts.bandpassHz; end
    N = size(d, 2) / 2; T = size(d, 1);
    dod = hmrIntensity2OD(d); dod(~isfinite(dod)) = 0;
    if ~isempty(bp), dod = hmrBandpassFilt(dod, fs, bp(1), bp(2)); end
    [tInc, tIncCh] = hmrMotionArtifactByChannel(dod, fs, SD, ones(T,1), tMot, tMask, stdT, ampT);
    F.chan = (tIncCh(:, 1:N) == 0) | (tIncCh(:, N+1:2*N) == 0);
    F.any  = (tInc == 0);
    F.fracChan = mean(F.chan, 1); F.fracAny = mean(F.any);
    F.params = struct('stdThresh', stdT, 'ampThresh', ampT, 'tMotion', tMot, 'tMask', tMask, 'bandpassHz', bp, 'domain', 'optical density');
end
function v = getdef(s, f, d), if isfield(s, f) && ~isempty(s.(f)), v = s.(f); else, v = d; end, end

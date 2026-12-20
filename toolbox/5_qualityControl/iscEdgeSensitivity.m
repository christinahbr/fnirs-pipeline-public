% R = iscEdgeSensitivity(data, isShort, fs, bands, opts)
%
% Edge-handling protocol for group ISC (docs/METHOD_NOTES.md, items 1, 3, 4, 5), using iscBandDiagnostic.
%   1. Each scan is bandpass-filtered whole and the window cut afterwards (iscBandDiagnostic does this).
%   3-4. ISC is computed at the primary trim (P.isc.edgeSec, the cap) and at every sensitivity trim (P.isc.edgeTrimSensitivitySec, e.g. 0, 5, 10 s);
%        trims above the cap are an error.
%   5. Each analysis is repeated excluding subjects whose window starts within P.isc.nearStartExcludeSec of the START OF THEIR RECORDING; the excluded
%      subjects are listed in R.excluded.
%
% INPUT  data     : cell array, one T x C matrix per subject, the FULL recording (wide-band preprocessed HbO, bad channels all-NaN); sample 1 = recording start
%        isShort  : 1 x C logical;   fs : sampling rate;   bands : B x 2 [lo hi] Hz (primary band first is convenient)
%        opts     : .segments (S x 2 sample indices of each window in each recording; REQUIRED)   .ids (cellstr, default 'S1'..)   .exclude (cell, per sample/channel mask)
%                   .params (pipelineParams; default pipelineParams())   .trimsSec   .primaryTrimSec   .nPerm   (see iscBandDiagnostic)
% OUTPUT R.table: variant ('all windows' | 'excluding near-start'), trim_sec, is_primary, band_lo, band_hi, n_subjects, n_excluded, window_sec, isc_long, isc_short,
%                 diff_long_minus_short, null95_long, p_long;  R.excluded: id, start_sec;  R.protocol: the parameters used
function R = iscEdgeSensitivity(data, isShort, fs, bands, opts)
    if nargin < 5 || ~isfield(opts, 'segments'), error('iscEdgeSensitivity:segments', 'opts.segments (S x 2 window sample indices) is required'); end
    if isfield(opts, 'params'), P = opts.params; else, P = pipelineParams(); end
    S = numel(data); seg = opts.segments; ids = gdef(opts, 'ids', arrayfun(@(i) sprintf('S%d', i), 1:S, 'UniformOutput', false)); excl = gdef(opts, 'exclude', cell(S, 1));
    [trims, primary] = edgeProtocolTrims(P, opts);
    startSec = (seg(:,1) - 1) / fs; near = startSec < P.isc.nearStartExcludeSec;
    R.excluded = table(string(ids(near))', startSec(near), 'VariableNames', {'id', 'start_sec'});
    R.protocol = struct('primaryTrimSec', primary, 'trimsSec', trims, 'capSec', P.isc.edgeSec, 'nearStartExcludeSec', P.isc.nearStartExcludeSec, 'filter', 'whole recording, then cut');
    sub = struct('params', P); if isfield(opts, 'nPerm'), sub.nPerm = opts.nPerm; end
    variants = {'all windows', true(S, 1); 'excluding near-start', ~near};
    rows = table();
    for v = 1:size(variants, 1)
        keep = variants{v, 2};
        for t = trims
            a = round(t * fs); segT = seg + [a, -a];
            if any(segT(:,2) - segT(:,1) < 10 * fs), error('iscEdgeSensitivity:shortWindow', 'a window shorter than 10 s remains after trimming %g s', t); end
            if sum(keep) < 3
                T = table(NaN(size(bands,1),1), NaN(size(bands,1),1), NaN(size(bands,1),1), NaN(size(bands,1),1), NaN(size(bands,1),1), NaN(size(bands,1),1), 'VariableNames', {'band_lo','band_hi','isc_long','isc_short','diff_long_minus_short','null95_long'});
                T.band_lo = bands(:,1); T.band_hi = bands(:,2); T.p_long = NaN(size(bands,1),1);
            else
                o = sub; o.segments = segT(keep, :); if ~all(cellfun(@isempty, excl)), o.exclude = excl(keep); end
                T = iscBandDiagnostic(data(keep), isShort, fs, bands, o);
            end
            n = size(T, 1); L = (min(segT(keep,2) - segT(keep,1)) + 1) / fs; if isempty(L), L = NaN; end
            rows = [rows; table(repmat(string(variants{v,1}), n, 1), repmat(t, n, 1), repmat(t == primary, n, 1), T.band_lo, T.band_hi, repmat(sum(keep), n, 1), repmat(sum(~keep), n, 1), repmat(L, n, 1), ...
                T.isc_long, T.isc_short, T.diff_long_minus_short, T.null95_long, T.p_long, 'VariableNames', {'variant','trim_sec','is_primary','band_lo','band_hi','n_subjects','n_excluded','window_sec','isc_long','isc_short','diff_long_minus_short','null95_long','p_long'})]; %#ok<AGROW>
        end
    end
    R.table = rows;
end
function v = gdef(s, f, d), if isfield(s, f) && ~isempty(s.(f)), v = s.(f); else, v = d; end, end

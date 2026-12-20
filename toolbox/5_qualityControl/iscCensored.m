% R = iscCensored(x1, x2, mask, opts)
%
% Inter-subject correlation of two partners per channel, leaving out censored samples. Meant for the OPTIONAL motion-censoring
% sensitivity analysis (motionCensorMask; README "Sensitivity analysis: motion censoring"), next to the uncensored result.
%
% Order of operations: band-pass each partner's WHOLE recording first, then cut the analysis window, then apply the mask.
% Never filter a series that already contains censored (NaN) gaps: the filter would spread the gaps or need values that are
% not there. This function does not filter; give it data that are already filtered and cut.
%
% INPUT
%   x1, x2 : L x C, the two partners' preprocessed signals (e.g. HbO) over the same window; NaN = missing (bad channels are
%            all-NaN columns)
%   mask   : L x C logical, true = leave this sample out (from motionCensorMask); [] = no censoring
%   opts   : .minValid  minimum fraction of the window that must remain (valid in both partners and not censored) for a
%                       channel's correlation to be computed; otherwise r is NaN. Default P.isc.minValid, the same rule
%                       iscBandDiagnostic uses.
%            .robust    true = AnalyzIR's robust correlation (robustCorr: joint Tukey-type weights) instead of Pearson.
%                       Default P.isc.robust (false). In CH's adult data it changed nothing (see the isc.robust note in datasets/defaults.json).
%            .params    parameter set (default pipelineParams())
% OUTPUT
%   R.r            1 x C Pearson correlation over the samples kept
%   R.nKept        1 x C number of samples kept
%   R.fracCensored 1 x C fraction of the window removed by the mask
%   R.fracKept     1 x C fraction of the window kept (also excludes NaN samples)
%   R.minValid     the rule used
function R = iscCensored(x1, x2, mask, opts)
    if nargin < 4 || isempty(opts), opts = struct(); end
    if isfield(opts, 'params'), P = opts.params; else, P = pipelineParams(); end
    minValid = P.isc.minValid; if isfield(opts, 'minValid') && ~isempty(opts.minValid), minValid = opts.minValid; end
    robust = P.isc.robust; if isfield(opts, 'robust') && ~isempty(opts.robust), robust = logical(opts.robust); end
    if ~isequal(size(x1), size(x2)), error('iscCensored:size', 'x1 and x2 must have the same size; got %s and %s.', mat2str(size(x1)), mat2str(size(x2))); end
    [L, C] = size(x1);
    if isempty(mask), mask = false(L, C); end
    if ~isequal(size(mask), [L C]), error('iscCensored:mask', 'mask must be %d x %d; got %s.', L, C, mat2str(size(mask))); end
    mask = logical(mask);
    keep = ~mask & ~isnan(x1) & ~isnan(x2);
    r = nan(1, C); n = sum(keep, 1);
    for c = 1:C
        if n(c) < minValid * L || n(c) < 3, continue, end
        a = x1(keep(:, c), c); b = x2(keep(:, c), c);
        if robust, Rr = robustCorr([a b]); r(c) = Rr(1, 2); continue, end
        a = a - mean(a); b = b - mean(b);
        den = sqrt(sum(a .^ 2) * sum(b .^ 2));
        if den > 0, r(c) = sum(a .* b) / den; end
    end
    R = struct('r', r, 'nKept', n, 'fracCensored', mean(mask, 1), 'fracKept', n / L, 'minValid', minValid, 'robust', robust);
end

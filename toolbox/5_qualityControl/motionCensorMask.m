% [mask, info] = motionCensorMask(outs, opts)
%
% Motion-censoring mask for an OPTIONAL SENSITIVITY ANALYSIS of inter-subject correlation (ISC). It is not part of the default
% analysis: no established censoring standard for fNIRS ISC is known (README "Sensitivity analysis: motion
% censoring"). The flags come from flagMotionWindows, which every preprocessed output stores as motionFlags (Homer's
% hmrMotionArtifactByChannel on unfiltered optical density, thresholds from P.motionDetection; nothing is corrected by them).
%
% Alignment: preprocessScan computes motionFlags on the same samples as the saved oxy/deoxy/t (after any trimming, before
% filtering), so row k of motionFlags.chan is the sample at t(k). This function checks that the row counts agree and stops if
% they do not.
%
% INPUT
%   outs : cell array of loaded preprocessed outputs of the partners of one group and scan (each a struct with motionFlags, oxy,
%          t), e.g. {load(f1), load(f2)}. Any output of the same scan works (_preprocessed or _preprocessed_nonoisych).
%   opts : .segments  S x 2 [first last] sample index of the analysis window in each partner's recording (optional). Without it,
%                     all partners must have the same number of samples and the whole recording is used.
%          .union     'partners' (default P.isc.motionCensor.union): a sample of a channel is censored if it is flagged for ANY
%                     partner, so every partner's ISC uses the same samples.
%          .params    parameter set (default pipelineParams())
% OUTPUT
%   mask : L x N logical (true = leave this sample out of the channel), on the window's time base (row 1 = first sample of
%          the window). Pass it to iscCensored (pairs) or, one copy per subject, as opts.exclude to iscBandDiagnostic.
%   info : .fracCensored     1 x N, fraction of the window censored per channel (after the union)
%          .fracPerPartner   S x N, fraction flagged per partner and channel
%          .fracAnyChannel   fraction of samples censored in at least one channel
%          .union, .segments, .flagParams (the thresholds the flags were made with, from the first partner)
function [mask, info] = motionCensorMask(outs, opts)
    if nargin < 2 || isempty(opts), opts = struct(); end
    if isfield(opts, 'params'), P = opts.params; else, P = pipelineParams(); end
    union = getdef(opts, 'union', P.isc.motionCensor.union);
    if ~strcmp(union, 'partners')
        error('motionCensorMask:union', 'union must be ''partners'' (the only rule implemented); got ''%s''.', union);
    end
    if ~iscell(outs) || numel(outs) < 2, error('motionCensorMask:input', 'outs must be a cell array with the outputs of at least two partners.'); end
    S = numel(outs); flags = cell(S, 1);
    for s = 1:S
        o = outs{s};
        if ~isfield(o, 'motionFlags') || ~isfield(o.motionFlags, 'chan')
            msg = 'no motionFlags.chan';
            if isfield(o, 'motionFlags') && isfield(o.motionFlags, 'error'), msg = ['flagMotionWindows failed: ' o.motionFlags.error]; end
            error('motionCensorMask:noFlags', 'Partner %d: %s.', s, msg);
        end
        f = logical(o.motionFlags.chan);
        if size(f, 1) ~= size(o.oxy, 1) || size(f, 1) ~= numel(o.t)
            error('motionCensorMask:alignment', 'Partner %d: motionFlags has %d samples but oxy has %d and t has %d; the flags do not match this output.', ...
                s, size(f, 1), size(o.oxy, 1), numel(o.t));
        end
        if size(f, 2) ~= size(o.oxy, 2)
            error('motionCensorMask:channels', 'Partner %d: motionFlags has %d channels but oxy has %d.', s, size(f, 2), size(o.oxy, 2));
        end
        flags{s} = f;
    end
    N = size(flags{1}, 2);
    if any(cellfun(@(f) size(f, 2), flags) ~= N), error('motionCensorMask:channels', 'Partners have different numbers of channels.'); end
    seg = getdef(opts, 'segments', []);
    if isempty(seg)
        T = cellfun(@(f) size(f, 1), flags);
        if any(T ~= T(1))
            error('motionCensorMask:length', 'Partners have different numbers of samples (%s); give opts.segments to align them.', mat2str(T'));
        end
        seg = repmat([1 T(1)], S, 1);
    end
    if size(seg, 1) ~= S || size(seg, 2) ~= 2, error('motionCensorMask:segments', 'opts.segments must be S x 2 (one [first last] row per partner).'); end
    len = seg(:, 2) - seg(:, 1) + 1;
    if any(len ~= len(1)), error('motionCensorMask:segments', 'All segments must have the same length; got %s.', mat2str(len')); end
    mask = false(len(1), N); per = zeros(S, N);
    for s = 1:S
        if seg(s, 1) < 1 || seg(s, 2) > size(flags{s}, 1)
            error('motionCensorMask:segments', 'Partner %d: segment [%d %d] is outside the recording (1-%d).', s, seg(s, 1), seg(s, 2), size(flags{s}, 1));
        end
        f = flags{s}(seg(s, 1):seg(s, 2), :);
        per(s, :) = mean(f, 1);
        mask = mask | f;
    end
    info = struct('fracCensored', mean(mask, 1), 'fracPerPartner', per, 'fracAnyChannel', mean(any(mask, 2)), ...
        'union', union, 'segments', seg, 'flagParams', []);
    if isfield(outs{1}.motionFlags, 'params'), info.flagParams = outs{1}.motionFlags.params; end
end

function v = getdef(s, f, d), if isfield(s, f) && ~isempty(s.(f)), v = s.(f); else, v = d; end, end

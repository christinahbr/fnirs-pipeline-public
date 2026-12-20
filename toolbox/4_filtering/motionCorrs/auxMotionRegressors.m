% [R, info] = auxMotionRegressors(aux, fs, opts)
%
% Builds motion regressors from accelerometer/gyroscope ("aux") data that is already on the
% optical time grid.
%
% INPUT
%   aux  : EITHER a struct from loadSnirfAux (native ~100 Hz channels; needs opts.t = optical time vector), OR
%          a T x nSlices x nAxes array (NIRSport2 layout: slice 1 = accelerometer unit 1, 2 = gyro unit 1,
%          3 = accelerometer unit 2, 4 = gyro unit 2; axes x,y,z), or T x k. All-zero or constant
%          slices (a single unit, or no sensors) are ignored.
%   fs   : optical sampling rate (Hz)
%   opts : optional struct: .t (optical time vector, required for native aux), .units (restrict to these accelerometer units, e.g. [1]), .bandpass [hp lp] (default [0.008 0.2], same band as the optical data),
%          .maxComponents (default 8), .varExplained (default 0.95)
% OUTPUT
%   R    : T x k regressors (principal components of the bandpassed features), [] if unavailable
%   info : struct(available, reason, nFeatures, nComponents, varExplained, source)
%
% Features: every live aux channel, plus one "motion energy" series per live slice (norm of the first
% difference across the 3 axes), all z-scored and bandpassed like the optical data, then reduced by PCA.
function [R, info] = auxMotionRegressors(aux, fs, opts)
    if nargin < 3 || isempty(opts), opts = struct(); end
    if isfield(opts, 'params'), Pa = opts.params; else, Pa = pipelineParams(); end     % defaults from the parameter set (bandpass.*, aux.*), not from this file
    bp   = getopt(opts, 'bandpass', Pa.bandpass.hz);
    maxC = getopt(opts, 'maxComponents', Pa.aux.maxComponents);
    vexp = getopt(opts, 'varExplained', Pa.aux.varExplained);
    R = [];
    info = struct('available', false, 'reason', '', 'nFeatures', 0, 'nComponents', 0, ...
                  'varExplained', NaN, 'source', 'aux on optical grid');
    if isstruct(aux)
        if ~isfield(aux, 'ch') || isempty(aux.ch), info.reason = 'no aux channels in the SNIRF file'; return, end
        if ~isfield(opts, 't') || isempty(opts.t), error('auxMotionRegressors: native aux needs opts.t (optical time vector)'); end
        feats = auxNativeFeatures(aux, opts.t(:), opts); info.source = 'native aux (binned to optical grid)';
        if isempty(feats), info.reason = 'no aux channels for the requested units'; return, end
        feats = feats(:, isLive(feats));     % a stuck sensor is constant up to rounding (SD ~1e-14), not exactly constant
        if isempty(feats), info.reason = 'aux is all zeros or constant (no sensor data)'; return, end
    else
    if isempty(aux) || ~isnumeric(aux)
        info.reason = 'no aux data'; return
    end
    aux = double(aux);
    if isfield(opts, 'units') && ndims(aux) == 3 && size(aux, 2) == 4        % slices: 1 accel unit 1, 2 gyro unit 1, 3 accel unit 2, 4 gyro unit 2
        keep = []; for u = opts.units(:)', keep = [keep, 2*u-1, 2*u]; end %#ok<AGROW>
        aux = aux(:, intersect(keep, 1:4), :);
    end
    T = size(aux, 1);
    A = reshape(aux, T, []);
    live = isLive(A);
    if ~any(live)
        info.reason = 'aux is all zeros or constant (no sensor data)'; return
    end
    feats = A(:, live);
    if ndims(aux) == 3
        for s = 1:size(aux, 2)
            sl = reshape(aux(:, s, :), T, []);
            if any(isLive(sl))
                feats = [feats, [0; sqrt(sum(diff(sl, 1, 1).^2, 2))]]; %#ok<AGROW>
            end
        end
    end
    end
    feats(~isfinite(feats)) = 0;
    feats = (feats - mean(feats, 1)) ./ std(feats, 0, 1);       % z-score (columns are live, std > 0)
    feats = hmrBandpassFilt(feats, fs, bp(1), bp(2));            % same band as the optical data
    ok = std(feats, 0, 1) > 1e-12;
    feats = feats(:, ok);
    if isempty(feats)
        info.reason = 'no aux variance left after bandpass'; return
    end
    info.nFeatures = size(feats, 2);
    feats = feats - mean(feats, 1);
    [U, S, ~] = svd(feats, 'econ');
    ev = cumsum(diag(S).^2) / sum(diag(S).^2);
    k = min([find(ev >= vexp, 1, 'first'), maxC, size(U, 2)]);
    R = U(:, 1:k) * S(1:k, 1:k);
    info.available = true; info.nComponents = k; info.varExplained = ev(k);
end

% columns that carry signal: finite SD above rounding level relative to the channel's mean (a stuck or absent sensor is constant,
% all zero or NaN; averaging a constant onto the optical grid leaves rounding differences of ~1e-14)
function tf = isLive(X)
    sd = std(X, 0, 1, 'omitnan'); m = abs(mean(X, 1, 'omitnan'));
    tf = isfinite(sd) & sd > 1e-9 * max(1, m);
end

function v = getopt(s, f, d)
    if isfield(s, f) && ~isempty(s.(f)), v = s.(f); else, v = d; end
end

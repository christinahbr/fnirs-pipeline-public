% F = tccaTrain(dLong, AUX, fs, prm)
%
% Learns a temporally embedded CCA filter (von Lühmann et al., 2020) from training data, usually a resting recording.
% Port of the 'train' step of Homer3's hmrR_tCCA (tcca_glm folder; common regressors for all channels, the Homer3 default).
%
% dLong : long-channel data in the training window, time x measurements (OD or concentration, both wavelengths/chromophores).
% AUX   : auxiliary signals in the same window, time x signals (short channels and/or accelerometer), NOT yet z-scored;
%         they are z-scored here as in Homer3. Use tccaRegressors on the recording to correct, with the same AUX columns.
% prm   : .timelag_s (3), .step_s (0.08), .ct (0.3; < 1 = keep components with canonical correlation above ct,
%         >= 1 = keep that many components). Defaults from von Lühmann et al. (2020) and Homer3.
% F     : .filter (embedded-AUX x regressors), .ccac (canonical correlations of the kept components), .ccacAll,
%         .tau (samples), .NumOfEmb, .nAux, .prm, .warning ('' or why the result may overfit).
%
% Difference from the Homer3 code: Homer3 converts the step to samples as step_s * round(fs) and computes the number of
% embeddings from that unrounded value, so at low sampling rates the embedding spans more than timelag_s (about 9.5 s
% instead of 3 s at 3.9 Hz). Here tau = round(step_s * fs) (at least 1) and NumOfEmb = ceil(timelag_s * fs / tau), so the
% embedding spans timelag_s as published. At 25 Hz, the sampling rate of the published data, both give tau = 2 and 38.
function F = tccaTrain(dLong, AUX, fs, prm)
    if nargin < 4, prm = struct(); end
    if ~isfield(prm, 'timelag_s'), prm.timelag_s = 3; end
    if ~isfield(prm, 'step_s'), prm.step_s = 0.08; end
    if ~isfield(prm, 'ct'), prm.ct = 0.3; end
    if size(dLong,1) ~= size(AUX,1), error('tccaTrain:length', 'dLong and AUX need the same number of samples'); end
    if any(~isfinite(dLong(:))) || any(~isfinite(AUX(:))), error('tccaTrain:nonFinite', 'training data contain non-finite values'); end
    F.warning = '';
    if size(dLong,1) / fs < 60, F.warning = 'tCCA training with less than 60 s of data is not recommended (Homer3)'; end
    tau = max(1, round(prm.step_s * fs));
    param.tau = tau;
    param.NumOfEmb = ceil(prm.timelag_s * fs / tau);
    param.ct = 0;
    flags.pcaf = [0 0]; flags.shrink = true;
    [~, ADD] = rtcca(dLong, zscore(AUX), param, flags);
    if prm.ct < 1
        compindex = find(ADD.ccac > prm.ct);
        if numel(compindex) == numel(ADD.ccac)
            F.warning = strtrim([F.warning ' All regressors have a canonical correlation above the threshold; to avoid overfitting, consider a fixed number of regressors (Homer3).']);
        end
    else
        compindex = 1:min(prm.ct, numel(ADD.ccac));
    end
    F.filter = real(ADD.Av(:, compindex));
    F.ccac = ADD.ccac(compindex); F.ccacAll = ADD.ccac;
    F.tau = param.tau; F.NumOfEmb = param.NumOfEmb; F.nAux = size(AUX, 2); F.prm = prm;
end

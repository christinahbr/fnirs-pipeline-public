% [REG, ADD] = rtcca(X, AUX, param, flags)
%
% Regularized temporally embedded CCA (von Lühmann, Li, Müller, Boas & Yücel 2020, NeuroImage 208:116472,
% doi:10.1016/j.neuroimage.2019.116472). Port of rtcca.m from Homer3 (FuncRegistry/UserFunctions/tcca_glm; code by
% Alexander von Lühmann), unchanged except that the unused call to canoncorr (its outputs were never used) is left out.
%
% X: fNIRS data, time x channels. AUX: auxiliary signals, time x signals (accelerometer, short channels).
% param.tau: embedding step in samples. param.NumOfEmb: number of embedded copies. param.ct: correlation threshold.
% flags.pcaf: [0 0] (no PCA of AUX or X). flags.shrink: true (shrinkage of the covariance matrices, Ledoit & Wolf 2004).
% REG: regressors (projected embedded AUX) with canonical correlation > param.ct. ADD.ccac: canonical correlations;
% ADD.Av: mapping from embedded AUX to regressors (the tCCA filter); ADD.U, ADD.V, ADD.Au, ADD.gammaX, ADD.gammaAUX.
function [REG, ADD] = rtcca(X, AUX, param, flags)
    if flags.pcaf(1) == true
        [~, aux_sigs] = pca(AUX);
    else
        aux_sigs = AUX;
    end
    if flags.pcaf(2) == true
        [~, X] = pca(X);
    end
    % temporally embed auxiliary data (Homer3 code: shift by i*tau, fill the first 2*i rows)
    aux_emb = aux_sigs;
    for i = 1:param.NumOfEmb
        aux = circshift(aux_sigs, i*param.tau, 1);
        aux(1:2*i, :) = repmat(aux(2*i+1, :), 2*i, 1);
        aux_emb = [aux_emb aux]; %#ok<AGROW>
    end
    ADD.aux_emb = aux_emb;
    % cut to same number of samples
    s1 = size(aux_emb, 1); s2 = size(X, 1);
    if s1 ~= s2
        aux_emb = aux_emb(1:min([s1 s2]), :);
        X = X(1:min([s1 s2]), :);
    end
    X = zscore(X);
    Y = zscore(aux_emb);
    T = size(X, 1);
    if flags.shrink
        [Cxx, ADD.gammaX] = cshrink(X');
        [Cyy, ADD.gammaAUX] = cshrink(Y');
    else
        Cxx = X'*X/(T-1);
        Cyy = Y'*Y/(T-1);
    end
    Cxy = X'*Y/(T-1);
    Cyx = Y'*X/(T-1);
    [dx, dy] = size(Cxy);
    A = [zeros(dx,dx) Cxy; Cyx zeros(dy,dy)];
    B = [Cxx zeros(dx,dy); zeros(dy,dx) Cyy];
    nev = min(rank(X), rank(Y));
    [V, D] = eigs(A, B, nev, 'largestreal');
    ADD.ccac = diag(D)';
    Wx = V(1:dx, :);
    Wy = V(dx+1:end, :);
    ADD.U = X*Wx; ADD.V = Y*Wy;
    ADD.Au = Wx; ADD.Av = Wy;
    compindex = find(ADD.ccac > param.ct);
    REG = ADD.V(:, compindex);
    ADD.Av_red = ADD.Av(:, compindex);
end

% Aaux = tccaRegressors(AUX, F)
%
% Applies a tCCA filter learned by tccaTrain to auxiliary signals of a recording. Port of the 'apply' step of Homer3's
% hmrR_tCCA: z-score AUX, embed it (same shifts as in training), z-score the embedded signals, multiply by the filter.
% AUX must have the same columns, in the same order, as in training.
function Aaux = tccaRegressors(AUX, F)
    if size(AUX, 2) ~= F.nAux, error('tccaRegressors:columns', 'AUX has %d columns; the filter was trained on %d', size(AUX,2), F.nAux); end
    aux_sigs = zscore(AUX);
    aux_emb = aux_sigs;
    for i = 1:F.NumOfEmb
        auxmat = circshift(aux_sigs, i*F.tau, 1);
        auxmat(1:2*i, :) = repmat(auxmat(2*i+1, :), 2*i, 1);
        aux_emb = [aux_emb auxmat]; %#ok<AGROW>
    end
    aux_emb = zscore(aux_emb);
    Aaux = aux_emb * F.filter;
end

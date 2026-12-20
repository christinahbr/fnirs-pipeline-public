% [dod, info] = motionCorrectTDDR(dod, SD, samprate)
%
% Temporal Derivative Distribution Repair (Fishburn et al., 2019) on optical density, through the authors' reference implementation
% (TDDR/TDDR.m, copied unchanged; see TDDR/README.md). This wrapper only chooses the columns: channels that are active in
% SD.MeasListAct and finite in every sample are corrected; all other columns are returned unchanged. TDDR has no settings: the
% 0.5 Hz split, the 3rd-order filter and the 4.685 tuning constant are fixed in the reference code.
%
% INPUT  dod      : T x M optical density (unfiltered), one column per measurement (channel x wavelength)
%        SD       : Homer SD struct (MeasListAct optional)
%        samprate : sampling rate (Hz)
% OUTPUT dod      : corrected optical density
%        info     : .nCorrected (columns corrected), .skipped (indices of columns left unchanged)
function [dod, info] = motionCorrectTDDR(dod, SD, samprate)
    M = size(dod, 2);
    use = all(isfinite(dod), 1);
    if isfield(SD, 'MeasListAct') && numel(SD.MeasListAct) == M
        use = use & (SD.MeasListAct(:)' ~= 0);
    end
    if any(use)
        dod(:, use) = TDDR(dod(:, use), samprate);
    end
    info = struct('nCorrected', nnz(use), 'skipped', find(~use));
end

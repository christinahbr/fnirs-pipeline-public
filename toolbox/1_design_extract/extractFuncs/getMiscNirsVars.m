%-----------------------------------------------
%step 3 - convert to nirs format
%-----------------------------------------------
function [SD, aux, t] = getMiscNirsVars(d, varargin)
% Two call forms :
%   getMiscNirsVars(d, samprate, wavelengths, probeInfo)                          
%   getMiscNirsVars(d, sd_ind, samprate, wavelengths, probeInfo, channelmask)
% The 6-argument form also sets SD.MeasListAct/Vis from channelmask. sd_ind is unused.
    channelmask = [];
    if numel(varargin) == 3
        [samprate, wavelengths, probeInfo] = varargin{:};
    elseif numel(varargin) == 5
        [~, samprate, wavelengths, probeInfo, channelmask] = varargin{:};
    else
        error('getMiscNirsVars: expected (d,samprate,wavelengths,probeInfo) or (d,sd_ind,samprate,wavelengths,probeInfo,channelmask)');
    end
    nSrcs = probeInfo.probes.nSource0;
    nDets = probeInfo.probes.nDetector0;
    numchannels = probeInfo.probes.nChannel0;
    MeasList = [probeInfo.probes.index_c ones(numchannels,1)];
    WavelengthColumn = ones(numchannels,1);
    MeasList1 = [MeasList WavelengthColumn];
    WavelengthColumn(:)=2;
    MeasList2 = [MeasList WavelengthColumn];
    SD.MeasList = [MeasList1; MeasList2];
    SD.Lambda = wavelengths;
    SD.SrcPos = probeInfo.probes.coords_s3;
    SD.nSrcs = nSrcs;
    SD.SrcAmp = ones(nSrcs,1);
    SD.DetPos = probeInfo.probes.coords_d3;
    SD.nDets = nDets;
    SD.DetAmp = ones(nDets,1);
    if ~isempty(channelmask)
        SD.MeasListAct = [channelmask'; channelmask'];
        SD.MeasListVis = SD.MeasListAct;
    end
    SD.SpatialUnit = 'cm';   % NOTE: saved .nirs files may report 'mm'; units are checked by probeUnitScale
    aux = zeros(size(d,1),8);
    t = 0:1/samprate:size(d,1)/samprate - 1/samprate;
end
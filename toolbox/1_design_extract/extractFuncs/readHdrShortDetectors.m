% shortDet = readHdrShortDetectors(scanfolder)
%
% Detector numbers that a NIRScout / NIRSport1 recording lists as short-separation detectors, from the [ImagingParameters]
% ShortBundles / ShortDetIndex lines of its .hdr file, e.g. ShortBundles=1, ShortDetIndex="17". Empty if the file has no short
% bundles (ShortBundles=0, ShortDetIndex="") or no such lines (Aurora .hdr files do not have them; Aurora short channels are
% found from the probe geometry instead). The pipeline treats every channel on these detectors as short, whatever their stored
% position (probeInfo files do not always place short detectors next to their source).
function shortDet = readHdrShortDetectors(scanfolder)
    shortDet = [];
    h = dataFiles(fullfile(scanfolder, '*.hdr'));
    if isempty(h), return, end
    txt = fileread(fullfile(h(1).folder, h(1).name));
    nb = regexp(txt, 'ShortBundles\s*=\s*(\d+)', 'tokens', 'once');
    if ~isempty(nb) && str2double(nb{1}) == 0, return, end
    idx = regexp(txt, 'ShortDetIndex\s*=\s*"?([^"\r\n]*)"?', 'tokens', 'once');
    if ~isempty(idx), shortDet = str2double(regexp(idx{1}, '\d+', 'match')); end
end

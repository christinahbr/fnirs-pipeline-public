function [d, samprate, t, SD, aux, trigInfo, nativeAux] = snirfExtract(scanfolder, ~)
% snirfExtract: reads raw data, time, probe, triggers and accelerometer/gyroscope data from the .snirf file in scanfolder
% (or from scanfolder itself if it is a .snirf file).
% Rewritten 2026-10-29 to read the file directly with MATLAB's HDF5 functions, so Homer3 is no longer needed. Checked against
% NIRx Aurora 2023.9 and 2025.2 files (the .nirs file Aurora writes next to the .snirf has the same data, triggers and probe).
%
%   d          raw intensity, samples x (2 x channels), all wavelength-1 columns first, then wavelength 2 in the same channel order
%              (the order the rest of the toolbox expects; SNIRF files from other software may interleave wavelengths)
%   samprate   Hz;  t  time (s, column)
%   SD         Homer2-style probe: MeasList [source detector 1 wavelength], Lambda, SrcPos, DetPos (3D; 2D with z = 0 if the
%              file has no 3D positions), nSrcs, nDets, SpatialUnit (from the file's LengthUnit)
%   aux        accelerometer/gyroscope on the optical time grid, samples x 4 x 3 (accel unit 1, gyro unit 1, accel unit 2, gyro unit 2
%              x axes x y z; the layout of the .nirs aux), zeros if the recording has none
%   trigInfo   table: Condition, Onset (s), Duration (s), Value; one row per trigger, all conditions, sorted by onset
%   nativeAux  accelerometer/gyroscope channels at their native rate (~100 Hz), from loadSnirfAux; channels are matched by name,
%              so the order in which Aurora stores them (it differs between files) does not matter
% The second input (numaux) is no longer needed: aux channels are found from their names.
    if isfile(scanfolder)
        file = scanfolder;                                         % a .snirf file itself (BIDS layout)
    else
        f = dataFiles(fullfile(scanfolder, '*.snirf'));
        if isempty(f), error('snirfExtract:noFile', 'No .snirf file found in folder: %s', scanfolder); end
        file = fullfile(f(1).folder, f(1).name);
    end
    info = h5info(file, '/nirs'); groups = {info.Groups.Name};
    if any(strcmp(groups, '/nirs/data2')), warning('snirfExtract:multipleData', '%s has several data blocks; only data1 is read', file); end

    % ---- measurement list (first, so the data can be oriented by its channel count) ----
    dInfo = h5info(file, '/nirs/data1'); ml = {dInfo.Groups.Name};
    ml = ml(~cellfun(@isempty, regexp(ml, '/measurementList\d+$', 'once')));

    % ---- time series, time and triggers ----
    Y = double(h5read(file, '/nirs/data1/dataTimeSeries'));
    if size(Y, 2) ~= numel(ml) && size(Y, 1) == numel(ml), Y = Y.'; end   % samples x channels (HDF5 dimension order differs between writers)
    [trigInfo, t] = readSnirfStims(file, size(Y, 1));                % time = [start, step] is expanded to one time per sample
    if numel(t) ~= size(Y, 1), error('snirfExtract:time', '%s: %d time points but %d samples', file, numel(t), size(Y, 1)); end
    samprate = 1 / mean(diff(t));

    % ---- measurement list fields ----
    [~, o] = sort(cellfun(@(s) str2double(regexp(s, '\d+$', 'match', 'once')), ml)); ml = ml(o);
    M = zeros(numel(ml), 3);
    for k = 1:numel(ml)
        M(k, :) = [readNum(file, [ml{k} '/sourceIndex']), readNum(file, [ml{k} '/detectorIndex']), readNum(file, [ml{k} '/wavelengthIndex'])];
        dt = readNum(file, [ml{k} '/dataType']);
        if dt ~= 1, error('snirfExtract:dataType', '%s holds processed data (dataType %d); the pipeline needs raw continuous-wave intensity (dataType 1)', file, dt); end
    end
    % order: wavelength-1 channels as stored, then the wavelength-2 column of each of those channels
    w1 = find(M(:, 3) == 1); order = w1;
    for wl = 2:max(M(:, 3))
        for k = w1'
            j = find(M(:, 1) == M(k, 1) & M(:, 2) == M(k, 2) & M(:, 3) == wl);
            if numel(j) ~= 1, error('snirfExtract:pairs', 'channel S%d-D%d has no single wavelength-%d measurement in %s', M(k, 1), M(k, 2), wl, file); end
            order(end+1, 1) = j; %#ok<AGROW>
        end
    end
    d = Y(:, order);
    SD.MeasList = [M(order, 1:2), ones(numel(order), 1), M(order, 3)];

    % ---- probe ----
    SD.Lambda = double(h5read(file, '/nirs/probe/wavelengths'))';
    SD.SrcPos = readPos(file, 'source', max(M(:, 1)));
    SD.DetPos = readPos(file, 'detector', max(M(:, 2)));
    SD.nSrcs = size(SD.SrcPos, 1); SD.nDets = size(SD.DetPos, 1);
    SD.SpatialUnit = readStr(file, '/nirs/metaDataTags/LengthUnit', 'mm');

    % ---- accelerometer / gyroscope ----
    nativeAux = loadSnirfAux(file);
    aux = auxToGrid(nativeAux, t);
end

function v = readNum(file, path)
    v = double(h5read(file, path)); v = v(1);
end

function s = readStr(file, path, default)
    try
        s = h5read(file, path);
        if iscell(s), s = s{1}; end
        s = strtrim(strrep(char(string(s)), char(0), ''));
    catch
        s = default;
    end
end

function P = readPos(file, kind, n)
    try
        P = double(h5read(file, sprintf('/nirs/probe/%sPos3D', kind)));
    catch
        P = double(h5read(file, sprintf('/nirs/probe/%sPos2D', kind)));
    end
    d = size(P);                                                    % rows = optodes, columns = x, y(, z)
    if any(d(1) == [2 3]) && ~any(d(2) == [2 3]), P = P.';           % coordinates x optodes (row-major writer)
    elseif any(d(1) == [2 3]) && any(d(2) == [2 3]) && d(1) ~= n && d(2) == n, P = P.';   % 2-3 optodes: use the number the channels refer to
    end
    if size(P, 2) == 2, P(:, 3) = 0; end
end

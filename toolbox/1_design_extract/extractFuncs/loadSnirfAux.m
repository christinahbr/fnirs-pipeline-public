% aux = loadSnirfAux(snirfFile)
%
% Reads the auxiliary (accelerometer / gyroscope) channels of a SNIRF file at their NATIVE sampling rate (~100 Hz on
% NIRSport2), which the exported .nirs file resamples to the optical rate (~5 Hz) and so smooths away brief movements.
%
% Channel names follow two schemes (newer 'GYRO_X_2', older 'gyroscope_2_x'); see parseAuxName.
% OUTPUT aux.ch(k): name (e.g. 'GYRO_X_2'), sensor ('ACCEL'|'GYRO'|''), axis ('X'|'Y'|'Z'|''), unit (1|2|NaN), units (e.g. 'o/s'),
%        t (s, native time stamps), y (native samples). aux.ch is empty if the file has no aux groups.
% NOTE: the two units run on slightly different clocks/rates (e.g. 99.83 and 101.05 Hz), so each channel keeps its own time vector.
function aux = loadSnirfAux(f)
    aux = struct('ch', struct('name',{},'sensor',{},'axis',{},'unit',{},'units',{},'t',{},'y',{}), 'file', f);
    info = h5info(f, '/nirs'); names = {info.Groups.Name}; ax = names(startsWith(names, '/nirs/aux'));
    if isempty(ax), return, end
    num = cellfun(@(s) str2double(regexp(s, '\d+$', 'match', 'once')), ax); [~, o] = sort(num); ax = ax(o);
    for k = 1:numel(ax)
        g = ax{k}; nm = strrep(char(string(h5read(f, [g '/name']))), char(0), ''); un = '';
        try, un = strrep(char(string(h5read(f, [g '/dataUnit']))), char(0), ''); catch, end
        [sen, axn, u] = parseAuxName(nm);
        aux.ch(k) = struct('name', nm, 'sensor', sen, 'axis', axn, 'unit', u, 'units', un, ...
                           't', double(h5read(f, [g '/time'])), 'y', double(h5read(f, [g '/dataTimeSeries'])));
    end
end

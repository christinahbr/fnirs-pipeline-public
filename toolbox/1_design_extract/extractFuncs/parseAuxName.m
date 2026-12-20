% [sensor, axis, unit] = parseAuxName(name)
% Parses an accelerometer/gyroscope channel name from a NIRx SNIRF file. Three naming schemes exist in the data:
%   newer software: 'ACCEL_X_1', 'GYRO_Z_2'          (sensor_axis_unit)
%   some single-unit Aurora 2025.2 files: 'ACCEL_X'   (no unit number; read as unit 1)
%   older software: 'accelerometer_1_x', 'gyroscope_2_z'   (sensor_unit_axis)
% sensor is 'ACCEL' | 'GYRO' ('' if unrecognized), axis 'X'|'Y'|'Z' ('' if unrecognized), unit a number (NaN if unrecognized).
function [sensor, axis, unit] = parseAuxName(name)
    sensor = ''; axis = ''; unit = NaN;
    n = strtrim(strrep(char(name), char(0), ''));      % names in the older files end with a NUL character, which strtrim does not remove
    t = regexp(n, '^(ACCEL|GYRO)_([XYZ])_(\d+)$', 'tokens', 'once', 'ignorecase');
    if ~isempty(t), sensor = upper(t{1}); axis = upper(t{2}); unit = str2double(t{3}); return, end
    t = regexp(n, '^(ACCEL|GYRO)_([XYZ])$', 'tokens', 'once', 'ignorecase');     % Aurora 2025.2 single-unit files: no unit number
    if ~isempty(t), sensor = upper(t{1}); axis = upper(t{2}); unit = 1; return, end
    t = regexp(n, '^(accelerometer|gyroscope)_(\d+)_([xyz])$', 'tokens', 'once', 'ignorecase');
    if ~isempty(t)
        if strncmpi(t{1}, 'acc', 3), sensor = 'ACCEL'; else, sensor = 'GYRO'; end
        axis = upper(t{3}); unit = str2double(t{2});
    end
end

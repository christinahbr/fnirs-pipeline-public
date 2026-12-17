% aux = auxToGrid(nativeAux, t)
%
% Puts native-rate accelerometer/gyroscope channels (from loadSnirfAux) on the optical time grid t, in the layout of the aux
% variable of NIRx .nirs files: samples x 4 x 3 = (accelerometer unit 1, gyroscope unit 1, accelerometer unit 2, gyroscope unit 2)
% x (x, y, z). Channels are placed by their names, so the storage order in the file does not matter. Each grid value is the mean
% of the native samples in that optical sample's interval. Slices with no channel stay zero (the .nirs convention for "absent").
function aux = auxToGrid(nativeAux, t)
    t = t(:); aux = zeros(numel(t), 4, 3);
    if isempty(nativeAux) || ~isfield(nativeAux, 'ch') || isempty(nativeAux.ch), return, end
    dt = median(diff(t)); edges = [t - dt/2; t(end) + dt/2];
    axes = 'XYZ';
    for c = nativeAux.ch
        a = find(axes == c.axis, 1);
        if isempty(a) || ~any(c.unit == [1 2]) || ~any(strcmp(c.sensor, {'ACCEL', 'GYRO'})), continue, end
        slice = 2 * (c.unit - 1) + 1 + strcmp(c.sensor, 'GYRO');
        bin = discretize(c.t(:), edges);
        ok = ~isnan(bin);
        m = accumarray(bin(ok), c.y(ok), [numel(t), 1], @mean, NaN);
        m = fillmissing(m, 'nearest');
        if all(isnan(m)), m(:) = 0; end
        aux(:, slice, a) = m;
    end
end

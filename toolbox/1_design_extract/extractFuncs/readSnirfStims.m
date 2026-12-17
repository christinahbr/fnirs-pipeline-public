% [trigInfo, t] = readSnirfStims(file, nSamples)
%
% Triggers (every /nirs/stim*) and the time vector of a .snirf file, without reading the data or accelerometers (used by snirfExtract and
% readTriggers). trigInfo: table Condition (stim name), Onset, Duration, Value, sorted by onset; onsets are on the file's own time axis.
% nSamples (optional): number of samples, needed only when time is stored as [start, step]; read from the data's size if not given.
%
% Orientation: SNIRF stores stim data as triggers x columns (onset, duration, value, plus any columns named in dataLabels). Files written
% in row-major order (C/C++/Python writers such as Aurora and MNE) come back from h5read transposed, columns x triggers. The number of
% columns is known (3, or the number of dataLabels), so the array is turned to triggers x columns whatever the number of triggers.
% (Before 2026-11-01 orientation was guessed from the sizes, which read a row-major array with 3 or more triggers of one code wrongly.)
function [trigInfo, t] = readSnirfStims(file, nSamples)
    t = double(h5read(file, '/nirs/data1/time')); t = t(:);
    if numel(t) == 2
        if nargin < 2 || isempty(nSamples)
            i = h5info(file, '/nirs/data1/dataTimeSeries'); sz = i.Dataspace.Size;
            nSamples = max(sz);                                          % samples outnumber channels in any real recording
        end
        if nSamples ~= 2, t = t(1) + (0:nSamples - 1)' * t(2); end      % SNIRF allows time = [start, step]
    end
    info = h5info(file, '/nirs'); groups = {info.Groups.Name};
    stims = groups(~cellfun(@isempty, regexp(groups, '/stim\d+$', 'once')));
    cond = {}; on = []; du = []; va = [];
    for k = 1:numel(stims)
        nm = readText(file, [stims{k} '/name'], sprintf('stim%d', k));
        try, x = double(h5read(file, [stims{k} '/data'])); catch, x = []; end
        if isempty(x) || all(x(:) == 0), continue, end
        nCol = 3;
        try, lab = h5read(file, [stims{k} '/dataLabels']); nCol = max(3, numel(cellstr(string(lab)))); catch, end
        if size(x, 1) == nCol && size(x, 2) ~= nCol, x = x.';                 % columns x triggers (row-major writer) -> triggers x columns
        elseif size(x, 1) == nCol && size(x, 2) == nCol      % square (as many triggers as columns): h5read reverses the dimensions, so
            rise = @(v) all(diff(v) > 0);                    % transpose, unless only the stored orientation has onsets rising in time
            if ~(rise(x(:, 1)) && ~rise(x(1, :))), x = x.'; end
        elseif size(x, 2) ~= nCol && size(x, 1) ~= nCol
            error('readSnirfStims:shape', '%s: %s/data is %dx%d; expected %d columns (onset, duration, value)', file, stims{k}, size(x, 1), size(x, 2), nCol);
        end
        n = size(x, 1); cond = [cond; repmat({nm}, n, 1)]; on = [on; x(:, 1)]; du = [du; x(:, 2)]; va = [va; x(:, 3)]; %#ok<AGROW>
    end
    trigInfo = sortrows(table(cond, on, du, va, 'VariableNames', {'Condition', 'Onset', 'Duration', 'Value'}), 'Onset');
end

function s = readText(file, path, default)
    try
        v = h5read(file, path);
        if iscell(v), v = v{1}; end
        s = strtrim(char(string(v)));
    catch
        s = default;
    end
end

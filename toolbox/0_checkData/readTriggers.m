% [T, info] = readTriggers(scanpath, device)
%
% Every trigger of one scan, from whichever files the recording system wrote, as a table with one row per trigger:
%   code (number; NaN if the trigger has only a text label), label, onset_s (seconds from the first sample of the recording), frame (sample, 1-based),
%   source (file it came from).
% info: device, fs, duration_s (recording length), sources (files read), problems (disagreements between files, or no raw files;
%       cell of text), notes (information that is not a problem, e.g. a .nirs file that does not store trigger values).
%
% scanpath : a scan folder, or one file (.snirf / .nirs, BIDS layout).   device : 0 or [] = detect from the files (as preprocessScan).
%
% How each system stores triggers (checked on lab data 2026-10-29):
%  * NIRScout / NIRSport1 (NIRStar): .evt = one row per trigger: sample, then digital-input lines DI1..DI8 (1 = high); the code is the
%    binary number DI1 = 1, DI2 = 2, DI3 = 4, DI4 = 8, ... (NIRScout has 4 lines, so codes 1-15). The .hdr [Markers] Events block
%    lists the same triggers as time (s), code, sample. Both are read and compared. Codes above 15 cannot be sent in one pulse, so
%    tasks often send several pulses or rely on the order of markers (see triggerReport: occurrence).
%  * NIRSport2 (Aurora): triggers are integer values from LSL or the trigger port. The .snirf file stores one stim group per value
%    (name = the value, onsets in s); *_lsl.tri lists clock time; sample (0-based); value; the .nirs file has one column of s per value
%    but does not store the value itself. The .snirf is used when present, the .tri is compared with it, and the .nirs is used only
%    when neither exists (codes are then the column numbers).
function [T, info] = readTriggers(scanpath, device)
    if nargin < 2, device = []; end
    srcFile = ''; folder = scanpath;
    if isfile(scanpath), srcFile = scanpath; folder = fileparts(scanpath); end
    if isempty(device) || device == 0, device = detect(folder, srcFile); end
    info = struct('device', device, 'fs', NaN, 'duration_s', NaN, 'sources', {{}}, 'problems', {{}}, 'notes', {{}});
    T = emptyTable();
    switch device
        case 1, [T, info] = readNIRScout(folder, info);
        case {2, 3}, [T, info] = readAurora(folder, srcFile, info);
        otherwise, info.problems{end+1} = 'no recognizable raw files';
    end
    T = sortrows(T, {'onset_s', 'code'});
end

function T = emptyTable()
    T = table(zeros(0, 1), strings(0, 1), zeros(0, 1), zeros(0, 1), strings(0, 1), 'VariableNames', {'code', 'label', 'onset_s', 'frame', 'source'});
end

function device = detect(folder, srcFile)
    device = 0;
    if ~isempty(srcFile)
        if endsWith(srcFile, '.snirf', 'IgnoreCase', true), device = 3; elseif endsWith(srcFile, '.nirs', 'IgnoreCase', true), device = 2; end
        return
    end
    if ~isempty(dataFiles(fullfile(folder, '*.snirf'))) || ~isempty(dataFiles(fullfile(folder, '*.nirs'))), device = 2;
    elseif ~isempty(dataFiles(fullfile(folder, '*.hdr'))) && ~isempty(dataFiles(fullfile(folder, '*.wl1'))), device = 1;
    end
end

% ---------------------------------------------------------------- NIRScout / NIRSport1 (NIRStar)
function [T, info] = readNIRScout(folder, info)
    T = emptyTable();
    h = dataFiles(fullfile(folder, '*.hdr'));
    hdrEv = zeros(0, 3);
    if ~isempty(h)
        txt = fileread(fullfile(h(1).folder, h(1).name)); info.sources{end+1} = h(1).name;
        fs = regexp(txt, 'SamplingRate\s*=\s*([\d.]+)', 'tokens', 'once'); if ~isempty(fs), info.fs = str2double(fs{1}); end
        blk = regexp(txt, 'Events="#(.*?)#"', 'tokens', 'once');
        if ~isempty(blk)
            v = sscanf(blk{1}, '%f'); hdrEv = reshape(v, 3, [])';          % time, code, sample
        end
    end
    e = dataFiles(fullfile(folder, '*.evt'));
    evt = zeros(0, 2);
    if ~isempty(e)
        info.sources{end+1} = e(1).name;
        M = readmatrix(fullfile(e(1).folder, e(1).name), 'FileType', 'text');
        if ~isempty(M)
            bits = M(:, 2:end); bits(isnan(bits)) = 0;
            evt = [M(:, 1), bits * (2 .^ (0:size(bits, 2) - 1))'];        % sample, code from DI lines (DI1 = 1, DI2 = 2, DI3 = 4, ...)
        end
    end
    w = dataFiles(fullfile(folder, '*.wl1'));
    if ~isempty(w) && isfinite(info.fs)
        n = numel(readlines(fullfile(w(1).folder, w(1).name), 'EmptyLineRule', 'skip')); info.duration_s = n / info.fs;
    end
    if ~isempty(evt)
        onset = evt(:, 1) / info.fs; src = repmat(string(e(1).name), size(evt, 1), 1);
        for k = 1:size(evt, 1)                                       % the .hdr gives the exact time of each trigger
            j = find(hdrEv(:, 3) == evt(k, 1) & hdrEv(:, 2) == evt(k, 2), 1);
            if ~isempty(j), onset(k) = hdrEv(j, 1); end
        end
        T = table(evt(:, 2), string(evt(:, 2)), onset, evt(:, 1), src, 'VariableNames', T.Properties.VariableNames);
        if ~isempty(hdrEv) && ~isequal(sortrows(hdrEv(:, [3 2])), sortrows(evt))
            info.problems{end+1} = sprintf('.evt (%d triggers) and .hdr Events (%d) disagree', size(evt, 1), size(hdrEv, 1));
        end
    elseif ~isempty(hdrEv)
        T = table(hdrEv(:, 2), string(hdrEv(:, 2)), hdrEv(:, 1), hdrEv(:, 3), repmat(string(h(1).name), size(hdrEv, 1), 1), 'VariableNames', T.Properties.VariableNames);
    end
end

% ---------------------------------------------------------------- NIRSport2 / Aurora (and other .snirf / .nirs files)
function [T, info] = readAurora(folder, srcFile, info)
    T = emptyTable(); t = [];
    sf = dataFiles(fullfile(folder, '*.snirf')); nf = dataFiles(fullfile(folder, '*.nirs'));
    if ~isempty(srcFile)                                             % BIDS: only this scan's files
        [~, stem] = fileparts(srcFile);
        sf = dir(fullfile(folder, [stem '.snirf'])); nf = dir(fullfile(folder, [stem '.nirs']));
    end
    if ~isempty(sf)
        file = fullfile(sf(1).folder, sf(1).name); info.sources{end+1} = sf(1).name;
        [trig, t] = readSnirfStims(file);                            % triggers and time only (not the data or accelerometers)
        code = str2double(trig.Condition);
        frame = arrayfun(@(o) nearest(t, o), trig.Onset);
        T = table(code, string(trig.Condition), trig.Onset - t(1), frame, repmat(string(sf(1).name), height(trig), 1), 'VariableNames', T.Properties.VariableNames);
    elseif ~isempty(nf)
        file = fullfile(nf(1).folder, nf(1).name); info.sources{end+1} = nf(1).name;
        m = load(file, '-mat', 's', 't'); t = m.t(:); s = m.s;
        if size(s, 1) ~= numel(t), s = s'; end
        for c = 1:size(s, 2)
            fr = find(s(:, c) ~= 0);
            T = [T; table(repmat(c, numel(fr), 1), repmat(string(sprintf('column %d', c)), numel(fr), 1), t(fr) - t(1), fr, ...
                 repmat(string(nf(1).name), numel(fr), 1), 'VariableNames', T.Properties.VariableNames)]; %#ok<AGROW>
        end
        if size(s, 2) > 0 && ~isempty(fr), info.notes{end+1} = '.nirs file only: trigger values are not stored, codes are the column numbers of s'; end
    end
    if ~isempty(t), info.fs = 1 / median(diff(t)); info.duration_s = t(end) - t(1) + 1 / info.fs; end
    tri = dataFiles(fullfile(folder, '*_lsl.tri'));
    if ~isempty(tri) && isempty(srcFile)
        info.sources{end+1} = tri(1).name;
        L = readlines(fullfile(tri(1).folder, tri(1).name), 'EmptyLineRule', 'skip');
        P = split(L(strlength(L) > 0), ';');
        if ~isempty(P)
            P = reshape(P, [], 3); triFrame = str2double(P(:, 2)) + 1; triCode = str2double(P(:, 3));   % .tri samples are 0-based
            if isempty(T) && ~isempty(t)
                T = table(triCode, string(triCode), t(min(triFrame, numel(t))) - t(1), triFrame, repmat(string(tri(1).name), numel(triCode), 1), 'VariableNames', T.Properties.VariableNames);
            elseif ~isempty(T) && (numel(triCode) ~= height(T) || any(abs(sort(triFrame) - sort(T.frame)) > 1))
                info.problems{end+1} = sprintf('%s (%d triggers) and %s (%d) disagree', tri(1).name, numel(triCode), T.source(1), height(T));
            end
        end
    end
end

function i = nearest(t, x), [~, i] = min(abs(t - x)); end

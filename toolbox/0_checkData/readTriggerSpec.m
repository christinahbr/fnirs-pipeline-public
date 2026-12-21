% S = readTriggerSpec(spec): a trigger spec (CSV file or table; columns in triggerReport.m) with every column filled in and typed.
function S = readTriggerSpec(spec)
    vn = {'scan', 'code', 'label', 'expected_count', 'segment', 'occurrence', 'offset_s', 'duration_s', 'end_code', 'end_occurrence'};
    if isempty(spec), S = cell2table(cell(0, numel(vn)), 'VariableNames', vn); S = finishSpec(S); return, end
    if ischar(spec) || isstring(spec), o = detectImportOptions(spec, 'Delimiter', ','); o = setvartype(o, 'string'); spec = readtable(spec, o); end
    for v = vn
        if ~ismember(v{1}, spec.Properties.VariableNames), spec.(v{1}) = repmat(missing, height(spec), 1); end
    end
    S = finishSpec(spec(:, vn));
end

function S = finishSpec(S)
    txt = @(x) fillmissing(string(x), 'constant', "");
    S.scan = txt(S.scan); S.scan(S.scan == "") = "*";
    S.code_text = txt(S.code); S.code = str2double(S.code_text);
    S.label = txt(S.label); S.segment = txt(S.segment); S.expected_count = txt(S.expected_count);
    num = @(x) str2double(txt(x));
    S.occurrence = num(S.occurrence); S.offset_s = num(S.offset_s); S.offset_s(isnan(S.offset_s)) = 0;
    S.duration_s = num(S.duration_s); S.end_code = num(S.end_code); S.end_occurrence = num(S.end_occurrence);
    S.count_min = zeros(height(S), 1); S.count_max = inf(height(S), 1);
    for k = 1:height(S)
        v = str2double(split(S.expected_count(k), '-'));
        if all(isfinite(v)) && ~isempty(v), S.count_min(k) = v(1); S.count_max(k) = v(end); end
    end
end

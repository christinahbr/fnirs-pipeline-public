% spec = makeTriggerSpec(scanfolder, specFile)
%
% Builds a trigger spec (the CSV file triggerReport uses) by asking questions in pop-ups. Both inputs are optional.
%   scanfolder : one scan whose triggers are complete (a scan folder, or a .snirf / .nirs file); asked for in a pop-up if left out
%   specFile   : where to save the CSV file; asked for in a pop-up if left out
%   spec       : the spec as a table (also returned when the file is not saved)
%
% The questions, for each kind of scan (e.g. rest, conversation):
%   1. Which scan to use as the example. Its triggers are listed in the Command Window and drawn in a figure.
%   2. Which scans the answers apply to: every scan, or the scans whose name contains some text.
%   3. For each trigger code: a label, and how many triggers each scan should have (the example scan's count is filled in).
%   4. Which segments to cut: the trigger that starts the segment, and a length in seconds or the trigger that ends it. The segment is
%      then shown on the example scan, to keep or drop.
% The segments shown are cut with the same code triggerReport uses (cutTriggerSegments). Nothing here changes the raw files, and
% nothing is saved until the last step. The columns of the file are explained in triggerReport.m and docs/TRIGGER_SPEC.md.
function spec = makeTriggerSpec(scanfolder, specFile)
    if nargin < 1, scanfolder = ''; end
    if nargin < 2, specFile = ''; end
    vn = {'scan', 'code', 'label', 'expected_count', 'segment', 'occurrence', 'offset_s', 'duration_s', 'end_code', 'end_occurrence'};
    spec = cell2table(cell(0, numel(vn)), 'VariableNames', vn);
    scanfolder = char(scanfolder); more = true;
    while more
        if isempty(scanfolder), scanfolder = uigetdir('', 'Choose the folder of ONE scan with complete triggers'); end
        if isequal(scanfolder, 0), spec = canceled(vn); return, end
        [T, info] = readTriggers(scanfolder);
        if any(contains(info.problems, 'no recognizable raw files'))
            fprintf('\n\t No recording the pipeline can read in %s. Choose the folder that holds one scan''s raw files.\n', scanfolder);
            scanfolder = ''; continue
        end
        T.key = string(T.code); T.key(isnan(T.code)) = T.label(isnan(T.code));      % text labels (.snirf) stand in for the code
        name = triggerScanName(scanfolder);
        listTriggers(T, info, name);
        fig = drawTriggers(T, info, name, table());
        [pattern, extra] = askScans(name);
        if isempty(pattern), closeFig(fig); spec = canceled(vn); return, end
        rows = askCodes(T, pattern, extra, vn, name);
        if isempty(rows), closeFig(fig); spec = canceled(vn); return, end
        if height(T) > 0, rows = askSegments(T, info, rows, name, fig); end
        spec = [spec; rows]; %#ok<AGROW>
        closeFig(fig);
        more = ~strcmp(pattern, '*') && strcmp(questdlg('Do other scans (for example rest scans) have different triggers? If so, choose an example of those scans next.', ...
            'Other scans', 'Yes, add them', 'No, finish', 'No, finish'), 'Yes, add them');
        scanfolder = '';
    end
    fprintf('\n\t The trigger spec:\n\n'); disp(spec);
    saveSpec(spec, char(specFile));
end

% ---------------------------------------------------------------------------------------------------------------------------
function spec = canceled(vn)
    spec = cell2table(cell(0, numel(vn)), 'VariableNames', vn); disp('Canceled: no trigger spec was saved.');
end

function closeFig(fig), if ishandle(fig), close(fig); end, end

function listTriggers(T, info, name)
    fprintf('\n\t %s: %d triggers in %.0f s of recording\n', name, height(T), info.duration_s);
    for c = unique(T.key, 'stable')'
        t = T.onset_s(T.key == c); shown = strjoin(compose('%.1f', t(1:min(end, 12))), ', ');
        if numel(t) > 12, shown = [char(shown) ', ...']; end
        fprintf('\t   code %s: %d, at %s s\n', c, numel(t), shown);
    end
    if ~isempty(info.problems), fprintf('\t   Note: %s\n', info.problems{:}); end
end

% Which scans the answers apply to. pattern: the spec's "scan" entry ('' = canceled). extra: codes other scans have and this one does not.
function [pattern, extra] = askScans(name)
    pattern = ''; extra = strings(0, 1);
    k = listdlg('Name', 'Which scans', 'PromptString', {'Which scans should have these triggers?', ['Example scan: ' char(name)]}, ...
        'SelectionMode', 'single', 'ListSize', [420, 60], 'InitialValue', 1, 'ListString', {'Every scan', 'Only scans whose name contains some text (e.g. rest)'});
    if isempty(k), return, end
    if k == 2
        note = ''; text = '';
        while true
            a = inputdlg({[note 'Text in the names of these scans (upper and lower case count as the same):']}, 'Which scans', [1 70], {text});
            if isempty(a), return, end
            text = strtrim(erase(char(a{1}), '*'));
            if isempty(text), note = 'Please enter some text. '; continue, end
            if contains(name, text, 'IgnoreCase', true), break, end
            q = questdlg(sprintf('The example scan''s name (%s) does not contain "%s". Use the text anyway?', name, text), 'Which scans', 'Use it', 'Change it', 'Change it');
            if strcmp(q, 'Use it'), break, end
            note = '';
        end
        pattern = ['*' text '*'];
    end
    a = inputdlg({'Codes that some of these scans have but the example scan does not, separated by commas (blank = none):'}, 'Other codes', [1 70], {''});
    if isempty(a), pattern = ''; return, end
    if k == 1, pattern = '*'; end
    extra = strtrim(split(string(a{1}), ',')); extra = unique(extra(extra ~= ""), 'stable');
end

% One row per code: label and expected count. Empty = canceled.
function rows = askCodes(T, pattern, extra, vn, name)
    rows = cell2table(cell(0, numel(vn)), 'VariableNames', vn);
    codes = unique(T.key, 'stable'); extra = setdiff(extra, codes, 'stable'); codes = [codes; extra(:)];
    if isempty(codes)
        q = questdlg(sprintf('%s has no triggers. Should scans like this one have none?', name), 'No triggers', 'Yes, none expected', 'Cancel', 'Yes, none expected');
        if strcmp(q, 'Yes, none expected'), rows = newRow(vn, pattern, "", "no triggers", "0"); end
        return
    end
    for c = codes'
        n = nnz(T.key == c); note = ''; count = string(n); if n == 0, count = ""; end
        label = ""; if n > 0 && isnan(str2double(c)), label = c; end
        while true
            a = inputdlg({sprintf('Code %s (%d in the example scan). Label, for example task start (blank = none):', c, n), ...
                [note 'How many should each scan have? A number, a range such as 2-3, or blank for any number:']}, ...
                ['Code ' char(c)], [1 70; 1 70], {char(label), char(count)});
            if isempty(a), rows = rows([], :); return, end
            label = strtrim(string(a{1})); count = regexprep(string(a{2}), '\s', '');
            v = str2double(split(count, '-'));
            if count == "" || (~isempty(regexp(count, '^\d+(-\d+)?$', 'once')) && v(end) >= v(1)), break, end
            note = 'Please enter a whole number, a range such as 2-3, or nothing. ';
        end
        rows = [rows; newRow(vn, pattern, c, label, count)]; %#ok<AGROW>
    end
end

function R = newRow(vn, varargin)
    v = repmat("", 1, numel(vn)); v(1:numel(varargin)) = string(varargin);
    R = array2table(v, 'VariableNames', vn);
end

% Segments, one at a time, until the user is done. The first segment of a code goes in that code's row, later ones get a row each.
function rows = askSegments(T, info, rows, name, fig)
    kept = table();
    while true
        q = 'Do you want to define a segment to cut (for example a task block or a conversation)?';
        if ~isempty(kept), q = sprintf('Segments so far: %s. Define another one?', strjoin(unique(rows.segment(rows.segment ~= ""), 'stable'), ', ')); end
        if ~strcmp(questdlg(q, 'Segments', 'Define a segment', 'Done', 'Define a segment'), 'Define a segment'), return, end
        R = askOneSegment(T, rows);
        if isempty(R), continue, end
        S = cutTriggerSegments(T, readTriggerSpec(R), info, name, "", "", name); S = S{1};
        show = S(:, {'segment', 'occurrence', 'start_s', 'end_s', 'duration_s'});
        why = regexprep(S.reason, '(^|; )\d+ triggers with this code: check which is meant', '');  % expected here: "every" was chosen
        if any(why ~= ""), show.problem = why; end
        fprintf('\n\t Segment "%s" on the example scan:\n\n', R.segment); disp(show);
        if ishandle(fig), drawTriggers(T, info, name, [kept; S], fig); end
        q = sprintf('%d segment(s) named "%s" on the example scan. The first runs from %.1f to %.1f s.', height(S), R.segment, S.start_s(1), S.end_s(1));
        if any(why ~= ""), q = sprintf('%s\n\nPossible problem: %s', q, strjoin(unique(why(why ~= "")), '; ')); end
        if ~strcmp(questdlg(q, 'Check the segment', 'Keep', 'Drop', 'Keep'), 'Keep')
            if ishandle(fig), drawTriggers(T, info, name, kept, fig); end
            continue
        end
        kept = [kept; S]; i = find(rows.code == R.code); %#ok<AGROW>
        if rows.segment(i(1)) == ""
            R.expected_count = rows.expected_count(i(1)); rows(i(1), :) = R;
        else
            rows = [rows(1:i(end), :); R; rows(i(end)+1:end, :)];
        end
    end
end

function R = askOneSegment(T, rows)
    R = table(); codes = unique(T.key, 'stable');
    k = 1;
    if numel(codes) > 1
        lab = arrayfun(@(c) codeText(c, rows), codes);
        k = listdlg('Name', 'Segment start', 'PromptString', 'Which code starts the segment?', 'SelectionMode', 'single', 'ListSize', [420, 160], 'ListString', cellstr(lab));
        if isempty(k), return, end
    end
    code = codes(k); t = T.onset_s(T.key == code); occ = "";
    opts = [sprintf("Every code %s (one segment each)", code); compose("Only number %d, at %.1f s", (1:numel(t))', t)];
    k = listdlg('Name', 'Segment start', 'PromptString', sprintf('Which code %s starts the segment?', code), 'SelectionMode', 'single', ...
        'ListSize', [420, 200], 'InitialValue', 1, 'ListString', cellstr(opts));
    if isempty(k), return, end
    if k > 1, occ = string(k - 1); end

    % end: a length, the next trigger with some code, or one particular trigger (only when the start is one particular trigger)
    num = codes(~isnan(str2double(codes))); opts = "After a set number of seconds"; ends = ["", ""];
    for c = num', opts(end+1, 1) = "At the next " + codeText(c, rows) + " after the start"; ends(end+1, :) = [c, ""]; end %#ok<AGROW>
    if occ ~= ""
        for c = num'
            u = T.onset_s(T.key == c);
            for j = find(u > t(str2double(occ)))', opts(end+1, 1) = sprintf("At code %s number %d, at %.1f s", c, j, u(j)); ends(end+1, :) = [c, string(j)]; end %#ok<AGROW>
        end
    end
    e = listdlg('Name', 'Segment end', 'PromptString', 'When does the segment end?', 'SelectionMode', 'single', 'ListSize', [420, 200], 'InitialValue', 1, 'ListString', cellstr(opts));
    if isempty(e), return, end

    note = ''; a = {'', '0', ''};
    while true
        p = {[note 'Segment name, for example rest or conversation:'], ...
             'Seconds between the trigger and the start of the segment (0 = start at the trigger, negative = before the trigger):'};
        if e == 1, p{3} = 'Length of the segment in seconds:'; end
        a = inputdlg(p, 'Segment details', repmat([1 70], numel(p), 1), a(1:numel(p)));
        if isempty(a), return, end
        seg = strtrim(string(a{1})); off = str2double(a{2}); if isempty(strtrim(a{2})), off = 0; end
        len = NaN; if e == 1, len = str2double(a{3}); end
        if seg == "", note = 'Please enter a name. ';
        elseif any(rows.segment == seg), note = 'That name is already used. Please enter another one. ';
        elseif ~isfinite(off), note = 'The second entry must be a number. ';
        elseif e == 1 && ~(isfinite(len) && len > 0), note = 'The length must be a number above 0. ';
        else, break
        end
    end
    R = rows(find(rows.code == code, 1), :); R.expected_count = ""; R.segment = seg; R.occurrence = occ; R.offset_s = string(off);
    R.duration_s = ""; if e == 1, R.duration_s = string(len); end
    R.end_code = ends(e, 1); R.end_occurrence = ends(e, 2);
end

function s = codeText(c, rows)
    s = "code " + c; l = rows.label(find(rows.code == c, 1)); if ~isempty(l) && l ~= "" && l ~= c, s = s + " (" + l + ")"; end
end

% The example scan's triggers as lines, one row per code, with the segments as bars underneath.
function fig = drawTriggers(T, info, name, S, fig)
    if nargin < 5, fig = figure('Name', 'Triggers of the example scan', 'NumberTitle', 'off', 'Color', 'w'); end
    ax = findobj(fig, 'Type', 'axes'); if isempty(ax), ax = axes(fig); end
    cla(ax); hold(ax, 'on'); codes = unique(T.key, 'stable'); lab = "code " + codes; y = numel(codes);
    for k = 1:numel(codes)
        t = T.onset_s(T.key == codes(k))'; y0 = y - k + 1;
        plot(ax, [t; t], repmat([y0 - 0.35; y0 + 0.35], 1, numel(t)), 'Color', [0 0.608 0.541], 'LineWidth', 2);
    end
    segs = strings(0, 1); if ~isempty(S), segs = unique(S.segment, 'stable'); end
    for k = 1:numel(segs)
        for r = find(S.segment == segs(k) & isfinite(S.start_s) & isfinite(S.end_s))'
            a = S.start_s(r); b = S.end_s(r); patch(ax, [a b b a], -k + 1 + [-0.3 -0.3 0.3 0.3], [0.949 0.329 0.176], 'EdgeColor', 'w');
        end
    end
    n = numel(segs);
    set(ax, 'YTick', (1 - n):y, 'YTickLabel', cellstr([flipud(segs(:)); flipud(lab(:))]), 'YLim', [0.4 - n, max(y, 1) + 0.6], 'XLim', [0, max(info.duration_s, 1)], ...
        'FontSize', 14, 'TickLabelInterpreter', 'none', 'Box', 'off', 'TickLength', [0 0]);
    xlabel(ax, 'Time in the recording (s)'); title(ax, char(name), 'Interpreter', 'none'); hold(ax, 'off'); drawnow
end

function saveSpec(spec, f)
    if ~isempty(f) && isfile(f) && ~strcmp(questdlg(sprintf('%s already exists. Replace it?', f), 'Save', 'Replace', 'Choose another name', 'Choose another name'), 'Replace'), f = ''; end
    if isempty(f)
        [n, p] = uiputfile('*.csv', 'Save the trigger spec as', 'trigger_spec.csv');
        if isequal(n, 0), disp('Not saved. The spec is still in the variable makeTriggerSpec returned.'), return, end
        f = fullfile(p, n);
    end
    writetable(spec, f);
    fprintf('\t Saved %s\n\t To use the spec, set spec = ''%s'' at the top of checkStudy.m and run its trigger section.\n', f, f);
end

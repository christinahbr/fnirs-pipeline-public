% out = triggerReport(cfg)
%
% Checks the triggers of every scan in a study before preprocessing, and builds a segmentation sheet. Works for NIRScout / NIRSport1
% (.evt / .hdr: 4-bit digital-input codes) and NIRSport2 / Aurora (.snirf / _lsl.tri / .nirs: integer values); see readTriggers.
% Writes three CSV files to cfg.outdir and returns them as tables:
%   triggers.csv        one row per trigger (after manual corrections): scan_id, group, subject, scan, code, label, onset_s, frame,
%                       occurrence (nth trigger with this code in the scan), source (file, or "manual")
%   trigger_report.csv  one row per scan: recording length, number of triggers, codes found, flags, details
%   segments.csv        one row per segment defined in the spec: start/end in s and samples, status (ok / needs_review) and why,
%                       and empty reviewer_ok / reviewer_notes columns for the person who checks it
%
% Flags that need no spec include inconsistent_across_subjects: the number of triggers of a code differs from what most recordings of
% the same scan have. A spec row with an expected_count for that code (e.g. 0-20 when the number may vary) replaces this comparison.
%
% cfg: the same fields as preprocessStudy to find the scans (rawdir, dataprefix, subjectsPerGroup, scansPerSubject, device, layout,
%      scanList, folders), plus:
%   spec            trigger spec: CSV file or table, one row per expected trigger code or segment (see below); optional
%   manual          manual corrections: CSV file or table (see below); optional
%   outdir          where the CSV files go (default rawdir/trigger_check; BIDS: rawdir/derivatives/trigger-check). Raw files are never changed.
%   closeSec        flag two triggers closer than this (default 1 s); same-sample triggers are always flagged
%   partnerTolSec   hyperscanning: flag partners whose trigger times (relative to their first trigger) differ by more than this (default 1 s)
%   matchTolSec     manual "remove" / "move": the file trigger must be within this of onset_s (default 1 s)
%   writeEvents     true = also write a BIDS-style <scan>_events.tsv per scan (onset, duration, trial_type, value) to outdir/events
%
% SPEC columns (one row per code, or per segment; blank cells = not used):
%   scan            which scans the row applies to: text with * wildcards matched against the scan name, e.g. *conversation*,
%                   *task-rest*, or * for all
%   code            trigger code (number), or a text label for .snirf files whose stim names are text
%   label           what the code means (copied into the outputs)
%   expected_count  how many triggers with this code each matching scan should have: a number, a range "2-3", or blank (any).
%                   A row with a blank code counts triggers of any code: blank code + expected_count 0 = the scan should have no
%                   triggers (e.g. rest scans), which clears the no_triggers flag and flags any trigger as extra.
%   segment         name of a segment to cut (e.g. rest, convo_beliefs); blank = this row only checks counts
%   occurrence      which trigger with this code starts the segment: 1 = first, 2 = second, ..., blank = every one (one segment each)
%   offset_s        seconds from that trigger to the segment start (default 0; may be negative)
%   duration_s      segment length in s; or leave blank and give end_code
%   end_code        the segment ends at a later trigger with this code (with end_occurrence; or the next one after the start)
%   end_occurrence  which trigger with end_code ends the segment (counted over the whole scan), blank = the first after the start
%   For NIRScout tasks that send several pulses per event, or that mark phases only by their order (e.g. the 4th trigger of a block
%   is the conversation start), use occurrence / end_occurrence.
%
% MANUAL columns: scan_id (as in trigger_report.csv), action (add / remove / move), code, onset_s, new_onset_s (move only), note.
%   add: a trigger the file is missing (e.g. a researcher's log or the video says when the conversation started); remove: a spurious
%   trigger (the nearest one with this code within matchTolSec); move: a trigger at the wrong time. Every manual change is labelled
%   "manual" in triggers.csv and listed in the report, so it stays visible.
function out = triggerReport(cfg)
    def = struct('spec', [], 'manual', [], 'outdir', '', 'closeSec', 1, 'partnerTolSec', 1, 'matchTolSec', 1, 'writeEvents', false);
    f = fieldnames(def);
    for k = 1:numel(f), if ~isfield(cfg, f{k}) || (isempty(cfg.(f{k})) && ~islogical(def.(f{k}))), cfg.(f{k}) = def.(f{k}); end, end
    pcfg = rmfield(cfg, intersect(fieldnames(cfg), f)); pcfg.planOnly = true; pcfg.allowCountMismatch = true;
    plan = preprocessStudy(pcfg);
    scans = plan.scans;
    if isempty(cfg.outdir)
        if plan.bids, cfg.outdir = fullfile(cfg.rawdir, 'derivatives', 'trigger-check'); else, cfg.outdir = fullfile(cfg.rawdir, 'trigger_check'); end
    end
    if ~exist(cfg.outdir, 'dir'), mkdir(cfg.outdir); end
    spec = readSpec(cfg.spec); manual = readManual(cfg.manual);
    device = 0; if isfield(cfg, 'device') && ~isempty(cfg.device), device = cfg.device; end

    allT = {}; rep = cell(height(scans), 10); segs = {}; counted = repmat({strings(0, 1)}, height(scans), 1);
    for r = 1:height(scans)
        id = string(scans.saveName{r}); grp = ""; if plan.hyper, grp = string(scans.group{r}); end; subj = string(scans.subject{r});
        scanName = scanLabel(scans.scanfolder{r});
        [T, info] = readTriggers(scans.scanfolder{r}, device);
        flags = {}; details = [info.problems, info.notes];   % notes are listed in details but are not flags
        [T, mflags] = applyManual(T, manual(manual.scan_id == id, :), cfg.matchTolSec);
        details = [details, mflags];
        T.occurrence = zeros(height(T), 1);
        for c = unique(T.code)', i = find(T.code == c | (isnan(c) & isnan(T.code))); T.occurrence(i) = (1:numel(i))'; end
        if isempty(T), flags{end+1} = 'no_triggers'; end %#ok<AGROW>
        if any(contains(info.problems, 'no recognizable raw files')), flags{end+1} = 'no_raw_files'; end %#ok<AGROW>
        if any(contains(info.problems, 'disagree')), flags{end+1} = 'files_disagree'; end %#ok<AGROW>
        if ~isempty(mflags), flags{end+1} = 'manual_changes'; end %#ok<AGROW>
        gaps = diff(T.onset_s);
        if any(gaps == 0 | diff(T.frame) == 0), flags{end+1} = 'same_sample_triggers'; details{end+1} = sprintf('%d pairs of triggers on the same sample', nnz(diff(T.frame) == 0)); end %#ok<AGROW>
        nClose = nnz(gaps > 0 & gaps < cfg.closeSec);
        if nClose, flags{end+1} = 'close_together'; details{end+1} = sprintf('%d pairs less than %g s apart', nClose, cfg.closeSec); end %#ok<AGROW>
        if any(T.onset_s > info.duration_s), flags{end+1} = 'after_recording_end'; end %#ok<AGROW>
        % expected codes and counts
        rows = spec(wildMatch(scanName, spec.scan) | wildMatch(id, spec.scan), :);
        if ~isempty(rows)
            known = rows.code;
            unexpected = setdiff(T.code(~isnan(T.code)), known(~isnan(known)));
            if ~isempty(unexpected), flags{end+1} = 'unexpected_code'; details{end+1} = ['codes not in the spec: ' mat2str(unexpected')]; end %#ok<AGROW>
            for q = 1:height(rows)
                if isnan(rows.code(q)) && rows.code_text(q) == "", n = height(T);          % blank code = triggers of any code
                elseif isnan(rows.code(q)), n = nnz(T.label == rows.code_text(q)); else, n = nnz(T.code == rows.code(q)); end
                if n < rows.count_min(q), flags{end+1} = 'missing_trigger'; details{end+1} = sprintf('code %s (%s): %d found, expected %s', rows.code_text(q), rows.label(q), n, rows.expected_count(q)); end %#ok<AGROW>
                if n > rows.count_max(q), flags{end+1} = 'extra_trigger'; details{end+1} = sprintf('code %s (%s): %d found, expected %s', rows.code_text(q), rows.label(q), n, rows.expected_count(q)); end %#ok<AGROW>
            end
            noneExpected = any(isnan(rows.code) & rows.code_text == "" & rows.count_max == 0);
            if noneExpected, flags = flags(~strcmp(flags, 'no_triggers')); end                      % e.g. rest scans: none expected
            counted{r} = rows.code_text(rows.expected_count ~= "" & rows.code_text ~= "");            % the spec sets these counts
            if noneExpected, counted{r} = "*"; end
            segs = [segs; makeSegments(T, rows(rows.segment ~= "", :), info, id, grp, subj, scanName)]; %#ok<AGROW>
            T.label = labelCodes(T, rows);
        end
        T = addvars(T, repmat(id, height(T), 1), repmat(grp, height(T), 1), repmat(subj, height(T), 1), repmat(scanName, height(T), 1), ...
            'Before', 1, 'NewVariableNames', {'scan_id', 'group', 'subject', 'scan'});
        allT{end+1} = T; %#ok<AGROW>
        codes = unique(T.code(~isnan(T.code)))';
        codeList = strjoin(arrayfun(@(c) sprintf('%g:%d', c, nnz(T.code == c)), codes, 'UniformOutput', false), ' ');
        rep(r, :) = {id, grp, subj, scanName, scans.scanIndex(r), info.duration_s, height(T), string(codeList), string(strjoin(unique(flags, 'stable'), ';')), string(strjoin(details, ' | '))};
        if cfg.writeEvents, writeEventsTsv(T, info, cfg.outdir, id); end
    end
    report = cell2table(rep, 'VariableNames', {'scan_id', 'group', 'subject', 'scan', 'scan_number', 'recording_s', 'n_triggers', 'codes', 'flags', 'details'});
    triggers = vertcat(allT{:});
    if plan.hyper, report = partnerCheck(report, triggers, cfg.partnerTolSec); end
    report = subjectCheck(report, triggers, counted);
    if isempty(segs)
        segments = table();
    else
        segments = vertcat(segs{:});
    end
    if ~isempty(plan.problems)
        warning('triggerReport:folders', 'The folders do not match the design:\n  %s', strjoin(plan.problems, '\n  '));
    end
    writetable(report, fullfile(cfg.outdir, 'trigger_report.csv'));
    writetable(triggers, fullfile(cfg.outdir, 'triggers.csv'));
    if ~isempty(segments), writetable(segments, fullfile(cfg.outdir, 'segments.csv')); end
    fprintf('\n\t Trigger check: %d scans, %d with flags. Files in %s\n', height(report), nnz(report.flags ~= ""), cfg.outdir);
    out = struct('report', report, 'triggers', triggers, 'segments', segments, 'folderProblems', {plan.problems}, 'outdir', cfg.outdir);
end

% ---------------------------------------------------------------------------------------------------------------------------
% scan names matched against spec patterns with * wildcards (whole name, case-insensitive)
function tf = wildMatch(name, patterns)
    tf = false(numel(patterns), 1);
    for k = 1:numel(patterns)
        tf(k) = ~isempty(regexp(char(name), ['^' regexptranslate('wildcard', char(patterns(k))) '$'], 'once', 'ignorecase'));
    end
end

function n = scanLabel(path)
    [~, n, e] = fileparts(path); if ~isempty(e) && ~any(strcmpi(e, {'.snirf', '.nirs'})), n = [n e]; end
    n = string(regexprep(n, '_nirs$', ''));
end

function S = readSpec(spec)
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

function M = readManual(m)
    vn = {'scan_id', 'action', 'code', 'onset_s', 'new_onset_s', 'note'};
    if isempty(m), M = table(strings(0, 1), strings(0, 1), zeros(0, 1), zeros(0, 1), zeros(0, 1), strings(0, 1), 'VariableNames', vn); return, end
    if ischar(m) || isstring(m), o = detectImportOptions(m, 'Delimiter', ','); o = setvartype(o, 'string'); m = readtable(m, o); end
    for v = vn, if ~ismember(v{1}, m.Properties.VariableNames), m.(v{1}) = repmat(missing, height(m), 1); end, end
    M = m(:, vn);
    M.scan_id = string(M.scan_id); M.action = lower(strtrim(string(M.action))); M.note = fillmissing(string(M.note), 'constant', "");
    M.code = str2double(string(M.code)); M.onset_s = str2double(string(M.onset_s)); M.new_onset_s = str2double(string(M.new_onset_s));
end

function [T, msgs] = applyManual(T, M, tol)
    msgs = {};
    for k = 1:height(M)
        switch M.action(k)
            case "add"
                T = [T; table(M.code(k), "manual: " + M.note(k), M.onset_s(k), NaN, "manual", 'VariableNames', T.Properties.VariableNames)]; %#ok<AGROW>
                msgs{end+1} = sprintf('manual add: code %g at %.2f s (%s)', M.code(k), M.onset_s(k), M.note(k)); %#ok<AGROW>
            case {"remove", "move"}
                i = find(T.code == M.code(k)); [d, j] = min(abs(T.onset_s(i) - M.onset_s(k)));
                if isempty(i) || d > tol
                    msgs{end+1} = sprintf('manual %s NOT applied: no code %g within %g s of %.2f s', M.action(k), M.code(k), tol, M.onset_s(k)); %#ok<AGROW>
                elseif M.action(k) == "remove"
                    T(i(j), :) = []; msgs{end+1} = sprintf('manual remove: code %g at %.2f s (%s)', M.code(k), M.onset_s(k), M.note(k)); %#ok<AGROW>
                else
                    T.onset_s(i(j)) = M.new_onset_s(k); T.frame(i(j)) = NaN; T.source(i(j)) = "manual";
                    msgs{end+1} = sprintf('manual move: code %g %.2f -> %.2f s (%s)', M.code(k), M.onset_s(k), M.new_onset_s(k), M.note(k)); %#ok<AGROW>
                end
            otherwise
                msgs{end+1} = sprintf('manual row ignored: unknown action "%s"', M.action(k)); %#ok<AGROW>
        end
    end
    T = sortrows(T, {'onset_s', 'code'});
end

function lab = labelCodes(T, rows)
    lab = T.label;
    for q = 1:height(rows)
        if rows.label(q) ~= "" && ~isnan(rows.code(q)), lab(T.code == rows.code(q) & T.source ~= "manual") = rows.label(q); end
    end
end

function S = makeSegments(T, rows, info, id, grp, subj, scanName)
    S = {};
    fs = info.fs; dur = info.duration_s;
    for q = 1:height(rows)
        if isnan(rows.code(q)), starts = find(T.label == rows.code_text(q)); else, starts = find(T.code == rows.code(q)); end
        occ = 1:numel(starts);
        if ~isnan(rows.occurrence(q)), occ = rows.occurrence(q); end
        if isempty(starts) || any(occ > numel(starts))
            S{end+1} = segRow(id, grp, subj, scanName, rows.segment(q), occ(1), rows.code_text(q), NaN, NaN, fs, 'needs_review', ...
                sprintf('start trigger (code %s, occurrence %d) not found', rows.code_text(q), occ(1))); %#ok<AGROW>
            continue
        end
        for o = occ
            t0 = T.onset_s(starts(o)) + rows.offset_s(q); why = {};
            if ~isnan(rows.duration_s(q))
                t1 = t0 + rows.duration_s(q);
            elseif ~isnan(rows.end_code(q))
                e = find(T.code == rows.end_code(q));
                if ~isnan(rows.end_occurrence(q))                     % the nth trigger with end_code in the whole scan
                    if rows.end_occurrence(q) <= numel(e), e = e(rows.end_occurrence(q)); else, e = []; end
                else                                                   % the first trigger with end_code after the start
                    e = e(find(T.onset_s(e) > t0, 1));
                end
                if isempty(e), t1 = NaN; why{end+1} = sprintf('end trigger (code %g) not found', rows.end_code(q)); else, t1 = T.onset_s(e); end %#ok<AGROW>
                if ~isempty(e) && T.source(e) == "manual", why{end+1} = 'end trigger was added or moved by hand'; end %#ok<AGROW>
            else
                t1 = NaN; why{end+1} = 'spec gives neither duration_s nor end_code'; %#ok<AGROW>
            end
            if numel(starts) > 1 && isnan(rows.occurrence(q)), why{end+1} = sprintf('%d triggers with this code: check which is meant', numel(starts)); end %#ok<AGROW>
            if t0 < 0, why{end+1} = 'starts before the recording'; end %#ok<AGROW>
            if t1 > dur, why{end+1} = sprintf('ends %.1f s after the recording ends', t1 - dur); end %#ok<AGROW>
            if t1 <= t0, why{end+1} = 'ends before it starts'; end %#ok<AGROW>
            if any(T.source(starts(o)) == "manual"), why{end+1} = 'start trigger was added or moved by hand'; end %#ok<AGROW>
            st = 'ok'; if ~isempty(why), st = 'needs_review'; end
            S{end+1} = segRow(id, grp, subj, scanName, rows.segment(q), o, rows.code_text(q), t0, t1, fs, st, strjoin(why, '; ')); %#ok<AGROW>
        end
    end
    if isempty(S), S = {}; else, S = {vertcat(S{:})}; end
end

function R = segRow(id, grp, subj, scanName, seg, occ, code, t0, t1, fs, status, reason)
    R = table(id, grp, subj, scanName, seg, occ, string(code), t0, t1, t1 - t0, round(t0 * fs) + 1, round(t1 * fs) + 1, string(status), string(reason), "", "", ...
        'VariableNames', {'scan_id', 'group', 'subject', 'scan', 'segment', 'occurrence', 'start_code', 'start_s', 'end_s', 'duration_s', ...
        'start_frame', 'end_frame', 'status', 'reason', 'reviewer_ok', 'reviewer_notes'});
end

% Partners in a group should have the same triggers at the same times relative to their first trigger (one task, one clock offset).
% Partners' scans are paired by their number within the subject (1st scan with 1st scan, ...), since their folder names differ.
function report = partnerCheck(report, T, tol)
    groups = unique(report.group(report.group ~= ""), 'stable');
    for g = groups'
        rg = find(report.group == g);
        for s = unique(report.scan_number(rg))'
            ids = report.scan_id(rg(report.scan_number(rg) == s));
            if numel(ids) < 2, continue, end
            ref = T(T.scan_id == ids(1), :);
            for k = 2:numel(ids)
                other = T(T.scan_id == ids(k), :); msg = '';
                if height(other) ~= height(ref) || ~isequaln(other.code, ref.code)
                    msg = sprintf('partner %s has a different trigger sequence (%d vs %d triggers)', ids(1), height(other), height(ref));
                elseif height(ref) > 0
                    dev = max(abs((other.onset_s - other.onset_s(1)) - (ref.onset_s - ref.onset_s(1))));
                    if dev > tol, msg = sprintf('trigger times differ from partner %s by up to %.2f s', ids(1), dev); end
                end
                if ~isempty(msg)
                    for id = [ids(1), ids(k)]
                        i = find(report.scan_id == id);
                        report.flags(i) = strjoin(unique([split(report.flags(i), ';'); "partner_mismatch"]', 'stable'), ';');
                        report.flags(i) = regexprep(report.flags(i), '^;', '');
                        report.details(i) = strjoin([report.details(i), string(msg)], ' | ');
                    end
                end
            end
        end
    end
end

% The same scan should have the same triggers in every subject: compares the number of triggers of each code across subjects (and
% partners) and flags the recordings that differ (inconsistent_across_subjects). Codes whose count the spec sets are left out, since
% missing_trigger / extra_trigger already check them. Scans are matched by name without the group and subject, or by their number
% within the subject when the names do not match up.
function report = subjectCheck(report, T, counted)
    if isempty(T), return, end
    name = strings(height(report), 1);
    for r = 1:height(report), name(r) = bareScan(report.scan_id(r), [report.group(r), regexprep(report.subject(r), '^.*/', '')]); end
    if numel(unique(name)) > max(report.scan_number), name = string(report.scan_number); end
    key = string(T.code); key(isnan(T.code)) = T.label(isnan(T.code)); codes = unique(key);
    for s = unique(name)'
        rows = find(name == s); N = zeros(numel(rows), numel(codes));
        for k = 1:numel(rows)
            for c = 1:numel(codes), N(k, c) = nnz(T.scan_id == report.scan_id(rows(k)) & key == codes(c)); end
            N(k, ismember(codes, counted{rows(k)}) | any(counted{rows(k)} == "*")) = NaN;
        end
        msg = triggerConsistency(N, codes);
        for k = find(msg ~= "")'
            i = rows(k);
            report.flags(i) = regexprep(strjoin([report.flags(i), "inconsistent_across_subjects"], ';'), '^;', '');
            report.details(i) = regexprep(strjoin([report.details(i), msg(k)], ' | '), '^ \| ', '');
        end
    end
end

% The scan's name without the group and subject names in front of it (IPC_01_IPC_01_A_conv -> conv); "" when nothing is left.
function n = bareScan(n, names)
    names = names(names ~= ""); was = missing;
    while ~isequal(n, was)
        was = n;
        for k = 1:numel(names), n = regexprep(n, "^" + regexptranslate('escape', names(k)) + "([_-]+|$)", ''); end
    end
end

function writeEventsTsv(T, ~, outdir, id)
    d = fullfile(outdir, 'events'); if ~exist(d, 'dir'), mkdir(d); end
    E = table(T.onset_s, zeros(height(T), 1), T.label, T.code, 'VariableNames', {'onset', 'duration', 'trial_type', 'value'});
    writetable(E, fullfile(d, id + "_events.tsv"), 'FileType', 'text', 'Delimiter', '\t');
end

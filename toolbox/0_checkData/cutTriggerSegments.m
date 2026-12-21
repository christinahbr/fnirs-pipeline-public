% S = cutTriggerSegments(T, rows, info, id, grp, subj, scanName): the segments the spec rows define for one scan's triggers T (from
% readTriggers), as {table}, or {} if there are none. Used by triggerReport and by the preview in makeTriggerSpec.
function S = cutTriggerSegments(T, rows, info, id, grp, subj, scanName)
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
            if numel(starts) > 1 && isnan(rows.occurrence(q)) && ~isnan(rows.end_occurrence(q))   % every start would end at the same trigger
                why{end+1} = sprintf('%d start triggers share end_occurrence %d: leave end_occurrence empty or set occurrence', numel(starts), rows.end_occurrence(q)); %#ok<AGROW>
            end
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

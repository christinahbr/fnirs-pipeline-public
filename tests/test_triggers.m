function test_triggers()
% readTriggers and triggerReport: NIRScout (.evt digital-input bits + .hdr Events) and NIRSport2 / Aurora (.snirf stim, _lsl.tri) triggers,
% the spec (expected counts, segments by duration, by end code, by occurrence), manual corrections, partner checks.
% Synthetic NIRScout files.
%   cd fnirs-pipeline/tests; matlab -batch "test_triggers"
here = fileparts(mfilename('fullpath')); root = fileparts(here);
addpath(genpath(fullfile(root, 'toolbox')));
tmp = tempname; mkdir(tmp); cleanup = onCleanup(@() rmdir(tmp, 's'));
fail = 0; fs = 3.90625;

% ---- NIRScout encoding: code = DI1*1 + DI2*2 + DI3*4 + DI4*8 ----
d = fullfile(tmp, 'scout'); mkdir(d);
writeScout(d, fs, 2000, [40 1; 100 1; 300 4; 500 9], true);
[T, info] = readTriggers(d);
fail = fail + check(isequal(T.code', [1 1 4 9]) && isequal(T.frame', [40 100 300 500]) && isempty(info.problems) && info.device == 1, ...
    'NIRScout: .evt digital-input bits decoded (DI3 -> 4, DI1+DI4 -> 9) and agree with the .hdr Events');
fail = fail + check(abs(info.duration_s - 2000 / fs) < 1e-9 && abs(T.onset_s(2) - 100 / fs - 0.01) < 1e-9, 'NIRScout: onsets from the .hdr times, recording length from the .wl1');
d2 = fullfile(tmp, 'scout2'); mkdir(d2);
writeScout(d2, fs, 2000, [40 1; 100 1; 300 4], true); hdrDrop(d2);
[~, info2] = readTriggers(d2);
fail = fail + check(~isempty(info2.problems) && contains(info2.problems{1}, 'disagree'), 'NIRScout: .evt and .hdr that disagree are reported');

% ---- a dyad study: spec, flags, manual corrections, partners, segments ----
R = fullfile(tmp, 'study');
tr.D1.a = [40 1; 820 2];            tr.D1.b = [40 1; 820 2];                 % clean pair
tr.D2.a = [40 1; 42 1; 820 2; 900 7]; tr.D2.b = [40 1];                      % a: two code-1 0.5 s apart + unexpected 7; b: code 2 missing
for g = {'D1', 'D2'}
    for p = {'a', 'b'}
        f = fullfile(R, ['SIM_' g{1}], ['SIM_' g{1} '_' p{1}], ['SIM_' g{1} '_' p{1} '_rest']); mkdir(f);
        writeScout(f, fs, 1000, tr.(g{1}).(p{1}), true);
    end
end
spec = table(["*rest*"; "*rest*"; "*rest*"; "*rest*"], ["1"; "2"; "1"; "1"], ["start"; "stop"; ""; ""], ["1"; "1"; ""; ""], ...
    [""; ""; "rest180"; "rest_to_stop"], ["1"; ""; "1"; "1"], [""; ""; "180"; ""], [""; ""; ""; "2"], ...
    'VariableNames', {'scan', 'code', 'label', 'expected_count', 'segment', 'occurrence', 'duration_s', 'end_code'});
o = triggerReport(struct('rawdir', R, 'dataprefix', 'SIM', 'subjectsPerGroup', 2, 'scansPerSubject', 1, 'spec', spec, 'outdir', fullfile(tmp, 'out1')));
fl = @(id) o.report.flags(o.report.scan_id == id);
fail = fail + check(fl("SIM_D1_SIM_D1_a_rest") == "" && fl("SIM_D1_SIM_D1_b_rest") == "", 'clean pair: no flags');
fa = fl("SIM_D2_SIM_D2_a_rest"); fb = fl("SIM_D2_SIM_D2_b_rest");
fail = fail + check(contains(fa, 'extra_trigger') && contains(fa, 'unexpected_code') && contains(fa, 'close_together') && contains(fa, 'partner_mismatch'), ...
    sprintf('flags: extra, unexpected code, close together, partner mismatch (%s)', fa));
fail = fail + check(contains(fb, 'missing_trigger') && contains(fb, 'partner_mismatch'), sprintf('flags: missing trigger, partner mismatch (%s)', fb));
S = o.segments; s1 = S(S.scan_id == "SIM_D1_SIM_D1_a_rest", :);
r180 = s1(s1.segment == "rest180", :); rts = s1(s1.segment == "rest_to_stop", :);
fail = fail + check(abs(r180.start_s - (40 / fs + 0.01)) < 1e-9 && abs(r180.duration_s - 180) < 1e-9 && r180.status == "ok", 'segment by duration: starts at the trigger, 180 s');
fail = fail + check(abs(rts.end_s - (820 / fs + 0.01)) < 1e-9 && rts.status == "ok", 'segment by end code: ends at the code-2 trigger');
sb = S(S.scan_id == "SIM_D2_SIM_D2_b_rest" & S.segment == "rest_to_stop", :);
fail = fail + check(sb.status == "needs_review" && contains(sb.reason, 'end trigger'), 'missing end trigger: segment marked needs_review with the reason');
fail = fail + check(isfile(fullfile(tmp, 'out1', 'trigger_report.csv')) && isfile(fullfile(tmp, 'out1', 'segments.csv')) && isfile(fullfile(tmp, 'out1', 'triggers.csv')), ...
    'trigger_report.csv, triggers.csv and segments.csv written');
% manual corrections: add the missing stop for D2 b, remove a's duplicate and its unexpected code
man = table(["SIM_D2_SIM_D2_b_rest"; "SIM_D2_SIM_D2_a_rest"; "SIM_D2_SIM_D2_a_rest"; "SIM_D2_SIM_D2_a_rest"], ["add"; "remove"; "remove"; "move"], ...
    [2; 1; 7; 2], [820 / fs + 0.01; 42 / fs + 0.01; 900 / fs + 0.01; 820 / fs + 0.01], [NaN; NaN; NaN; 820 / fs + 0.01], ["from session log"; "double pulse"; "spurious"; "check"], ...
    'VariableNames', {'scan_id', 'action', 'code', 'onset_s', 'new_onset_s', 'note'});
o2 = triggerReport(struct('rawdir', R, 'dataprefix', 'SIM', 'subjectsPerGroup', 2, 'scansPerSubject', 1, 'spec', spec, 'manual', man, 'outdir', fullfile(tmp, 'out2')));
fa2 = o2.report.flags(o2.report.scan_id == "SIM_D2_SIM_D2_a_rest"); fb2 = o2.report.flags(o2.report.scan_id == "SIM_D2_SIM_D2_b_rest");
sb2 = o2.segments(o2.segments.scan_id == "SIM_D2_SIM_D2_b_rest" & o2.segments.segment == "rest_to_stop", :);
fail = fail + check(fa2 == "manual_changes" && fb2 == "manual_changes", sprintf('manual add / remove / move fix the flags and are reported (%s | %s)', fa2, fb2));
fail = fail + check(sb2.status == "needs_review" && contains(sb2.reason, 'by hand') && any(o2.triggers.source == "manual"), ...
    'added trigger is labelled "manual" in triggers.csv, and a segment that uses it is marked needs_review');
fail = fail + check(sum(contains(o2.report.details, 'manual')) == 2, 'every manual change is listed in the report details');

% ---- the same scan across subjects ----
R = fullfile(tmp, 'across'); ev = {[40 1; 800 2], [45 1; 700 2], [50 1], [40 1; 800 2]};      % subject 3 lacks code 2; times differ, which is fine
for k = 1:4, for q = {'rest', 'task'}, f = fullfile(R, sprintf('S%d', k), q{1}); mkdir(f); if q{1} == "rest", e = ev{k}; else, e = [60 5]; end; writeScout(f, fs, 1000, e, true); end, end
cf = struct('rawdir', R, 'subjectsPerGroup', 1, 'scansPerSubject', 2, 'outdir', fullfile(tmp, 'out4'));
o4 = triggerReport(cf); i = o4.report.scan_id == "S3_rest";
fail = fail + check(o4.report.flags(i) == "inconsistent_across_subjects" && all(o4.report.flags(~i) == "") && contains(o4.report.details(i), 'code 2: 0 here, 1 in 3 of 4'), ...
    sprintf('a scan with fewer triggers than in the other subjects is flagged, the others are not (%s)', o4.report.details(i)));
cf.spec = table(["*rest*"], ["2"], ["0-1"], 'VariableNames', {'scan', 'code', 'expected_count'}); cf.spec(2, :) = {"*", "1", ""}; cf.spec(3, :) = {"*", "5", ""}; o5 = triggerReport(cf);
fail = fail + check(all(o5.report.flags == ""), 'no such flag for a code whose count the spec sets (0-1)');
cf = rmfield(cf, 'spec'); cf.folders = {'S2', 'S3'}; o6 = triggerReport(cf); i = contains(o6.report.scan_id, 'rest');
fail = fail + check(all(o6.report.flags(i) == "inconsistent_across_subjects") && all(o6.report.flags(~i) == ""), 'two subjects that differ: no majority, so both are flagged');

if fail == 0, fprintf('ALL TRIGGER TESTS PASSED\n'); else, error('%d trigger test(s) failed', fail); end
end

% NIRScout-style raw files: .hdr (SamplingRate + Events: time code frame; times = frame/fs + 0.01), .evt (frame + DI1..DI8), .wl1 (n lines)
function writeScout(d, fs, n, ev, withHdrEvents)
    lines = "";
    if withHdrEvents
        for k = 1:size(ev, 1), lines = lines + sprintf('%.6f\t%d\t%d\n', ev(k, 1) / fs + 0.01, ev(k, 2), ev(k, 1)); end
    end
    fid = fopen(fullfile(d, 'NIRS.hdr'), 'w');
    fprintf(fid, '[GeneralInfo]\nDevice="NIRScoutX 64x32"\n[ImagingParameters]\nSamplingRate=%.6f\nShortBundles=0\n[Markers]\nEvents="#\n%s#"\n[DataStructure]\n', fs, lines); fclose(fid);
    fid = fopen(fullfile(d, 'NIRS.evt'), 'w');
    for k = 1:size(ev, 1), b = bitget(ev(k, 2), 1:8); fprintf(fid, '%d', ev(k, 1)); fprintf(fid, '\t%d', b); fprintf(fid, '\n'); end
    fclose(fid);
    fid = fopen(fullfile(d, 'NIRS.wl1'), 'w'); fprintf(fid, '%s\n', repmat("0.1 0.1", n, 1)); fclose(fid);
end

function hdrDrop(d)   % remove the last Events line from the .hdr
    txt = fileread(fullfile(d, 'NIRS.hdr')); L = splitlines(string(txt));
    i = find(startsWith(L, '#"'), 1); L(i - 1) = [];
    fid = fopen(fullfile(d, 'NIRS.hdr'), 'w'); fprintf(fid, '%s\n', L); fclose(fid);
end

function f = check(cond, msg), f = ~cond; if cond, r = 'PASS'; else, r = 'FAIL'; end; fprintf('  [%s] %s\n', r, msg); end

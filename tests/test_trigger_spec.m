function test_trigger_spec()
% makeTriggerSpec: the pop-up trigger spec builder, with stand-in dialogs (tests/dialog_stubs) and synthetic NIRScout recordings. The saved
% file is read back by triggerReport, so the questions, the file and the segments are checked together.
%   cd fnirs-pipeline/tests; matlab -batch "test_trigger_spec"
here = fileparts(mfilename('fullpath')); addpath(genpath(fullfile(fileparts(here), 'toolbox')));
stubs = fullfile(here, 'dialog_stubs'); addpath(stubs); tmp = tempname; mkdir(tmp);
cleanup = onCleanup(@() finish(stubs, tmp)); fail = 0; fs = 10;
R = fullfile(tmp, 'study');
for s = ["S01" "S02"]
    writeScout(fullfile(R, s, s + "_rest"), fs, 4000, zeros(0, 2));
    writeScout(fullfile(R, s, s + "_conv"), fs, 9000, [100 1; 1000 3; 2000 3; 3000 3; 4000 3; 8000 3; 8500 9]);
end
conv = char(fullfile(R, 'S01', 'S01_conv')); rest = char(fullfile(R, 'S01', 'S01_rest'));

% ---- one spec for two kinds of scan: segment by triggers, segment after every trigger, a scan without triggers ----
f = fullfile(tmp, 'trigger_spec.csv');
ask({2, {'conv'}, {'10'}, ...                                    % scans whose name contains conv; some scans also have code 10
     {'start', '1'}, {'beliefs, part 1', '5'}, {'end', 'x'}, {'end', '0-1'}, {'rest marker', ''}, ...   % "x" is not a count: asked again
     'Define a segment', 2, 5, 1 + 3 + 1, {'', '0'}, {'convo', '0'}, 'Keep', ...    % 4th code 3 to the 5th code 3; a blank name is asked again
     'Define a segment', 2, 1, 1, {'convo', '-2', '30'}, {'block', '-2', '30'}, 'Keep', ...   % 30 s from 2 s before every code 3; the name was taken
     'Define a segment', 1, 2, 1, {'unwanted', '0', '5'}, 'Drop', 'Done', ...
     'Yes, add them', rest, 2, {'rest'}, {''}, 'Yes, none expected', 'No, finish'});
spec = makeTriggerSpec(conv, f);
fail = fail + check(isempty(getappdata(0, 'dlgQueue')), 'every scripted answer was used');
fail = fail + check(isequal(spec.code', ["1" "3" "3" "9" "10" ""]) && isequal(spec.scan', ["*conv*" "*conv*" "*conv*" "*conv*" "*conv*" "*rest*"]) && ...
    isequal(spec.expected_count', ["1" "5" "" "0-1" "" "0"]), 'one row per code, one more for a second segment, and the expected counts');
fail = fail + check(isequal(spec{2, 5:10}, ["convo" "4" "0" "" "3" "5"]) && isequal(spec{3, 5:10}, ["block" "" "-2" "30" "" ""]) && ~any(spec.segment == "unwanted"), ...
    'segments are written as chosen, and a dropped segment is not');
o = triggerReport(struct('rawdir', R, 'subjectsPerGroup', 1, 'scansPerSubject', 2, 'spec', f, 'outdir', fullfile(tmp, 'out')));
fail = fail + check(~any(contains(o.report.flags, ["missing" "extra" "unexpected" "no_triggers"])), 'triggerReport reads the file, and the counts match');
c = o.segments(o.segments.segment == "convo", :); b = o.segments(o.segments.segment == "block", :);
fail = fail + check(height(c) == 2 && all(abs(c.duration_s - 400) < 1e-6) && height(b) == 10 && all(abs(b.duration_s - 30) < 1e-6) && abs(b.start_s(1) - 98.01) < 1e-6, ...
    'the segments cut by triggerReport are the ones chosen');

% ---- every scan, the next trigger as the end, save dialog, no question about other scans ----
ask({1, {''}, {'', '1'}, {'', '5'}, {'', '1'}, 'Define a segment', 3, 1, 1 + 1, {'tail', '0'}, 'Drop', 'Done', {'saved.csv', tmp}});
s2 = makeTriggerSpec(conv);
fail = fail + check(all(s2.scan == "*") && height(s2) == 3 && isfile(fullfile(tmp, 'saved.csv')), 'every scan (*): no question about other scans, and the save dialog is used');

% ---- canceling saves nothing; an existing file is not replaced without asking ----
ask({2, {'conv'}, {''}, {}}); g = fullfile(tmp, 'none.csv'); s3 = makeTriggerSpec(conv, g);
fail = fail + check(isempty(s3) && ~isfile(g), 'cancel: empty table and no file');
before = fileread(f); ask({1, {''}, {'', '1'}, {'', '5'}, {'', '1'}, 'Done', 'Choose another name', {0, 0}}); makeTriggerSpec(conv, f);
fail = fail + check(strcmp(before, fileread(f)), 'an existing file is kept unless the user says replace');

% ---- a folder without recordings is asked for again; a name that does not contain the text ----
ask({rest, 2, {'conv'}, 'Change it', {'rest'}, {''}, 'Yes, none expected', 'No, finish', {'r.csv', tmp}});
s4 = makeTriggerSpec(tmp);
fail = fail + check(height(s4) == 1 && s4.scan == "*rest*" && s4.expected_count == "0", 'wrong folder and mismatched text are asked again');
if fail == 0, fprintf('ALL PASSED\n'); else, error('%d test(s) failed', fail); end
end

function ask(q), setappdata(0, 'dlgQueue', q); setappdata(0, 'dlgLog', {}); end
function finish(stubs, tmp), rmpath(stubs); rmdir(tmp, 's'); close all; end
function f = check(cond, msg), f = ~cond; if cond, r = 'PASS'; else, r = 'FAIL'; end; fprintf('  [%s] %s\n', r, msg); end

function writeScout(d, fs, n, ev)
    d = char(d); mkdir(d); lines = "";
    for k = 1:size(ev, 1), lines = lines + sprintf('%.6f\t%d\t%d\n', ev(k, 1) / fs + 0.01, ev(k, 2), ev(k, 1)); end
    fid = fopen(fullfile(d, 'NIRS.hdr'), 'w');
    fprintf(fid, '[GeneralInfo]\nDevice="NIRScoutX 64x32"\n[ImagingParameters]\nSamplingRate=%.6f\nShortBundles=0\n[Markers]\nEvents="#\n%s#"\n[DataStructure]\n', fs, lines); fclose(fid);
    fid = fopen(fullfile(d, 'NIRS.evt'), 'w');
    for k = 1:size(ev, 1), fprintf(fid, '%d', ev(k, 1)); fprintf(fid, '\t%d', bitget(ev(k, 2), 1:8)); fprintf(fid, '\n'); end
    fclose(fid);
    fid = fopen(fullfile(d, 'NIRS.wl1'), 'w'); fprintf(fid, '%s\n', repmat("0.1 0.1", n, 1)); fclose(fid);
end

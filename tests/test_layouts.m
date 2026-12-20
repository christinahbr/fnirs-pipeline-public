function test_layouts()
% Data organizations: BIDS (sub-*/[ses-*/]nirs/*_nirs.*, groups from participants.tsv, output in derivatives/), a scan list for any
% other organization, and device detection from the files.
%   cd fnirs-pipeline/tests; matlab -batch "test_layouts"
here = fileparts(mfilename('fullpath')); root = fileparts(here);
addpath(genpath(fullfile(root, 'toolbox')));
tmp = tempname; mkdir(tmp); cleanup = onCleanup(@() rmdir(tmp, 's'));
fail = 0;

% ---- BIDS, dyads, two tasks, one with two sessions ----
R = fullfile(tmp, 'bids'); mkdir(R);
writeText(fullfile(R, 'dataset_description.json'), '{"Name": "test", "BIDSVersion": "1.10.0"}');
writeText(fullfile(R, 'participants.tsv'), sprintf('participant_id\tgroup\nsub-01\tdyad-A\nsub-02\tdyad-A\nsub-03\tdyad-B\nsub-04\tdyad-B\n'));
for s = 1:4
    nd = fullfile(R, sprintf('sub-%02d', s), 'nirs'); mkdir(nd);
    for task = {'rest', 'talk'}, writeNirs(fullfile(nd, sprintf('sub-%02d_task-%s_nirs.nirs', s, task{1})), 10 * s + numel(task{1})); end
end
o = preprocessStudy(struct('rawdir', R, 'subjectsPerGroup', 2, 'scansPerSubject', 2, 'motionCorr', 'none'));
f = fullfile(R, 'derivatives', 'fnirs-pipeline', 'sub-03', 'nirs', 'sub-03_task-talk_desc-preprocessed_nirs.mat');
fail = fail + check(height(o.scans) == 8 && all(strcmp(o.scans.status, 'processed')) && isfile(f) && ...
    isfile(strrep(f, 'desc-preprocessed', 'desc-nonoisych')) && ~isfile(strrep(f, 'desc-preprocessed', 'desc-nouncertainch')) && isfile(fullfile(R, 'derivatives', 'fnirs-pipeline', 'dataset_description.json')), ...
    'BIDS detected automatically; groups from participants.tsv; output in derivatives/fnirs-pipeline with desc- names');
fail = fail + check(isequal(o.scans.topIndex', [1 1 1 1 2 2 2 2]) && strcmp(o.scans.group{5}, 'dyad-B'), 'BIDS: trim-time indices follow (group, subject, scan)');
o = preprocessStudy(struct('rawdir', R, 'subjectsPerGroup', 2, 'scansPerSubject', 2, 'motionCorr', 'none'));
fail = fail + check(all(strcmp(o.scans.status, 'exists')), 'BIDS: a second run skips scans already processed');
ok = false; try, preprocessStudy(struct('rawdir', R, 'subjectsPerGroup', 3, 'scansPerSubject', 2, 'motionCorr', 'none')); catch e, ok = contains(e.message, 'group dyad-A has 2 subjects, expected 3'); end
fail = fail + check(ok, 'BIDS: group sizes checked against subjectsPerGroup');
R2 = fullfile(tmp, 'bids2'); copyfile(R, R2); delete(fullfile(R2, 'participants.tsv')); rmdir(fullfile(R2, 'derivatives'), 's');
ok = false; try, preprocessStudy(struct('rawdir', R2, 'subjectsPerGroup', 2, 'scansPerSubject', 2, 'motionCorr', 'none')); catch e, ok = strcmp(e.identifier, 'preprocessStudy:bidsGroups'); end
fail = fail + check(ok, 'BIDS hyperscanning without participants.tsv: clear error');
o = preprocessStudy(struct('rawdir', R2, 'subjectsPerGroup', 1, 'scansPerSubject', 2, 'motionCorr', 'none'));
fail = fail + check(height(o.scans) == 8, 'BIDS single subjects need no participants.tsv');

% ---- scan list: data organized GROUP/fNIRS/SCAN/SUBJECT (any other organization) ----
R4 = fullfile(tmp, 'scanlist'); rows = strings(0, 4);
for g = ["001", "002"]
    for sc = ["conversation", "rest"]
        for p = ["Subject1", "Subject2"]
            d = fullfile(R4, g, 'fNIRS', sc, p); mkdir(d); writeNirs(fullfile(d, 'NIRS.nirs'), str2double(g) + strlength(sc));
            rows(end+1, :) = [g, p, sc, fullfile(g, 'fNIRS', sc, p)]; %#ok<AGROW>
        end
    end
end
L = array2table(rows, 'VariableNames', {'group', 'subject', 'scan', 'path'}); writetable(L, fullfile(tmp, 'scans.csv'));
o = preprocessStudy(struct('rawdir', R4, 'scanList', fullfile(tmp, 'scans.csv'), 'subjectsPerGroup', 2, 'scansPerSubject', 2, 'motionCorr', 'none'));
fail = fail + check(height(o.scans) == 8 && all(strcmp(o.scans.status, 'processed')) && ...
    isfile(fullfile(R4, 'PreProcessedFiles', '002', 'Subject2', 'rest', '002_Subject2_rest_preprocessed.mat')), ...
    'scan list (CSV): any folder organization; output PreProcessedFiles/GROUP/SUBJECT/SCAN');

% ---- one bad scan does not stop the run; output folder; overwrite ----
R5 = fullfile(tmp, 'robust');
for p = ["SIM_01", "SIM_02", "SIM_03"], d = fullfile(R5, p); mkdir(d); writeNirs(fullfile(d, 'rec.nirs'), double(extractAfter(p, 4)) + 1); end
fid = fopen(fullfile(R5, 'SIM_02', 'rec.nirs'), 'w'); fwrite(fid, 'not a mat file'); fclose(fid);      % corrupt file
mkdir(fullfile(R5, 'SIM_04'));                                                                           % folder with no data
outd = fullfile(tmp, 'out_elsewhere');
c = struct('rawdir', R5, 'subjectsPerGroup', 1, 'scansPerSubject', [], 'motionCorr', 'none', 'outputDir', outd, 'allowCountMismatch', true);
o = preprocessStudy(c);
st = string(o.scans.status);
fail = fail + check(st(1) == "processed" && startsWith(st(2), "error") && st(3) == "processed", 'a scan that fails is reported as an error and the other scans are still processed');
fail = fail + check(isfile(fullfile(outd, 'SIM_03', 'SIM_03_preprocessed.mat')) && ~isfolder(fullfile(R5, 'PreProcessedFiles')), 'outputDir: outputs go there, nothing is written into the data folder');
fail = fail + check(any(contains(o.problems, 'SIM_04 has no scans')) && ~isfolder(fullfile(outd, 'SIM_04')), 'an empty subject folder is reported by the folder check and leaves no marker behind');
d1 = dir(fullfile(outd, 'SIM_01', 'SIM_01_preprocessed.mat')); pause(1.1);
o2 = preprocessStudy(c); c.overwrite = true; o3 = preprocessStudy(c); d3 = dir(fullfile(outd, 'SIM_01', 'SIM_01_preprocessed.mat'));
fail = fail + check(string(o2.scans.status{1}) == "exists" && string(o3.scans.status{1}) == "processed" && d3.datenum > d1.datenum, ...
    'rerun skips existing output; overwrite = true redoes it');
fail = fail + check(istable(o3.shortChannels) && isfile(fullfile(outd, 'short_channel_summary.csv')) && ...
    all(ismember({'channel','share_passed','median_sci','median_intensity_vs_long'}, o3.shortChannels.Properties.VariableNames)), ...
    'study-level short-channel summary: one row per short channel, written to short_channel_summary.csv');
txtAuto = evalc('preprocessStudy(c)'); cYes = c; cYes.shortChannels = 'yes'; txtYes = evalc('preprocessStudy(cYes)');
fail = fail + check(count(string(txtAuto), "SHORT-CHANNEL REGRESSION IS ON") == 1 && contains(txtAuto, 'attached') && ~contains(txtYes, 'SHORT-CHANNEL REGRESSION IS ON'), ...
    'default ("auto") with short channels: one notice asking to confirm the optodes were attached; none when the study said yes');

% ---- corrected triggers from triggerReport are used for s, and every output gets an events.tsv ----
R6 = fullfile(tmp, 'trig');
for p = ["SIM_01", "SIM_02"], d = fullfile(R6, p); mkdir(d); writeNirs(fullfile(d, 'rec.nirs'), double(extractAfter(p, 4)) + 7); end
c6 = struct('rawdir', R6, 'subjectsPerGroup', 1, 'scansPerSubject', 1, 'motionCorr', 'none');
o = preprocessStudy(c6); L = load(fullfile(R6, 'PreProcessedFiles', 'SIM_01', 'SIM_01_preprocessed.mat'), 's', 't', 'triggerSource', 'events');
E = readtable(fullfile(R6, 'PreProcessedFiles', 'SIM_01', 'SIM_01_events.tsv'), 'FileType', 'text', 'Delimiter', '\t');
fail = fail + check(L.triggerSource == "raw files" && height(E) == 1 && abs(E.onset - L.t(30)) < 1e-9, 'no trigger check: file triggers, events.tsv lists them');
man = table(["SIM_01"; "SIM_01"], ["add"; "remove"], [2; 1], [100; L.t(30)], [NaN; NaN], ["video start from log"; "false start"], ...
    'VariableNames', {'scan_id', 'action', 'code', 'onset_s', 'new_onset_s', 'note'});
triggerReport(struct('rawdir', R6, 'subjectsPerGroup', 1, 'scansPerSubject', 1, 'manual', man));
c6.overwrite = true; o = preprocessStudy(c6);
L = load(fullfile(R6, 'PreProcessedFiles', 'SIM_01', 'SIM_01_preprocessed.mat'), 's', 't', 'triggerSource', 'events');
L2 = load(fullfile(R6, 'PreProcessedFiles', 'SIM_02', 'SIM_02_preprocessed.mat'), 's', 'triggerSource');
fail = fail + check(startsWith(L.triggerSource, "corrected list") && nnz(L.s) == 1 && L.s(round(100 * 5) + 1, end) == 1 && height(L.events) == 1 && L.events.value == 2, ...
    'triggerReport corrections (add + remove) are applied to s and events; raw files unchanged');
fail = fail + check(startsWith(L2.triggerSource, "corrected list") && nnz(L2.s) == 1, 'scans without corrections keep their checked triggers');
mkdir(fullfile(R6, 'SIM_03')); writeNirs(fullfile(R6, 'SIM_03', 'rec.nirs'), 30); lastwarn('');
o = preprocessStudy(c6); [~, wid] = lastwarn; L3 = load(fullfile(R6, 'PreProcessedFiles', 'SIM_03', 'SIM_03_preprocessed.mat'), 'triggerSource');
fail = fail + check(strcmp(wid, 'preprocessScan:notInTriggerReport') && contains(L3.triggerSource, 'not in the trigger report'), 'a scan the trigger check did not cover keeps its file triggers, with a warning');
c6.triggers = 'none'; o = preprocessStudy(c6); L = load(fullfile(R6, 'PreProcessedFiles', 'SIM_01', 'SIM_01_preprocessed.mat'), 'triggerSource');
fail = fail + check(L.triggerSource == "raw files", 'triggers = ''none'' ignores the trigger check');

% ---- scans without triggers; "no triggers expected" in the spec; a study where no scan has triggers ----
R7 = fullfile(tmp, 'notrig');
for p = ["SIM_01", "SIM_02"], d = fullfile(R7, p); mkdir(d); writeNirs(fullfile(d, 'rec.nirs'), double(extractAfter(p, 4)) + 11); end
f2 = fullfile(R7, 'SIM_02', 'rec.nirs'); W = load(f2, '-mat'); W.s(:) = 0; save(f2, '-struct', 'W', '-mat');
c7 = struct('rawdir', R7, 'subjectsPerGroup', 1, 'scansPerSubject', 1);
o = triggerReport(c7); fl = string(o.report.flags);
fail = fail + check(fl(1) == "inconsistent_across_subjects" && contains(fl(2), "no_triggers") && o.report.n_triggers(2) == 0, 'triggerReport runs without a spec; a scan without triggers is listed and flagged no_triggers (and the two subjects differ)');
spec = table(["SIM_02"; "SIM_01"], [NaN; 1], ["none expected"; "start"], ["0"; "1"], 'VariableNames', {'scan', 'code', 'label', 'expected_count'});
o = triggerReport(setfield(c7, 'spec', spec)); fl = string(o.report.flags); %#ok<SFLD>
fail = fail + check(all(fl == ""), 'spec row with a blank code and expected_count 0 clears no_triggers for that scan');
c7b = c7; c7b.motionCorr = 'none'; o = preprocessStudy(c7b); L = load(fullfile(R7, 'PreProcessedFiles', 'SIM_02', 'SIM_02_preprocessed.mat'), 's', 'events', 'triggerSource');
fail = fail + check(nnz(L.s) == 0 && height(L.events) == 0 && startsWith(L.triggerSource, "corrected list"), 'a checked scan with no triggers: empty s and events, no error');
R8 = fullfile(tmp, 'notrig_all'); d = fullfile(R8, 'SIM_01'); mkdir(d); copyfile(f2, fullfile(d, 'rec.nirs'));
c8 = struct('rawdir', R8, 'subjectsPerGroup', 1, 'scansPerSubject', 1, 'motionCorr', 'none'); triggerReport(c8); o = preprocessStudy(c8);
fail = fail + check(strcmp(o.scans.status{1}, 'processed'), 'a study where no scan has triggers (empty triggers.csv) still preprocesses');

% ---- review fixes (2026-11-01) ----
% partners whose scan folders have the same name get different ids, so their triggers are not merged
R10 = fullfile(tmp, 'samename');
for g = ["D1", "D2"], for p = ["alice", "bob"], for sc = ["rest", "task"]
    d = fullfile(R10, g, p, sc); mkdir(d); writeNirs(fullfile(d, 'rec.nirs'), strlength(p) + strlength(sc) + double(extractAfter(g, 1)));
end, end, end
o = triggerReport(struct('rawdir', R10, 'subjectsPerGroup', 2, 'scansPerSubject', 2));
fail = fail + check(numel(unique(o.report.scan_id)) == 8 && any(o.report.scan_id == "D1_alice_rest") && all(o.report.n_triggers == 1), ...
    'hyperscan partners with same-named scan folders get distinct ids (D1_alice_rest, D1_bob_rest); triggers not merged');
% planning a BIDS dataset (checkStudy, triggerReport) writes nothing into it
R11 = fullfile(tmp, 'bidsplan'); nd = fullfile(R11, 'sub-01', 'nirs'); mkdir(nd); writeText(fullfile(R11, 'dataset_description.json'), '{"Name": "t", "BIDSVersion": "1.10.0"}');
writeNirs(fullfile(nd, 'sub-01_task-rest_nirs.nirs'), 3);
preprocessStudy(struct('rawdir', R11, 'subjectsPerGroup', 1, 'scansPerSubject', 1, 'planOnly', true));
fail = fail + check(~isfolder(fullfile(R11, 'derivatives')), 'planning a BIDS dataset writes nothing into it');
% events.tsv value = the trigger code, also when the spec gives the code a label; a file whose clock does not start at 0
R12 = fullfile(tmp, 'clock'); d = fullfile(R12, 'SIM_01'); mkdir(d); writeNirs(fullfile(d, 'rec.nirs'), 4);
W = load(fullfile(d, 'rec.nirs'), '-mat'); W.t = W.t + 100; W.s = [W.s, zeros(size(W.s))]; W.s(300, 2) = 1; save(fullfile(d, 'rec.nirs'), '-struct', 'W', '-mat');
spec = table(["*"; "*"], [1; 2], ["start"; "video"], ["1"; "1"], 'VariableNames', {'scan', 'code', 'label', 'expected_count'});
c12 = struct('rawdir', R12, 'subjectsPerGroup', 1, 'scansPerSubject', 1, 'motionCorr', 'none');
o = triggerReport(setfield(c12, 'spec', spec)); preprocessStudy(c12); %#ok<SFLD>
L = load(fullfile(R12, 'PreProcessedFiles', 'SIM_01', 'SIM_01_preprocessed.mat'), 's', 'events', 't');
fail = fail + check(abs(o.triggers.onset_s(1) - (L.t(30) - L.t(1))) < 1e-9 && isequal(find(L.s(:, 1))', 30) && isequal(find(L.s(:, 2))', 300) && ...
    isequal(L.events.value', [1 2]) && isequal(L.events.trial_type', ["start" "video"]), ...
    'clock starting at 100 s: trigger times from the first sample, corrected triggers on the right samples; events value = code even with spec labels');

% ---- folderRename: lists first, renames folders only, leaves output folders alone ----
R9 = fullfile(tmp, 'rename'); mkdir(fullfile(R9, 'A1', 'rest')); mkdir(fullfile(R9, 'IPC_B2', 'task')); mkdir(fullfile(R9, 'PreProcessedFiles'));
writeText(fullfile(R9, 'A1', 'rest', 'NIRS.wl1'), 'x');
pl = folderRename(R9, 'IPC', 0, 1);
fail = fail + check(height(pl) == 3 && isfolder(fullfile(R9, 'A1')), 'folderRename without apply only lists the renames');
folderRename(R9, 'IPC', 0, 1, true);
fail = fail + check(isfile(fullfile(R9, 'IPC_A1', 'IPC_rest', 'NIRS.wl1')) && isfolder(fullfile(R9, 'IPC_B2', 'IPC_task')) && isfolder(fullfile(R9, 'PreProcessedFiles')), ...
    'folderRename renames subject and scan folders (files keep their names; PreProcessedFiles untouched)');

% ---- checkStudy runs end to end (inputs set, no dialogs) ----
src = fileread(fullfile(root, 'toolbox', '0_checkData', 'checkStudy.m'));
src = regexprep(src, '(?m)^rawdir\s*=\s*'''';', sprintf('rawdir = ''%s'';', R7));
src = strrep(src, 'addpath(genpath(fileparts(fileparts(mfilename(''fullpath'')))));', '');
cs = fullfile(tmp, 'checkStudyRun.m'); writeText(cs, src); addpath(tmp); evalc('checkStudyRun'); rmpath(tmp);
fail = fail + check(isfile(fullfile(R7, 'trigger_check', 'trigger_report.csv')) && isfolder(fullfile(R7, 'trigger_check', 'events')), 'checkStudy.m runs the folder check and the trigger check');

if fail == 0, fprintf('ALL LAYOUT TESTS PASSED\n'); else, error('%d layout test(s) failed', fail); end
end

function writeNirs(file, seed)
    nL = 8; nS = 2; nC = nL + nS;
    SD = struct('Lambda', [760 850], 'SpatialUnit', 'mm', 'nSrcs', nC, 'nDets', nC);
    SD.SrcPos = [(1:nC)' * 40, zeros(nC, 2)];
    SD.DetPos = SD.SrcPos + [[30 * ones(nL, 1); 8 * ones(nS, 1)], zeros(nC, 2)];
    ch = (1:nC)'; SD.MeasList = [[ch ch ones(nC, 2)]; [ch ch ones(nC, 1) 2 * ones(nC, 1)]];
    n = 1200; t = (0:n-1)' / 5; rng(seed);
    shared = filter(1, [1 -0.99], randn(n, 1)); shared = shared / std(shared);
    d = 1000 * exp(-(0.02 * randn(n, 2 * nC) + 0.05 * shared * ones(1, 2 * nC))); s = zeros(n, 1); s(30) = 1; aux = zeros(n, 1); %#ok<NASGU>
    save(file, 'd', 's', 't', 'SD', 'aux', '-mat');
end

function writeText(f, txt), fid = fopen(f, 'w'); fwrite(fid, txt); fclose(fid); end
function f = check(cond, msg), f = ~cond; if cond, r = 'PASS'; else, r = 'FAIL'; end; fprintf('  [%s] %s\n', r, msg); end

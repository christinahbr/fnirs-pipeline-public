% cfg = loadTriggerList(cfg)
%
% Loads triggerReport's corrected triggers for preprocessing (used by preprocessStudy and helperScripts/practiceProcess). cfg.triggers:
% 'auto' = triggers.csv in triggerReport's default folder (rawdir/trigger_check, BIDS: rawdir/derivatives/trigger-check) if it exists;
% a path to a triggers.csv (with its trigger_report.csv next to it); '' or 'none' = the raw files' triggers. Sets cfg.triggerList
% (file, triggers, checked scan ids) or [] ; preprocessScan then replaces s with the corrected triggers for every checked scan.
function cfg = loadTriggerList(cfg)
    cfg.triggerList = [];
    f = char(string(cfg.triggers));
    if isempty(f) || strcmpi(f, 'none'), return, end
    if strcmpi(f, 'auto')
        if cfg.bidsOutput, d = fullfile(cfg.rawdir, 'derivatives', 'trigger-check'); else, d = fullfile(cfg.rawdir, 'trigger_check'); end
        f = fullfile(d, 'triggers.csv');
        if ~isfile(f), fprintf('\t Triggers: from the raw files (no %s; run triggerReport to check and correct them)\n', f); return, end
    elseif ~isfile(f)
        error('preprocessStudy:triggers', 'triggers file not found: %s', f);
    end
    rf = fullfile(fileparts(f), 'trigger_report.csv');
    if ~isfile(rf), error('preprocessStudy:triggers', 'trigger_report.csv is missing next to %s (run triggerReport again)', f); end
    o = detectImportOptions(f, 'TextType', 'string'); o = setvartype(o, intersect({'scan_id', 'label', 'source'}, o.VariableNames), 'string');
    T = readtable(f, o);
    o = detectImportOptions(rf, 'TextType', 'string'); o = setvartype(o, 'scan_id', 'string');
    R = readtable(rf, o);
    cfg.triggerList = struct('file', f, 'triggers', T, 'checked', R.scan_id);
    fprintf('\t Triggers: corrected list from %s (%d scans checked)\n', f, height(R));
end

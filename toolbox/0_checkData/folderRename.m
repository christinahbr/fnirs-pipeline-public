% plan = folderRename(rawdir, dataprefix, hyperscan, multiscan, apply)
%
% Adds a prefix to the data folders that do not start with it (PREFIX_<old name>), for the nested-folder layout:
%   hyperscan 0: rawdir/SUBJECT/[SCAN/]          hyperscan 1: rawdir/GROUP/SUBJECT/[SCAN/]
%   multiscan 1: the subjects' scan folders are renamed too.
% A prefix is optional for preprocessing (preprocessStudy uses every folder when dataprefix is ''); it is still needed by the optional
% compile step and is useful when the data folder also holds folders that are not data.
%
% apply = false (default) only lists what would be renamed; run again with apply = true to rename. Only folders are renamed, never
% files; hidden folders and the pipeline's output folders (PreProcessedFiles, trigger_check, derivatives) are left alone.
% Returns a table of every rename (old and new full paths), in the order it is applied.
%
% Rewritten 2026-10-30. The fNIRSpreProcessing version renamed raw files sitting directly in a subject folder, failed after renaming a
% subject folder when scans had to be renamed too, failed on names shorter than the prefix, and also renamed output folders.
function plan = folderRename(rawdir, dataprefix, hyperscan, multiscan, apply)
    if nargin < 5 || isempty(apply), apply = false; end
    dataprefix = char(dataprefix);
    if isempty(dataprefix), error('folderRename:prefix', 'Give the prefix to add.'); end
    old = strings(0, 1); new = strings(0, 1);
    for a = subfolders(rawdir)'                                           % groups (hyperscan) or subjects
        aNew = target(rawdir, a.name, dataprefix); add(fullfile(rawdir, a.name), aNew);
        if hyperscan
            for b = subfolders(fullfile(rawdir, a.name))'                 % subjects in a group
                bNew = target(aNew, b.name, dataprefix); add(fullfile(aNew, b.name), bNew);
                if multiscan
                    for c = subfolders(fullfile(rawdir, a.name, b.name))', add(fullfile(bNew, c.name), target(bNew, c.name, dataprefix)); end
                end
            end
        elseif multiscan
            for c = subfolders(fullfile(rawdir, a.name))', add(fullfile(aNew, c.name), target(aNew, c.name, dataprefix)); end
        end
    end
    plan = table(old, new, 'VariableNames', {'old', 'new'});
    if isempty(plan), fprintf('Every folder already starts with %s; nothing to rename.\n', dataprefix); return, end
    fprintf('%d folders to rename:\n', height(plan)); fprintf('  %s  ->  %s\n', [plan.old'; plan.new']);
    clash = plan.new(isfolder(plan.new));
    if ~isempty(clash), error('folderRename:exists', 'Nothing renamed: %s already exists, so a folder would be moved inside it. Resolve this first.', clash(1)); end
    if ~apply, fprintf('Nothing renamed yet. Run again with apply = true to rename them.\n'); return, end
    for k = 1:height(plan)                                                 % parents first; children's paths already use the new parent
        if isfolder(plan.new(k)), error('folderRename:exists', 'Stopped after %d renames: %s already exists.', k - 1, plan.new(k)); end
        [ok, msg] = movefile(plan.old(k), plan.new(k));
        if ~ok, error('folderRename:move', 'Could not rename %s: %s', plan.old(k), msg); end
    end
    fprintf('Renamed %d folders.\n', height(plan));

    function add(from, to)                 % from = current path (parent already renamed), to = new path
        if ~strcmp(from, to), old(end+1, 1) = string(from); new(end+1, 1) = string(to); end
    end
end

function d = subfolders(p)
    d = dir(p);
    d = d([d.isdir] & ~startsWith({d.name}, '.') & ~ismember(lower({d.name}), {'preprocessedfiles', 'trigger_check', 'derivatives'}));
end

function to = target(parent, name, prefix)
    if startsWith(name, prefix), to = fullfile(parent, name); else, to = fullfile(parent, [prefix '_' name]); end
end

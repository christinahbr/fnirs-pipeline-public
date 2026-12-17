% d = dataFiles(pattern): dir(pattern) without hidden files. A folder that has been on a Mac can hold ._<name> metadata files next to the real
% ones, and they match the same patterns (._rec.nirs, ._rec_probeInfo.mat) and sort first.
function d = dataFiles(pattern)
    d = dir(pattern);
    d = d(~startsWith({d.name}, '.'));
end

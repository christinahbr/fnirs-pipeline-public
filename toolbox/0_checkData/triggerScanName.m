% n = triggerScanName(path): the scan name trigger specs are matched against (the scan folder's name, or a BIDS file's name without _nirs).
function n = triggerScanName(path)
    [~, n, e] = fileparts(path); if ~isempty(e) && ~any(strcmpi(e, {'.snirf', '.nirs'})), n = [n e]; end
    n = string(regexprep(n, '_nirs$', ''));
end

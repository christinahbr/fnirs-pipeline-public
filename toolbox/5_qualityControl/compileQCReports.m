% T = compileQCReports(root, outfile)
% Concatenates every *_qc_summary.csv found under root into one table (one row per scan).
function T = compileQCReports(root, outfile)
    L = dir(fullfile(root, '**', '*_qc_summary.csv')); T = table();
    for k = 1:numel(L)
        x = readtable(fullfile(L(k).folder, L(k).name), 'TextType', 'string');
        if isempty(T), T = x; else, T = [T; x]; end %#ok<AGROW>
    end
    if nargin > 1 && ~isempty(outfile), writetable(T, outfile); end
end

% msg = triggerConsistency(N, codes)
%
% Compares how many triggers of each code the recordings of one scan have (every subject's rest scan, for example).
%   N      recordings x codes: the number of triggers; NaN = do not compare (recording missing, or the spec already sets the count)
%   codes  the name of each code (string)
%   msg    one string per recording: how it differs, "" when it does not
% A recording is reported when its count differs from the count that more than half of the recordings have. When no count is that
% common, there is no telling which recordings are the odd ones, so all of them are reported. Trigger times are not compared, since
% they differ between subjects in self-paced tasks.
function msg = triggerConsistency(N, codes)
    msg = strings(size(N, 1), 1);
    for c = 1:size(N, 2)
        v = N(:, c); ok = ~isnan(v); n = nnz(ok);
        if n < 2 || isscalar(unique(v(ok))), continue, end
        m = mode(v(ok)); nm = nnz(v == m);
        if nm > n / 2
            rows = find(ok & v ~= m); rest = sprintf('%d in %d of %d recordings of this scan', m, nm, n);
        else
            rows = find(ok); u = unique(v(ok));
            rest = ['no number is shared by most recordings (' strjoin(arrayfun(@(x) sprintf('%d in %d of %d', x, nnz(v == x), n), u', 'UniformOutput', false), ', ') ')'];
        end
        for r = rows'
            msg(r) = strjoin([msg(r), string(sprintf('code %s: %d here, %s', codes(c), v(r), rest))], '; ');
        end
    end
    msg = regexprep(msg, '^; ', '');
end

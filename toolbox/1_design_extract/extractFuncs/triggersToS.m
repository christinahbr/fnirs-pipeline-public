% s = triggersToS(trigInfo, t)
% Trigger matrix (samples x trigger names) from the trigger table of snirfExtract: each trigger is marked at the sample nearest its
% onset, one column per trigger name in order of first appearance. With no triggers, s is one all-zero column.
function s = triggersToS(trigInfo, t)
    conds = unique(trigInfo.Condition, 'stable');
    s = zeros(numel(t), max(1, numel(conds)));
    for k = 1:height(trigInfo)
        [~, idx] = min(abs(t(:) - trigInfo.Onset(k)));
        s(idx, strcmp(conds, trigInfo.Condition{k})) = 1;
    end
end

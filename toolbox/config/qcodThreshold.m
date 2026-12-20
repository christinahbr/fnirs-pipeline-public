% thr = qcodThreshold(P, samprate)  QCoD threshold for removeBadChannels from the parameters (intercept - slope * samprate).
function thr = qcodThreshold(P, samprate)
    thr = P.badChannels.qcodIntercept - P.badChannels.qcodSlopePerHz * samprate;
end

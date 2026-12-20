% [trims, primary] = edgeProtocolTrims(P, opts)
%
% The edge-trim values of the edge-handling protocol (docs/METHOD_NOTES.md), all from the parameter set:
%   primary trim      = P.isc.edgeSec (the cap, 10 s at most); opts.primaryTrimSec may lower it but never raise it above the cap
%   sensitivity trims = P.isc.edgeTrimSensitivitySec (0, 5, 10 s); opts.trimsSec may replace them
% Errors if any trim (or the primary) is above P.isc.edgeSec: the trim at each end of an analysis window is never more than the cap.
function [trims, primary] = edgeProtocolTrims(P, opts)
    if nargin < 2, opts = struct(); end
    cap = P.isc.edgeSec;
    primary = cap; if isfield(opts, 'primaryTrimSec') && ~isempty(opts.primaryTrimSec), primary = opts.primaryTrimSec; end
    sens = P.isc.edgeTrimSensitivitySec; if isfield(opts, 'trimsSec') && ~isempty(opts.trimsSec), sens = opts.trimsSec; end
    trims = unique([sens(:)' primary]);
    if any(trims > cap) || any(trims < 0)
        error('edgeProtocol:trimAboveCap', 'edge trim must be between 0 and %g s at each end (isc.edgeSec); got %s', cap, mat2str(trims));
    end
end

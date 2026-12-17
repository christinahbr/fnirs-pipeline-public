% H_neuronal = spatialPCFilter(H, coords, sigmaDeg)
%
% Principal component spatial filter (Zhang, Noah & Hirsch, 2016, Neurophotonics 3(1):015004, doi:10.1117/1.NPh.3.1.015004):
% separates the global (widespread) part of fNIRS signals from the local part, using each principal component's spatial pattern.
%   H = U*S*V'                 singular value decomposition; H is time x channels, one hemoglobin species at a time (their eq. 1)
%   G(r) = exp(-r^2/(2*sigma^2))   Gaussian in r, the arc length between two channels on a sphere centered at the anterior commissure,
%                              in degrees; the paper uses sigma = 50 deg (eq. 2)
%   V* = V smoothed by G       discrete convolution of each column of V over the channels (eq. 3)
%   H_global = U*S*V*'         (eq. 4);   H_neuronal = H - H_global (eq. 5)
% The paper does not state how the discrete kernel is scaled; here each channel's weights sum to 1, so a spatially uniform pattern is
% unchanged by the smoothing. It needs wide head coverage: the paper notes the area of activation must be a small part of the coverage.
%
% H      : time x channels, no NaN
% coords : channels x 3, channel positions with the origin at the anterior commissure (MNI-like coordinates, any length unit)
% sigmaDeg : kernel width in degrees (motionCorrection.spatialPCSigmaDeg)
%
% Rewritten 2026-11-01 to match the paper. The earlier version (from preprocessingfNIRS) used exp(-r^2/50) with r on a unit sphere, a kernel
% nearly flat across the head, and needed the Mapping Toolbox.
function [H_neuronal, H_global] = spatialPCFilter(H, coords, sigmaDeg)
    [U, S, V] = svd(H, 'econ');
    C = size(H, 2); r = zeros(C);
    for a = 1:C
        for b = a+1:C                         % central angle between the two channels = arc length on the sphere, in degrees
            r(a, b) = atan2d(norm(cross(coords(a, :), coords(b, :))), dot(coords(a, :), coords(b, :))); r(b, a) = r(a, b);
        end
    end
    G = exp(-r.^2 / (2 * sigmaDeg^2));
    G = G ./ sum(G, 2);
    H_global = U * S * (G * V)';
    H_neuronal = H - H_global;
end

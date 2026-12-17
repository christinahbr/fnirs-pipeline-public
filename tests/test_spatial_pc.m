function test_spatial_pc()
% Spatial PC filter (motionCorr 2) against Zhang, Noah & Hirsch (2016): on synthetic channels spread over a head-sized sphere.
%   cd fnirs-pipeline/tests; matlab -batch "test_spatial_pc"
here = fileparts(mfilename('fullpath')); addpath(genpath(fullfile(here, '..', 'toolbox')));
fail = 0; rng(3);
% channels on a hemisphere (cm), origin at the center of the sphere
az = linspace(0, 330, 12) * pi / 180; el = [20 45 70] * pi / 180; [A, E] = meshgrid(az, el);
coords = 8 * [cos(E(:)) .* cos(A(:)), cos(E(:)) .* sin(A(:)), sin(E(:))]; C = size(coords, 1);
n = 2000; g = filter(1, [1 -0.95], randn(n, 1)); g = g / std(g); l = filter(1, [1 -0.95], randn(n, 1)); l = l / std(l);
focal = 5; Hg = g * ones(1, C); Hl = zeros(n, C); Hl(:, focal) = l; H = Hg + 0.5 * Hl + 0.02 * randn(n, C);
[N, Gl] = spatialPCFilter(H, coords, 50);
fail = fail + check(norm(N + Gl - H, 'fro') < 1e-8 * norm(H, 'fro'), 'H_neuronal + H_global = H (eqs. 4-5)');
others = setdiff(1:C, focal);
fail = fail + check(median(std(N(:, others)) ./ std(H(:, others))) < 0.35, 'a signal shared by all channels is removed');
fail = fail + check(corr(N(:, focal), l) > 0.9, 'a signal in one channel is kept');
U = spatialPCFilter(g * ones(1, C), coords, 50);
fail = fail + check(max(abs(U(:))) < 1e-8, 'a spatially uniform pattern is entirely global (kernel weights sum to 1)');
% kernel: sigma in degrees on arc length, against the paper's formula written out for these channels
r = zeros(C); for i = 1:C, for j = 1:C, u = coords(i, :) / norm(coords(i, :)); v = coords(j, :) / norm(coords(j, :)); r(i, j) = acosd(max(min(dot(u, v), 1), -1)); end, end
K = exp(-r.^2 / (2 * 50^2)); K = K ./ sum(K, 2); [Us0, S0, V0] = svd(H, 'econ');
fail = fail + check(norm(N - (H - Us0 * S0 * (K * V0)'), 'fro') < 1e-8 * norm(H, 'fro'), 'result equals eqs. 1-5 written out with G = exp(-r^2/(2*50^2)), r in degrees of arc');
Nn = spatialPCFilter(H, coords, 1);
fail = fail + check(norm(Nn, 'fro') < 1e-6 * norm(H, 'fro') && norm(N, 'fro') > 100 * norm(Nn, 'fro'), 'kernel width acts as a width in degrees: at 1 deg each channel is smoothed only with itself, so everything counts as "global"');
Us = spatialPCFilter(H, coords * 10, 50);
fail = fail + check(norm(Us - N, 'fro') < 1e-8 * norm(N, 'fro'), 'the result does not change with the length unit of the coordinates');
% through the pipeline: HbO and HbR filtered separately, short channels untouched, HbT = HbO + HbR
nL = C; nS = 2; nC = nL + nS; SD = struct('Lambda', [760 850], 'SpatialUnit', 'mm', 'nSrcs', nC, 'nDets', nC);
pos = [coords * 10; coords(1:2, :) * 10]; SD.SrcPos = pos; SD.DetPos = pos + [[30 * ones(nL, 1); 8 * ones(nS, 1)], zeros(nC, 2)];
ch = (1:nC)'; SD.MeasList = [[ch ch ones(nC, 2)]; [ch ch ones(nC, 1) 2 * ones(nC, 1)]]; SD.MeasListAct = ones(2 * nC, 1);
t = (0:n-1)' / 5; OD = 0.02 * randn(n, 2 * nC) + 0.05 * g * ones(1, 2 * nC); d = 1000 * exp(-OD); co = [coords; coords(1:2, :)];
P = pipelineParams(); [c2, ~, i2] = fNIRSFilterPipeline(d, SD, 5, 'spatialPC', co, t, false, struct('params', P)); c7 = fNIRSFilterPipeline(d, SD, 5, 'none', [], t, false, struct('params', P));
fail = fail + check(isequaln(c2(:, :, nL+1:nC), c7(:, :, nL+1:nC)) && norm(squeeze(c2(:, 3, 1)) - squeeze(c2(:, 1, 1)) - squeeze(c2(:, 2, 1))) < 1e-12, 'pipeline: short channels untouched; HbT = HbO + HbR after filtering');
fail = fail + check(median(std(squeeze(c2(:, 1, 1:nL))) ./ std(squeeze(c7(:, 1, 1:nL)))) < 0.7 && median(std(squeeze(c2(:, 2, 1:nL))) ./ std(squeeze(c7(:, 2, 1:nL)))) < 0.7, 'pipeline: the shared signal is reduced in both HbO and HbR compared with no filter');
ok = false; try, fNIRSFilterPipeline(d, SD, 5, 'spatialPC', [], t, false, struct('params', P)); catch e, ok = strcmp(e.identifier, 'fNIRSFilterPipeline:noCoords'); end
fail = fail + check(ok, 'no coordinates: a clear error');
if fail == 0, fprintf('ALL SPATIAL PC TESTS PASSED\n'); else, error('%d spatial PC test(s) failed', fail); end
end
function f = check(cond, msg), f = ~cond; if cond, r = 'PASS'; else, r = 'FAIL'; end; fprintf('  [%s] %s\n', r, msg); end

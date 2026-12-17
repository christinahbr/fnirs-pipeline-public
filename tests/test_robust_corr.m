function test_robust_corr()
% Robust correlation (robustCorr, AnalyzIR robust_corrcoef2 port) and the isc.robust option of the ISC tools.
%   cd fnirs-pipeline; matlab -batch "addpath('tests'); test_robust_corr"
here = fileparts(mfilename('fullpath')); addpath(genpath(fullfile(here, '..', 'toolbox')));
fail = 0;
% fixture: same data as the 2026-12-07 check against AnalyzIR itself (max difference 0); a shared 11-sample artifact drives plain r
rng(7); n = 2000; s = cumsum(randn(n,1))/20; a = s + randn(n,1); b = 0.5*s + randn(n,1);
a(500:510) = a(500:510) + 40; b(500:510) = b(500:510) + 35; a(1200) = NaN;
R = robustCorr([a b]); ok = isfinite(a); c = corrcoef(a(ok), b(ok));
fail = fail + check(abs(R(1,2) - 0.043980282107) < 1e-9, sprintf('robustCorr reproduces AnalyzIR robust_corrcoef2 on the fixture (r = %.6f)', R(1,2)));
fail = fail + check(abs(c(1,2) - 0.882479284741) < 1e-9 && R(1,2) < 0.2, 'a shared motion artifact drives plain r (0.88) but not robust r');
% without outliers the two agree closely
rng(3); x = randn(3000,1); y = 0.5*x + randn(3000,1); R2 = robustCorr([x y]); c2 = corrcoef(x, y);
fail = fail + check(abs(R2(1,2) - c2(1,2)) < 0.03, sprintf('no outliers: robust %.3f vs plain %.3f', R2(1,2), c2(1,2)));
% iscCensored: default Pearson, option robust
X1 = [a b]; X2 = [b a]; P = pipelineParams();
Rp = iscCensored(X1, X2, [], struct('params', P)); Rr = iscCensored(X1, X2, [], struct('params', P, 'robust', true));
fail = fail + check(~Rp.robust && Rr.robust && Rr.r(1) < Rp.r(1), 'iscCensored: robust option lowers the artifact-driven correlation');
if fail == 0, fprintf('ALL ROBUST TESTS PASSED\n'); else, error('%d test(s) failed', fail); end
end
function f = check(cond, msg), f = ~cond; fprintf('  [%s] %s\n', ternary(cond, 'PASS', 'FAIL'), msg); end
function s = ternary(c, a, b), if c, s = a; else, s = b; end, end

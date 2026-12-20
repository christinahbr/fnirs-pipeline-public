function test_zero_intensity()
% Zero-intensity samples (detector dropout) must not crash the pipeline: short gaps are filled, long ones flag the channel.
here = fileparts(mfilename('fullpath')); addpath(genpath(fullfile(here,'..','toolbox')));
N = 6; fs = 5.086; n = 4000; t = (0:n-1)'/fs; rng(5);
SD = struct(); SD.Lambda = [760 850]; SD.SpatialUnit = 'mm'; SD.nSrcs = N; SD.nDets = N;
SD.SrcPos = [(1:N)'*10, zeros(N,2)]; SD.DetPos = SD.SrcPos + [30*ones(N,1), zeros(N,2)]; ch = (1:N)';
SD.MeasList = [[ch ch ones(N,1) ones(N,1)]; [ch ch ones(N,1) 2*ones(N,1)]]; SD.MeasListAct = ones(2*N,1);
slow = filter(1,[1 -0.995],randn(n,1)); slow = slow/std(slow);
od = zeros(n,2*N); for c = 1:2*N, od(:,c) = 0.02*slow + 0.01*sin(2*pi*1.1*t) + 0.003*randn(n,1); end
d = 1000*exp(-od);
d(1000:1003, 2) = 0;                 % 4-sample dropout (< 2 s): should be filled in, channel kept
d(2000:2019, 4+N) = 0;               % 20-sample dropout (~4 s, second wavelength): should flag channel 4
thr = 0.6 - 0.03*fs; fail = 0;
[dc, mask] = removeBadChannels(d, fs, 2, thr);
fail = fail + check(all(isfinite(dc(:))) && all(dc(:) > 0), 'zeros are replaced by positive values (no zero or NaN left)');
fail = fail + check(mask(2) == 1 && mask(4) == 0 && numel(mask) == N, sprintf('short dropout keeps channel 2; long dropout (second wavelength) flags channel 4 (flagged: %s)', mat2str(find(mask==0))));
SDm = SD; SDm.MeasListAct = [mask'; mask'];
ok = true; try, [c,~,info] = fNIRSFilterPipeline(dc, SDm, fs, 'wavelet', [], t, false, struct('bandpassHz',[0.008 0.2])); catch, ok = false; end
fail = fail + check(ok && all(isfinite(c(:))), 'wavelet pipeline runs on the cleaned data and returns finite output');
ok2 = true; try, [c2,~,info2] = fNIRSFilterPipeline(d, SD, fs, 'wavelet', [], t, false, struct('bandpassHz',[0.008 0.2])); catch, ok2 = false; end   % raw zeros straight in
fail = fail + check(ok2 && all(isfinite(c2(:))) && info2.nNonFiniteOD > 0, sprintf('safety net: raw zeros fed straight to the pipeline are filled (%d non-finite OD samples recorded)', info2.nNonFiniteOD));
% regression: small NEGATIVE readings (ordinary noise in some recordings) must be left alone, only exact zeros are dropouts
dn = d; dn(500:560, 1) = -1e-6*abs(randn(61,1)) - 1e-9;
[dnc, mn] = removeBadChannels(dn, fs, 2, thr);
fail = fail + check(isequal(dnc(500:560,1), dn(500:560,1)) && mn(1) == mask(1), 'negative readings are not treated as dropouts');
if fail == 0, fprintf('ALL ZERO-INTENSITY TESTS PASSED\n'); else, error('%d test(s) failed', fail); end
end
function f = check(cond,msg), f = ~cond; if cond, r='PASS'; else, r='FAIL'; end; fprintf('  [%s] %s\n', r, msg); end

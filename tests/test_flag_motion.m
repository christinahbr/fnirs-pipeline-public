function test_flag_motion()
% flagMotionWindows on synthetic optical data with an injected spike (no data files needed).
here = fileparts(mfilename('fullpath')); addpath(genpath(fullfile(here,'..','toolbox')));
N = 6; fs = 5.086; n = 3000; rng(2); t = (0:n-1)'/fs;
SD = struct(); SD.Lambda = [760 850]; SD.nSrcs = N; SD.nDets = N; ch = (1:N)';
SD.MeasList = [[ch ch ones(N,1) ones(N,1)]; [ch ch ones(N,1) 2*ones(N,1)]]; SD.MeasListAct = ones(2*N,1);
slow = filter(1,[1 -0.995],randn(n,1)); slow = slow/std(slow);
od = 0.01*randn(n,2*N) + 0.02*slow*ones(1,2*N);
od(1500:1503, 2) = od(1500:1503, 2) + 0.6;  od(1500:1503, 2+N) = od(1500:1503, 2+N) + 0.5;   % spike in channel 2, both wavelengths
d = 1000*exp(-od);
F = flagMotionWindows(d, SD, fs, struct('bandpassHz', []));
fail = 0;
fail = fail + check(any(F.chan(1498:1506, 2)) && ~any(F.chan(1:1300, 2)), 'spike in channel 2 is flagged, only around the spike');
fail = fail + check(all(F.chan(1500:1503, 2)) && F.fracChan(2) < 0.05, sprintf('flagged window covers the spike (%.1f%% of the scan)', 100*F.fracChan(2)));
fail = fail + check(max(F.fracChan([1 3:N])) < 0.02, sprintf('clean channels flag almost nothing (max %.2f%%)', 100*max(F.fracChan([1 3:N]))));
fail = fail + check(all(F.any(1500:1503)) && F.params.stdThresh == 5 && F.params.ampThresh == 2 && F.params.tMotion == 1, 'global flag and thresholds (5 SD, 2, 1 s: the lab''s prior defaults) recorded');
Fb = flagMotionWindows(d, SD, fs, struct('bandpassHz', [0.005 0.15]));
fail = fail + check(any(Fb.chan(1495:1510, 2)) && isequal(Fb.params.bandpassHz, [0.005 0.15]), 'detection after bandpass also catches the spike and records the band');
Fd = flagMotionWindows(d, SD, fs);
fail = fail + check(isempty(Fd.params.bandpassHz) && isequal(Fd.chan, F.chan), 'default detects on unfiltered OD (no bandpass)');
if fail == 0, fprintf('ALL MOTION FLAG TESTS PASSED\n'); else, error('%d test(s) failed', fail); end
end
function f = check(cond,msg), f = ~cond; if cond, r='PASS'; else, r='FAIL'; end; fprintf('  [%s] %s\n', r, msg); end

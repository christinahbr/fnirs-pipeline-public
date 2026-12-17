function test_qc_report()
% fnirsQualityReport on a synthetic scan with known problems (no data files needed).
here = fileparts(mfilename('fullpath')); addpath(genpath(fullfile(here,'..','toolbox')));
nL = 8; nS = 2; N = nL+nS; fs = 5.086263; n = 3000; t = (0:n-1)'/fs; rng(3);
SD = struct(); SD.Lambda = [760 850]; SD.SpatialUnit = 'mm'; SD.nSrcs = N; SD.nDets = N;
SD.SrcPos = [(1:N)'*10, zeros(N,2)]; SD.DetPos = SD.SrcPos + [[30*ones(nL,1); 8*ones(nS,1)], zeros(N,2)];
ch = (1:N)'; SD.MeasList = [[ch ch ones(N,1) ones(N,1)]; [ch ch ones(N,1) 2*ones(N,1)]];
SD.MeasListAct = ones(2*N,1); SD.MeasListVis = SD.MeasListAct;
slow = filter(1,[1 -0.995],randn(n,1)); slow = slow/std(slow); card = sin(2*pi*1.1*t + 0.3*randn(n,1)*0);
od = zeros(n,2*N);
for c = 1:N
    od(:,c)   = 0.02*slow + 0.01*card + 0.002*randn(n,1);
    od(:,c+N) = 0.016*slow + 0.008*card + 0.002*randn(n,1);
end
badLong = 4; badShort = 10; nanLong = 6;
od(:,[badLong badLong+N badShort badShort+N]) = 0.05*randn(n,4);              % white noise only, no physiology
dRaw = 1000*exp(-od); dRaw(1000:1019, nanLong) = NaN;                           % 20-sample saturation gap
thr = 0.6 - 0.03*fs;
[d, mask] = removeBadChannels(dRaw, fs, 2, thr);
SD.MeasListAct = [mask'; mask'];
% accelerometers: unit 1 present (with problems), unit 2 dead
bursts = zeros(n,1); for k = 1:12, s0 = randi([100 n-100]); bursts(s0:s0+randi([2 6])) = 1; end
aux = zeros(n,4,3); aux(:,1,:) = ones(n,1)*[0.2 1 -9.8] + bursts*randn(1,3)*2 + 0.05*randn(n,3);
aux(:,2,:) = bursts*randn(1,3)*8 + 0.2*randn(n,3);
aux(:,2,3) = 5;                                  % gyro z flat
aux(randperm(n, 150), 1, 1) = NaN;               % accel x: 5% NaN
ssr = struct('doSSR', true, 'shortThreshMM', 15);
[~,~,ssrInfo,auxInfo] = fNIRSFilterPipeline(d, SD, fs, 'none', [], t, ssr, struct('aux', aux));
mflags = flagMotionWindows(d, SD, fs, struct('bandpassHz', []));
out = tempname; mkdir(out);
rep = fnirsQualityReport(d, SD, fs, struct('dRaw',dRaw,'channelmask',mask,'ssrInfo',ssrInfo,'auxInfo',auxInfo,'aux',aux,'motionFlags',mflags, ...
        'qcodThresh',thr,'shortThreshMM',15,'scanName','synthetic_scan','outdir',out));
C = rep.channels; fail = 0;
fail = fail + check(height(C)==N && sum(strcmp(C.type,'short'))==nS && all(strcmp(C.type(nL+1:N),'short')), 'channel table: 10 rows, 2 short channels identified from geometry');
fail = fail + check(C.sci(1) > 0.8 && C.sci(badLong) < 0.5 && C.sci(badShort) < 0.5, sprintf('SCI separates good (%.2f) from noise-only long (%.2f) and short (%.2f)', C.sci(1), C.sci(badLong), C.sci(badShort)));
fail = fail + check(C.qcod_pass(1) && ~C.qcod_pass(badLong) && ~C.qcod_pass(badShort), 'QCoD flags the noise-only long and short channels');
fail = fail + check(C.nan_frac(nanLong) > 0.005 && C.flagged_bad(nanLong), sprintf('saturation gap reported (nan_frac %.3f) and channel flagged', C.nan_frac(nanLong)));
fail = fail + check(startsWith(C.ssr_role{nL+1}, 'reference for') && contains(C.ssr_role{badShort}, 'excluded') && startsWith(C.ssr_role{1}, 'uses short ch'), ['SSR roles: ' C.ssr_role{nL+1} ' | ' C.ssr_role{badShort} ' | ' C.ssr_role{1}]);
A = rep.aux; st = A.status;
fail = fail + check(height(A)==12 && all(strcmp(st(A.unit==2),'absent')), 'aux table: 12 rows; unit 2 reported absent');
fail = fail + check(strcmp(st{strcmp(A.sensor,'gyro') & A.unit==1 & strcmp(A.axis,'z')}, 'flat'), 'flat gyro axis reported flat');
fail = fail + check(strcmp(st{strcmp(A.sensor,'accel') & A.unit==1 & strcmp(A.axis,'x')}, 'suspect'), 'accelerometer axis with 5% NaN reported suspect');
fail = fail + check(sum(strcmp(st,'ok'))==4, 'remaining unit-1 axes ok');
fail = fail + check(rep.motion.n_events >= 5 && rep.motion.fraction_time_in_motion > 0 && rep.motion.fraction_time_in_motion < 0.3 && rep.motion.aux_regression_used, sprintf('motion summary (%d events, %.1f%% of time, aux regression used)', rep.motion.n_events, 100*rep.motion.fraction_time_in_motion));
S = rep.summary;
fail = fail + check(S.n_short==2 && S.n_flagged_short==1 && S.n_flagged_long>=2 && S.aux_units_present==1, 'summary row: short/long counts and aux units');
fail = fail + check(exist(fullfile(out,'synthetic_scan_qc_channels.csv'),'file')==2 && height(readtable(fullfile(out,'synthetic_scan_qc_channels.csv')))==N && height(readtable(fullfile(out,'synthetic_scan_qc_aux.csv')))==12 && height(readtable(fullfile(out,'synthetic_scan_qc_summary.csv')))==1, 'three CSV files written with the expected row counts');
fail = fail + check(ismember('motion_flag_frac', C.Properties.VariableNames) && ~any(isnan(C.motion_flag_frac)) && ismember('median_motion_flag_frac_long', S.Properties.VariableNames), 'motion flag fractions reported per channel and in the summary');
r0 = fnirsQualityReport(d, SD, fs);   % minimal call, no aux
fail = fail + check(height(r0.channels)==N && height(r0.aux)==0 && strcmp(r0.motion.note,'no aux data'), 'minimal call without aux works');
T = compileQCReports(out); fail = fail + check(height(T)==1, 'compileQCReports collects the summary');
if fail == 0, fprintf('ALL QC REPORT TESTS PASSED\n'); else, error('%d QC report test(s) failed', fail); end
end
function f = check(cond,msg), f = ~cond; if cond, r='PASS'; else, r='FAIL'; end; fprintf('  [%s] %s\n', r, msg); end

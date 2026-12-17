function test_isc_band()
% iscBandDiagnostic on synthetic data: a shared signal in 0.03-0.08 Hz appears only in long channels.
here = fileparts(mfilename('fullpath')); addpath(genpath(fullfile(here,'..','toolbox')));
fs = 5.086; T = round(900*fs); S = 12; nL = 8; nS = 2; C = nL+nS; rng(4);
[z,p,k] = butter(3,[0.03 0.08]/(fs/2),'bandpass'); sos = zp2sos(z,p,k);
shared = filtfilt(sos,1,randn(T,1)); shared = shared/std(shared);
data = cell(1,S);
for s = 1:S
    pink = cumsum(randn(T,C)); pink = pink./std(pink,0,1);                         % independent slow noise
    x = 0.3*pink + 0.4*randn(T,C);
    x(:,1:nL) = x(:,1:nL) + 0.8*shared*ones(1,nL);                                  % shared signal in long channels only
    data{s} = x;
end
isShort = [false(1,nL) true(1,nS)];
bands = [0.03 0.08; 0.2 0.4];
Tb = iscBandDiagnostic(data, isShort, fs, bands, struct('nPerm',200,'edgeSec',20));
fail = 0;
fail = fail + check(Tb.isc_long(1) > 0.3 && Tb.p_long(1) < 0.05, sprintf('shared band: long-channel ISC %.2f, p=%.3f', Tb.isc_long(1), Tb.p_long(1)));
fail = fail + check(Tb.isc_long(1) > 3*max(Tb.isc_short(1),0.02) && Tb.p_short(1) > 0.05, sprintf('shared band: short-channel ISC %.2f (p=%.2f) is far below long', Tb.isc_short(1), Tb.p_short(1)));
fail = fail + check(abs(Tb.isc_long(2)) < 0.1 && Tb.p_long(2) > 0.05, sprintf('band without shared signal: long ISC %.2f, p=%.2f', Tb.isc_long(2), Tb.p_long(2)));
fail = fail + check(Tb.n_long(1)==nL && Tb.n_short(1)==nS && Tb.n_subjects(1)==S, 'counts reported');

% --- whole-scan filtering with a cut segment, flagged-sample exclusion, bad (NaN) channels ---
pre = round(120*fs); post = round(120*fs); full = cell(1,S); segs = zeros(S,2);
rng(7); [z,p,k] = butter(3,[0.03 0.08]/(fs/2),'bandpass'); sos2 = zp2sos(z,p,k);
sh2 = filtfilt(sos2,1,randn(T,1)); sh2 = sh2/std(sh2);
sh2 = sh2 .* tukeywin(T,0.3);   % taper: an abrupt onset would itself be a shared broadband event in every band
for s = 1:S
    TT = pre + T + post; pink = cumsum(randn(TT,C)); pink = pink./std(pink,0,1);
    x = 0.3*pink + 0.4*randn(TT,C); x(pre+1:pre+T, 1:nL) = x(pre+1:pre+T, 1:nL) + 0.8*sh2*ones(1,nL);
    full{s} = x; segs(s,:) = [pre+1, pre+T];
end
full{3}(:,2) = NaN;                                                                   % a bad channel in one subject
ex = cell(1,S); for s = 1:S, ex{s} = false(size(full{s})); end
ex{1}(pre+200:pre+260, 1:nL) = true;                                                  % flagged window in one subject
T2 = iscBandDiagnostic(full, isShort, fs, [0.03 0.08; 0.2 0.4], struct('nPerm',200,'segments',segs,'exclude',{ex}));
fail = fail + check(T2.isc_long(1) > 0.3 && T2.p_long(1) < 0.05 && abs(T2.isc_long(2)) < 0.1, sprintf('whole-scan filtering + segment cut: shared band ISC %.2f (p=%.3f), other band %.2f', T2.isc_long(1), T2.p_long(1), T2.isc_long(2)));
fail = fail + check(~isnan(T2.isc_long(1)) && ~isnan(T2.isc_short(1)), 'NaN channel and excluded samples are handled (no NaN result)');
% excluding the shared-signal samples of ALL subjects should leave less to correlate on but not break anything
Tn = iscBandDiagnostic(full, isShort, fs, [0.03 0.08], struct('nPerm',50,'segments',segs));
fail = fail + check(abs(Tn.isc_long - T2.isc_long(1)) < 0.1, 'excluding one flagged window changes ISC only slightly');
% regression: a subject with a missing (all-NaN) channel must not create ISC in a band with no shared signal
fN = full; fN{3}(:,2) = NaN; rng(1);
Tn2 = iscBandDiagnostic(fN, isShort, fs, [0.2 0.4], struct('nPerm',100,'segments',segs));
Tc2 = iscBandDiagnostic(full, isShort, fs, [0.2 0.4], struct('nPerm',100,'segments',segs));
fail = fail + check(abs(Tn2.isc_long - Tc2.isc_long) < 0.02 && Tn2.p_long > 0.05, sprintf('missing channel in one subject leaves empty-band ISC unchanged (%.3f vs %.3f)', Tn2.isc_long, Tc2.isc_long));
if fail == 0, fprintf('ALL ISC BAND TESTS PASSED\n'); else, error('%d test(s) failed', fail); end
end
function f = check(cond,msg), f = ~cond; if cond, r='PASS'; else, r='FAIL'; end; fprintf('  [%s] %s\n', r, msg); end

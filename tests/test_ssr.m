function test_ssr()
% Self-contained regression test for short-channel regression (SSR) in
% fNIRSFilterPipeline. Uses a synthetic probe (no data files needed).
%   cd fnirs-pipeline; matlab -batch "addpath('tests'); test_ssr"
here = fileparts(mfilename('fullpath'));
addpath(genpath(fullfile(here,'..','toolbox')));
nL = 8; nS = 2;                                  % 8 long (30 mm) + 2 short (8 mm) channels
SD = struct(); SD.Lambda = [760 850]; SD.SpatialUnit = 'mm';
SD.nSrcs = nL+nS; SD.nDets = nL+nS;
SD.SrcPos = [(1:nL+nS)'*10, zeros(nL+nS,1), zeros(nL+nS,1)];
SD.DetPos = SD.SrcPos + [[30*ones(nL,1); 8*ones(nS,1)], zeros(nL+nS,2)];
ch = (1:nL+nS)';
SD.MeasList = [[ch ch ones(nL+nS,1) ones(nL+nS,1)]; [ch ch ones(nL+nS,1) 2*ones(nL+nS,1)]];
SD.MeasListAct = ones(2*(nL+nS),1); SD.MeasListVis = SD.MeasListAct;
fs = 5; n = 3000; t = (0:n-1)'/fs; rng(1);
shared = filter(1,[1 -0.99],randn(n,1)); shared = shared/std(shared);
OD = 0.02*randn(n,2*(nL+nS)) + 0.05*shared*ones(1,2*(nL+nS));
d = 1000*exp(-OD);
fail = 0;
[c0,~,i0] = fNIRSFilterPipeline(d, SD, fs, 'none', [], t);                         % old-style call
fail = fail + check(i0.didSSR, 'call without an SSR setting uses the default ("auto" since 2026-11-01): SSR runs because the probe has short channels');
[coff,~,ioff] = fNIRSFilterPipeline(d, SD, fs, 'none', [], t, false);
[con ,~,ion ] = fNIRSFilterPipeline(d, SD, fs, 'none', [], t, true);
[cst ,~,ist ] = fNIRSFilterPipeline(d, SD, fs, 'none', [], t, struct('doSSR',true,'shortThreshMM',15));
fail = fail + check(~ioff.didSSR, 'SSR off -> didSSR false');
fail = fail + check(ion.didSSR, 'SSR on -> didSSR true (data changed)');
fail = fail + check(isequal(ion.shortIdx, [nL+1 nL+2]), 'short channels found from geometry');
fail = fail + check(isequaln(con, cst), 'logical and struct options agree');
fail = fail + check(max(abs(reshape(con-coff,[],1))) > 1e-9, 'SSR changes the output');
r0 = corrcoef(coff(:,1,1), coff(:,1,nL+1)); r1 = corrcoef(con(:,1,1), coff(:,1,nL+1));
fail = fail + check(abs(r1(1,2)) < 0.3*abs(r0(1,2)), sprintf('long/short correlation drops (%.2f -> %.2f)', r0(1,2), r1(1,2)));
ok = false; try, fNIRSFilterPipeline(d, SD, fs, 'none', [], t, struct('doSSR',true,'shortThreshMM',1)); catch, ok = true; end
fail = fail + check(ok, 'error when no short channels exist');
% ---- bad short channel handling (added 2026-10-18) ----
% channel nL+1 (nearest short channel to every long channel here) is flagged inactive and filled with garbage
act = ones(2*(nL+nS),1); badCh = nL+1; act([badCh badCh+(nL+nS)]) = 0;
SDm = SD; SDm.MeasListAct = act;
rng(5); dA = d; dB = d;
dA(:,[badCh badCh+(nL+nS)]) = 1000*exp(-5*randn(n,2));         % two different garbage versions
dB(:,[badCh badCh+(nL+nS)]) = 1000*exp(-5*randn(n,2));
[cA,~,iA] = fNIRSFilterPipeline(dA, SDm, fs, 'none', [], t, true);
[cB,~,iB] = fNIRSFilterPipeline(dB, SDm, fs, 'none', [], t, true);
fail = fail + check(isequaln(cA(:,:,1:nL), cB(:,:,1:nL)), 'excluded bad short channel has no influence on long channels');
fail = fail + check(isequal(iA.shortExcluded, badCh) && isequal(iA.shortUsed, nL+2), 'ssrInfo lists the excluded and the used short channel');
fail = fail + check(all(iA.refShort(1:nL) == nL+2) && isempty(iA.skippedLong) && all(iA.nearestShort(1:nL) == badCh), ...
    'default (fallbackToNextShort = true, 2026-12-07): every long channel uses the nearest ACTIVE short channel');
fail = fail + check(all(abs(iA.refDistMM(1:nL) - abs(((1:nL)*10+15) - ((nL+2)*10+4))) < 1e-9), 'refDistMM is the centre-to-centre distance in mm');
cOff = fNIRSFilterPipeline(dA, SDm, fs, 'none', [], t, false);
[cF,~,iF] = fNIRSFilterPipeline(dA, SDm, fs, 'none', [], t, struct('doSSR',true,'fallbackToNextShort',false));
fail = fail + check(all(isnan(iF.refShort(1:nL))) && isequal(iF.skippedLong, 1:nL) && isequaln(cF(:,:,1:nL), cOff(:,:,1:nL)), ...
    'fallbackToNextShort = false: long channels whose nearest short channel is bad are left uncorrected (equal to no SSR) and listed in skippedLong');
[cC,~,iC] = fNIRSFilterPipeline(dA, SDm, fs, 'none', [], t, struct('doSSR',true,'excludeBadShort',false));
[cD,~,~]  = fNIRSFilterPipeline(dB, SDm, fs, 'none', [], t, struct('doSSR',true,'excludeBadShort',false));
fail = fail + check(all(iC.refShort(1:nL) == badCh) && ~isequaln(cC(:,:,1:nL), cD(:,:,1:nL)), 'with excludeBadShort=false the garbage channel is used (and leaks into long channels)');
actAll = act; actAll(:) = 1; actAll([nL+1 nL+2 (nL+1)+(nL+nS) (nL+2)+(nL+nS)]) = 0; SDn = SD; SDn.MeasListAct = actAll;
[cE,~,iE] = fNIRSFilterPipeline(d, SDn, fs, 'none', [], t, true);
fail = fail + check(~iE.didSSR && isequaln(cE, coff) && contains(iE.method,'no_active'), 'all short channels inactive -> SSR skipped, output unchanged, recorded in ssrInfo');
% the regression is the published formula: each long channel minus alpha * its nearest short channel, per wavelength
[o, inf0] = shortSeparationRegression(OD, SD, 15, true);
k = find(SD.MeasList(:,1) == 1 & SD.MeasList(:,4) == 1); kS = find(SD.MeasList(:,1) == inf0.refShort(1) & SD.MeasList(:,4) == 1);
fail = fail + check(norm(o(:,k) - (OD(:,k) - dot(OD(:,kS),OD(:,k))/dot(OD(:,kS),OD(:,kS))*OD(:,kS))) < 1e-9 && abs(dot(o(:,k),OD(:,kS))) < 1e-6, 'long channel = AL - alpha*AS, alpha = dot(AS,AL)/dot(AS,AS); the result is orthogonal to the short channel');
% ---- how the scalp signal is built: 'nearest' (default), 'correlated', 'mean', 'pca' (2026-12-20) ----
cN = fNIRSFilterPipeline(d, SD, fs, 'none', [], t, struct('doSSR',true,'regressor','nearest'));
fail = fail + check(isequaln(cN, con), 'regressor "nearest" is the default and gives the same output');
s1 = find(SD.MeasList(:,1) > nL & SD.MeasList(:,4) == 1); s2 = find(SD.MeasList(:,1) > nL & SD.MeasList(:,4) == 2);
om = shortSeparationRegression(OD, SD, 15, true, true, 'mean'); m = mean(OD(:,s1), 2);
fail = fail + check(norm(om(:,k) - (OD(:,k) - dot(m,OD(:,k))/dot(m,m)*m)) < 1e-9 && isequal(om(:,[s1; s2]), OD(:,[s1; s2])), 'mean: long channel minus its fit on the average short channel; short channels unchanged');
OD2 = OD; kFar = s1(2); OD2(:,k) = OD2(:,k) + 0.5*OD2(:,kFar); [oc, ic] = shortSeparationRegression(OD2, SD, 15, true, true, 'correlated');
fail = fail + check(ic.refShort(1) == nL+2 && isequal(size(ic.refShortWl), [2 nL+nS]) && abs(dot(oc(:,k),OD2(:,kFar))) < 1e-6, 'correlated: picks the most correlated short channel, even when another is nearer');
[op, ip] = shortSeparationRegression(OD, SD, 15, true, true, 'pca'); Xs = [OD(:,[s1; s2]) ones(n,1)];
fail = fail + check(ip.nComponents == 4 && norm(op(:,k) - (OD(:,k) - Xs*(Xs\OD(:,k)))) < 1e-8, 'pca with 4 short signals: same as regressing on all of them with a constant');
SDp = SD; SDp.SrcPos(nL-1:nL,:) = SDp.DetPos(nL-1:nL,:) + repmat([8 0 0], 2, 1); [~, ip6] = shortSeparationRegression(OD, SDp, 15, true, true, 'pca');
fail = fail + check(ip6.nComponents == 6, 'pca with 8 short signals keeps 6 components');
for g = ["correlated" "mean" "pca"]
    [a1,~,ia] = fNIRSFilterPipeline(dA, SDm, fs, 'none', [], t, struct('doSSR',true,'regressor',char(g))); b1 = fNIRSFilterPipeline(dB, SDm, fs, 'none', [], t, struct('doSSR',true,'regressor',char(g)));
    fail = fail + check(isequaln(a1(:,:,1:nL), b1(:,:,1:nL)) && strcmp(ia.regressor, g) && ia.didSSR, char(g + ": an excluded short channel has no influence, and ssrInfo records the option"));
end
ok = false; try, shortSeparationRegression(OD, SD, 15, true, true, 'median'); catch, ok = true; end
fail = fail + check(ok, 'an unknown regressor name stops with an error');
if fail == 0, fprintf('ALL TESTS PASSED\n'); else, error('%d test(s) failed', fail); end
end
function f = check(cond, msg)
f = ~cond; fprintf('  [%s] %s\n', ternary(cond,'PASS','FAIL'), msg);
end
function s = ternary(c,a,b), if c, s=a; else, s=b; end, end

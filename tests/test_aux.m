function test_aux()
% Accelerometer/gyro regression in fNIRSFilterPipeline: removes known motion artifact, leaves neural
% signal alone, and skips cleanly when aux is missing. Synthetic probe, no data files needed.
here = fileparts(mfilename('fullpath'));
addpath(genpath(fullfile(here,'..','toolbox')));
nCh = 8; nM = 2*nCh; fs = 5; n = 4000; t = (0:n-1)'/fs; rng(11);
SD = struct(); SD.Lambda = [760 850]; SD.SpatialUnit = 'mm'; SD.nSrcs = nCh; SD.nDets = nCh;
SD.SrcPos = [(1:nCh)'*10, zeros(nCh,2)]; SD.DetPos = SD.SrcPos + [30*ones(nCh,1), zeros(nCh,2)];
ch = (1:nCh)'; SD.MeasList = [[ch ch ones(nCh,1) ones(nCh,1)]; [ch ch ones(nCh,1) 2*ones(nCh,1)]];
SD.MeasListAct = ones(nM,1); SD.MeasListVis = SD.MeasListAct;
% neural-like signal (independent of motion) + noise
neural = zeros(n,nM); for j = 1:nM, f = [0.03 0.06 0.11]; neural(:,j) = 0.02*sum(sin(2*pi*t*f + 2*pi*rand(1,3)),2); end
noise = 0.004*randn(n,nM);
% motion: bursts seen by unit-1 gyro and accelerometer (unit 2 not present)
bursts = zeros(n,1); for k = 1:14, s0 = randi([100 n-100]); bursts(s0:s0+randi([2 6])) = 1; end
gyro = bursts*randn(1,3)*8 + 0.2*randn(n,3);
acc  = ones(n,1)*[0.2 1.0 -9.8] + bursts*randn(1,3)*2 + 0.05*randn(n,3);
aux  = zeros(n,4,3); aux(:,1,:) = acc; aux(:,2,:) = gyro;                  % slices 3,4 (unit 2) stay zero
art  = (gyro(:,1) + 0.7*acc(:,2) - 0.7*mean(acc(:,2)))/20 * (0.5 + rand(1,nM));  % channel-specific gain
I = @(od) 1000*exp(-od);
dclean = I(neural+noise); dmove = I(neural+noise+art);
runRaw = @(d,opts) pipe(d,SD,fs,t,opts);
% the behaviour tests below use a fixed, explicit band so they do not depend on the configured default band (see the default-band check further down)
TESTBAND = [0.008 0.2];
run = @(d,opts) pipe(d,SD,fs,t,setBand(opts,TESTBAND));
[cClean]          = run(dclean, struct());
[cMoveNo]         = run(dmove,  struct());
[cMoveAux, ai]    = run(dmove,  struct('aux',aux));
rms = @(x) sqrt(mean(x(:).^2));
eNo = rms(cMoveNo-cClean); eAux = rms(cMoveAux-cClean);
fail = 0;
fail = fail + check(ai.used && ai.nComponents>=1, sprintf('aux used (%d components, median R^2 %.2f)', ai.nComponents, ai.medianR2));
fail = fail + check(eAux < 0.4*eNo, sprintf('motion artifact reduced (error %.3g -> %.3g)', eNo, eAux));
[cCleanAux,aiC] = run(dclean, struct('aux',aux));
fail = fail + check(rms(cCleanAux-cClean) < 0.1*rms(cClean), sprintf('neural signal preserved when there is no motion (change %.1f%%)', 100*rms(cCleanAux-cClean)/rms(cClean)));
% skipping behaviour
[cz,az] = run(dmove, struct('aux',zeros(n,4,3)));  fail = fail + check(~az.used && isequaln(cz,cMoveNo) && ~isempty(az.reason), ['all-zero aux skipped: ' az.reason]);
[c1,a1] = run(dmove, struct('aux',zeros(n,1)));    fail = fail + check(~a1.used && isequaln(c1,cMoveNo), 'zero placeholder aux skipped');
[c2,a2] = run(dmove, struct('aux',aux,'useAux',false)); fail = fail + check(~a2.used && isequaln(c2,cMoveNo), 'opts.useAux=false disables it');
[c3,a3] = run(dmove, struct('aux',aux(1:end-5,:,:)));   fail = fail + check(~a3.used && contains(a3.reason,'length') && isequaln(c3,cMoveNo), ['length mismatch skipped: ' a3.reason]);
[~,~,~,a4] = fNIRSFilterPipeline(dmove, SD, fs, 'cbsi', [], t, false, struct('aux',aux)); fail = fail + check(~a4.used && contains(a4.reason,'OD-space'), 'unsupported motionCorr method reported');
% one-unit vs two-unit layouts both fine
aux2 = aux; aux2(:,3,:) = 0.5*aux(:,1,:) + 0.01*randn(n,1,3); aux2(:,4,:) = 0.5*aux(:,2,:);
[~,a5] = run(dmove, struct('aux',aux2)); fail = fail + check(a5.used, 'two-unit layout works');
% bandpass option: default unchanged, a different band changes the output, aux features follow the band
Pdef = pipelineParams(); [cDef] = runRaw(dmove, struct('aux',aux)); [cExp,aiE] = runRaw(dmove, struct('aux',aux,'bandpassHz',Pdef.bandpass.hz)); [cGlm,aiG] = run(dmove, struct('aux',aux,'bandpassHz',[0.002 0.5]));
fail = fail + check(isequaln(cDef,cExp), 'opts.bandpassHz = the configured default band reproduces the default exactly');
fail = fail + check(~isequaln(cDef,cGlm) && aiG.used, 'a different band (e.g. for GLM) changes the output and the aux step still runs');
if fail == 0, fprintf('ALL AUX TESTS PASSED\n'); else, error('%d aux test(s) failed', fail); end
end
function [c, ai] = pipe(d,SD,fs,t,opts)
[c,~,~,ai] = fNIRSFilterPipeline(d, SD, fs, 'none', [], t, false, opts);
end
function f = check(cond,msg), f = ~cond; if cond, r='PASS'; else, r='FAIL'; end; fprintf('  [%s] %s\n', r, msg); end
function o = setBand(o, b), if ~isfield(o,'bandpassHz'), o.bandpassHz = b; end, end

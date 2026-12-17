function test_aux_native()
% Native-rate aux features capture brief fast movements that the resampled (~5 Hz) copy averages away.
here = fileparts(mfilename('fullpath')); addpath(genpath(fullfile(here,'..','toolbox')));
nCh = 8; nM = 2*nCh; fs = 5.086263; n = 4000; t = (0:n-1)'/fs; rng(21);
SD = struct(); SD.Lambda = [760 850]; SD.SpatialUnit = 'mm'; SD.nSrcs = nCh; SD.nDets = nCh;
SD.SrcPos = [(1:nCh)'*10, zeros(nCh,2)]; SD.DetPos = SD.SrcPos + [30*ones(nCh,1), zeros(nCh,2)]; ch = (1:nCh)';
SD.MeasList = [[ch ch ones(nCh,1) ones(nCh,1)]; [ch ch ones(nCh,1) 2*ones(nCh,1)]]; SD.MeasListAct = ones(nM,1); SD.MeasListVis = SD.MeasListAct;
% native gyroscope at ~100 Hz: brief 10 Hz oscillating bursts (zero mean inside one optical sample, so averaging hides them)
fn = 100; tn = (0:round(n/fs*fn)-1)'/fn; env = zeros(size(tn));
for k = 1:14, s0 = randi([200 numel(tn)-300]); env(s0:s0+round(0.12*fn)) = 1; end
gyro = zeros(numel(tn),3); for a = 1:3, gyro(:,a) = (5*env.*sin(2*pi*10*tn + a) + 0.1*randn(size(tn))); end
mk = @(nm,s,ax,u,y) struct('name',nm,'sensor',s,'axis',ax,'unit',u,'units','','t',tn,'y',y);
aux = struct('file','synthetic','ch',[mk('GYRO_X_1','GYRO','X',1,gyro(:,1)), mk('GYRO_Y_1','GYRO','Y',1,gyro(:,2)), mk('GYRO_Z_1','GYRO','Z',1,gyro(:,3)), ...
        mk('ACCEL_X_1','ACCEL','X',1,0.05*randn(size(tn))), mk('ACCEL_Y_1','ACCEL','Y',1,0.05*randn(size(tn))), mk('ACCEL_Z_1','ACCEL','Z',1,-9.8+0.05*randn(size(tn)))]);
[F, names] = auxNativeFeatures(aux, t);
en = F(:, strcmp(names,'ENERGY_GYRO_1'));
fail = 0;
fail = fail + check(size(F,1) == n && any(strcmp(names,'ENERGY_GYRO_1')) && any(strcmp(names,'ENERGY_ACCEL_1')), sprintf('features on the optical grid (%d x %d), energy series present', size(F,1), size(F,2)));
% the optical-OD artifact follows the motion ENERGY
od = zeros(n,nM); slow = filter(1,[1 -0.995],randn(n,1)); slow = slow/std(slow);
for c = 1:nM, od(:,c) = 0.02*slow + 0.003*randn(n,1); end
art = en/std(en) * (0.03*(0.5+rand(1,nCh))); odA = od + [art, 0.8*art];
% resampled copy as the .nirs export would store it: bin MEANS of the 12 channels (T x 4 x 3 layout, unit 2 absent)
rs = zeros(n,4,3); rs(:,1,:) = [F(:,strcmp(names,'ACCEL_X_1')), F(:,strcmp(names,'ACCEL_Y_1')), F(:,strcmp(names,'ACCEL_Z_1'))]; rs(:,2,:) = [F(:,strcmp(names,'GYRO_X_1')), F(:,strcmp(names,'GYRO_Y_1')), F(:,strcmp(names,'GYRO_Z_1'))];
I = @(x) 1000*exp(-x);
run = @(d,opts) pipe(d,SD,fs,t,opts);
[cT] = run(I(od), struct()); [c0] = run(I(odA), struct()); [cN, aN] = run(I(odA), struct('aux',aux)); [cR, aR] = run(I(odA), struct('aux',rs));
rms = @(x) sqrt(mean(x(:).^2));
e0 = rms(c0-cT); eN = rms(cN-cT); eR = rms(cR-cT);
fail = fail + check(aN.used && contains(aN.source,'native'), ['native aux used: ' aN.source]);
fail = fail + check(eN < 0.5*e0, sprintf('native features remove the burst artifact (error %.3g -> %.3g)', e0, eN));
fail = fail + check(eN < 0.8*eR, sprintf('native features beat the resampled copy (error %.3g vs %.3g; both below uncorrected %.3g): the resampled copy keeps part of the burst information', eN, eR, e0));
[~, a1] = run(I(odA), struct('aux',aux,'units',1)); [~, a2] = run(I(odA), struct('aux',aux,'units',2));
fail = fail + check(a1.used && ~a2.used && contains(a2.reason,'requested units'), ['unit selection: unit 1 used; unit 2 -> "' a2.reason '"']);
% channel-name parsing for both firmware naming schemes (names taken from real files)
[s1,a1x,u1] = parseAuxName('GYRO_Z_2'); [s2,a2x,u2] = parseAuxName('accelerometer_1_x'); [s3,a3x,u3] = parseAuxName('gyroscope_2_z'); [s4,~,u4] = parseAuxName('something_else'); [s5,a5x,u5] = parseAuxName([char('accelerometer_2_y') char(0)]);   % real names end in a NUL character
fail = fail + check(strcmp(s1,'GYRO') && strcmp(a1x,'Z') && u1==2 && strcmp(s2,'ACCEL') && strcmp(a2x,'X') && u2==1 && strcmp(s3,'GYRO') && strcmp(a3x,'Z') && u3==2 && isempty(s4) && isnan(u4) && strcmp(s5,'ACCEL') && strcmp(a5x,'Y') && u5==2, 'channel names parse under both naming schemes and with the trailing NUL found in real files');
if fail == 0, fprintf('ALL NATIVE AUX TESTS PASSED\n'); else, error('%d test(s) failed', fail); end
end
function [c, ai] = pipe(d,SD,fs,t,opts), [c,~,~,ai] = fNIRSFilterPipeline(d, SD, fs, 'none', [], t, false, opts); end
function f = check(cond,msg), f = ~cond; if cond, r='PASS'; else, r='FAIL'; end; fprintf('  [%s] %s\n', r, msg); end

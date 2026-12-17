function R = compare_motion_methods_sim(nSeeds)
% Simulation with KNOWN artifacts and a KNOWN evoked response: compares no correction, wavelet and the corrected targeted PCA
% (motionCorr 8, several settings). Not a unit test; prints a table. The legacy PCA route (motionCorr 3) was compared here until it was
% removed on 2026-11-24.
% Truth = the same pipeline run on the artifact-free data. Metrics are on HbO (all channels).
if nargin < 1, nSeeds = 5; end
here = fileparts(mfilename('fullpath')); addpath(genpath(fullfile(here,'..','toolbox')));
fs = 5.086; T = round(900*fs); t = (0:T-1)'/fs; N = 24; nM = 2*N;
SD = struct(); SD.Lambda = [760 850]; SD.SpatialUnit = 'mm'; SD.nSrcs = N; SD.nDets = N; ch = (1:N)';
SD.SrcPos = [ch*10, zeros(N,2)]; SD.DetPos = SD.SrcPos + [30*ones(N,1), zeros(N,2)];
SD.MeasList = [[ch ch ones(N,1) ones(N,1)]; [ch ch ones(N,1) 2*ones(N,1)]]; SD.MeasListAct = ones(nM,1); SD.MeasListVis = SD.MeasListAct;
methods = {'none',7,struct(); 'wavelet',5,struct(); ...
           'tPCA 0.9 upto',8,struct('pcaVariance',0.9,'pcaRule','upto'); 'tPCA 0.9 atleast',8,struct('pcaVariance',0.9,'pcaRule','atleast'); ...
           'tPCA 0.8 atleast',8,struct('pcaVariance',0.8,'pcaRule','atleast'); 'tPCA 0.9 atleast global',8,struct('pcaVariance',0.9,'pcaRule','atleast','pcaMode','global')};
nm = size(methods,1); acc = struct('falseFlag',zeros(nSeeds,1),'legacyFlagged',zeros(nSeeds,1),'rin',zeros(nSeeds,nm),'rout',zeros(nSeeds,nm),'ev',zeros(nSeeds,nm),'evm',zeros(nSeeds,nm),'cor',zeros(nSeeds,nm),'nu',zeros(nSeeds,nm));
for sd = 1:nSeeds
    rng(100+sd);
    sys = filter(1,[1 -0.995],randn(T,1)); sys = sys/std(sys);
    onsets = round((60:70:800)'*fs); on = numel(onsets);                       % stimulus onsets
    hrf = @(tt) (tt>=0).*(tt.^5.*exp(-tt/1.1)/ (5^5*exp(-5)*1.1^5*0+1)); hk = (0:round(20*fs))'/fs; h = hk.^5.*exp(-hk/1.2); h = h/max(h);
    evk = zeros(T,1); for o = onsets', ii = o:min(T,o+numel(h)-1); evk(ii) = evk(ii) + h(1:numel(ii)); end
    isEv = false(1,N); isEv(1:N/2) = true;
    od1 = zeros(T,N);
    for c = 1:N
        % systemic drift + slow fluctuation + evoked + cardiac (1.1 Hz) + respiration (0.25 Hz) + white noise. Cardiac and respiratory
        % pulsation set a realistic scale for the sample-to-sample variability that the motion detector is calibrated against.
        od1(:,c) = 0.02*(0.5+rand)*sys + 0.002*filter(1,[1 -0.99],randn(T,1)) + 0.01*isEv(c)*evk + 0.002*randn(T,1) ...
                   + 0.01*sin(2*pi*1.1*t + 2*pi*rand) + 0.005*sin(2*pi*0.25*t + 2*pi*rand);
    end
    od = [od1, 0.8*od1 + 0.002*randn(T,N)];
    % artifacts: 16 events; half coincide with stimulus onsets (to test loss of evoked signal)
    nE = 16; times = zeros(nE,1); times(1:2:end) = onsets(randperm(on, nE/2)) + round(2*fs); times(2:2:end) = round((40 + 800*rand(nE/2,1))*fs);
    art = zeros(T,N); win = false(T,1);
    for e = 1:nE
        k = randi(4); a0 = times(e); pat = randn(N,1); sub = rand(N,1) < (0.4+0.6*rand); pat = pat.*sub; amp = 0.05 + 0.15*rand;
        switch k
            case 1, w = zeros(T,1); ii = a0:min(T,a0+round(3*fs)); w(ii) = exp(-(0:numel(ii)-1)'/fs/0.5);                       % spike
            case 2, w = zeros(T,1); w(a0:end) = 1; w(a0:end) = w(a0:end).*(1-exp(-(0:T-a0)'/fs/0.3));                          % step (baseline shift)
            case 3, w = zeros(T,1); r = a0:min(T,a0+round(2*fs)); w(r) = linspace(0,1,numel(r)); r2 = r(end)+1:min(T,r(end)+round(3*fs)); w(r2) = linspace(1,0,numel(r2))'; % ramp and return
            otherwise, w = zeros(T,1); ii = a0:min(T,a0+round(4*fs)); w(ii) = sin(pi*(0:numel(ii)-1)'/numel(ii)).*(1+0.5*randn(numel(ii),1)); % oscillating burst
        end
        art = art + w*(amp*pat)'; win(max(1,a0-round(3*fs)):min(T,a0+round(8*fs))) = true;
    end
    odA = od + [art, 0.8*art];
    dTrue = 1000*exp(-od); dArt = 1000*exp(-odA);
    dodT = hmrIntensity2OD(dTrue); [tIncT,~] = hmrMotionArtifactByChannel(dodT, fs, SD, ones(T,1), 1, 1, 5, 2); acc.falseFlag(sd) = mean(tIncT==0);   % detector false alarms on artifact-free data
    truth = squeeze(pipe(dTrue, SD, fs, t, 2, struct()));                                  % T x N (HbO)
    for m = 1:nm
        [hb, info] = pipe(dArt, SD, fs, t, methods{m,2}, methods{m,3}); H = squeeze(hb);
        e = H - truth; acc.rin(sd,m) = sqrt(mean(e(win,:).^2,'all')); acc.rout(sd,m) = sqrt(mean(e(~win,:).^2,'all'));
        cc = zeros(1,N); for c = 1:N, q = corrcoef(H(:,c), truth(:,c)); cc(c) = q(1,2); end; acc.cor(sd,m) = mean(cc);
        % evoked amplitude: mean (4-10 s after onset) minus mean (5 s before), evoked channels; onsets split by whether an artifact is near
        ampf = @(X) arrayfun(@(o) mean(mean(X(min(T,o+round(4*fs)):min(T,o+round(10*fs)),isEv),2)) - mean(mean(X(max(1,o-round(5*fs)):o,isEv),2)), onsets);
        aH = ampf(H); aT = ampf(truth);
        hit = arrayfun(@(o) any(win(max(1,o-round(5*fs)):min(T,o+round(10*fs)))), onsets);
        acc.ev(sd,m) = mean(aH(hit))/mean(aT(hit)); acc.evm(sd,m) = mean(aH(~hit))/mean(aT(~hit));
        acc.nu(sd,m) = info.pcaComponents;
    end
end
fprintf('\nSimulation (%d seeds): errors relative to the artifact-free pipeline, HbO (smaller is better); evoked ratio 1.0 = perfectly preserved\n', nSeeds);
fprintf('%-26s %10s %10s %9s %14s %14s %10s\n','method','RMSE in','RMSE out','corr','evoked (in art)','evoked (clean)','PCs used');
for m = 1:nm
    fprintf('%-26s %10.3g %10.3g %9.3f %14.2f %14.2f %10.1f\n', methods{m,1}, mean(acc.rin(:,m)), mean(acc.rout(:,m)), mean(acc.cor(:,m)), mean(acc.ev(:,m),'omitnan'), mean(acc.evm(:,m),'omitnan'), mean(acc.nu(:,m),'omitnan'));
end
fprintf('detector false alarms on artifact-free simulated data: %.1f%% of samples\n', 100*mean(acc.falseFlag));
R = acc; R.methods = methods(:,1);
fprintf('DONE_SIM\n');
end
function [hb, info] = pipe(d, SD, fs, t, mc, opts)
opts.bandpassHz = [0.008 0.2];
[c,~,info] = fNIRSFilterPipeline(d, SD, fs, mc, [], t, false, opts); hb = c(:,1,:);
end

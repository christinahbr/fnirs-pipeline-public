% [dod, tIncCh] = hmrMotionCorrectSplineSG(dod, fs, SD, p, frameSize_s)
%
% Spline + Savitzky-Golay motion correction (Jahani, Setarehdan, Boas & Yucel 2018, Neurophotonics 5(1):015003,
% doi:10.1117/1.NPh.5.1.015003). Port of Homer3's hmrR_MotionCorrectSplineSG and its detector
% hmrR_tInc_baselineshift_Ch_Nirs (FuncRegistry/UserFunctions and its Archive folder; code by Sahar Jahani), written for
% a plain matrix instead of Homer3's data objects.
%
% The method uses its own motion detector, not the pipeline's motionDetection thresholds: baseline shifts are found per
% channel from the Sobel gradient and a moving 1-s standard deviation, each with interquartile-range limits. A channel pair
% whose segments between artifacts have a mean-to-SD ratio below 3 at both wavelengths is left uncorrected; when only one
% wavelength passes, its flags are copied to the other. Baseline shifts are corrected with the spline method (p), then the
% whole series is smoothed with a cubic Savitzky-Golay filter of frameSize_s seconds (published default 10 s).
%
% INPUT   dod: optical density, T x nMeas (SD.MeasList columns: source, detector, ~, wavelength). fs: Hz.
%         p: spline parameter (0.99). frameSize_s: Savitzky-Golay frame length in seconds (10).
% OUTPUT  dod corrected; tIncCh T x nMeas, 0 where the detector flagged a baseline shift.
%
% Changes from the Homer3 code, none of which change results where the Homer3 code runs:
%   - A low-pass cutoff at or above the Nyquist frequency is skipped (the data hold nothing above Nyquist). Homer3 stops
%     with a dialog there; the method's 2-Hz low-pass cannot run on data sampled below 4 Hz, such as 3.9-Hz NIRScout data.
%   - Channels are paired by source and detector rather than by column position.
%   - Variables Homer3 clears between channels with clearvars are reset per channel, and the cases where Homer3 would stop
%     with an error (no segment longer than 3 s; no artifact found in the first channel) are given the outcome the code
%     intends: an undefined ratio falls back to the whole-channel ratio, and an unflagged channel stays unflagged.
%   - Measurements with non-finite values are not flagged.
function [dod, tIncCh] = hmrMotionCorrectSplineSG(dod, fs, SD, p, frameSize_s)
    if nargin < 4 || isempty(p), p = 0.99; end
    if nargin < 5 || isempty(frameSize_s), frameSize_s = 10; end
    if p < 0 || p > 1, tIncCh = ones(size(dod)); return, end        % Homer3: p = -1 skips the correction
    t = (0:size(dod,1)-1)' / fs;

    % detector runs with the two wavelengths of each channel in matching column blocks, as Homer3 orders them
    ml = SD.MeasList; wls = unique(ml(:,4));
    if numel(wls) ~= 2, error('hmrMotionCorrectSplineSG:wavelengths', 'needs exactly two wavelengths'); end
    i1 = find(ml(:,4) == wls(1)); i2 = zeros(size(i1));
    for k = 1:numel(i1)
        m = find(ml(:,1) == ml(i1(k),1) & ml(:,2) == ml(i1(k),2) & ml(:,4) == wls(2));
        if numel(m) ~= 1, error('hmrMotionCorrectSplineSG:pairs', 'each channel needs one measurement at each wavelength'); end
        i2(k) = m;
    end
    ord = [i1; i2];
    tIncOrd = baselineShiftDetect(dod(:, ord), t);
    tIncCh = ones(size(dod)); tIncCh(:, ord) = tIncOrd;

    % extend 12 s at each edge, low-pass at 2 Hz, spline, remove the extension
    extend = round(12*fs);
    tIncE = [repmat(tIncCh(1,:), extend, 1); tIncCh; repmat(tIncCh(end,:), extend, 1)];
    dE = [repmat(dod(1,:), extend, 1); dod; repmat(dod(end,:), extend, 1)];
    t2 = (0:(1/fs):(size(dE,1)/fs))'; t2 = t2(1:size(dE,1), 1);
    dLP = lowpass3(dE, fs, 2);
    dS = hmrMotionCorrectSpline(dLP, t2, SD, tIncE, p);
    dod = dS(extend+1:end-extend, :);

    % Savitzky-Golay filter, cubic
    K = 3;
    F = round(frameSize_s * fs);
    if mod(F, 2) == 0, F = F + 1; end
    dod = sgolayfilt(dod, K, F);
end

% Homer3 hmrR_BandpassFilt_Nirs with hpf = 0: 3rd-order Butterworth low-pass, zero-phase.
function y = lowpass3(y, fs, lpf)
    if lpf >= fs/2, return, end
    [fb, fa] = MakeFilter(1, 3, fs, lpf, 'low');
    y = filtfilt(fb, fa, y);
end

% Homer3 hmrR_tInc_baselineshift_Ch_Nirs. Columns: all channels at wavelength 1, then the same channels at wavelength 2.
function tIncCh = baselineShiftDetect(dod, t)
    iqr1 = 1.5; iqr2 = 2;
    nC = size(dod, 2); N = size(dod, 1);
    fs = abs(1/(t(2)-t(1)));
    extend = round(12*fs);
    NE = N + 2*extend;
    SNR_Thre = zeros(1, nC);
    tInc = ones(NE, nC);
    for ww = 1:nC
        if any(~isfinite(dod(:,ww))), SNR_Thre(ww) = NaN; continue, end
        s1 = lowpass3(dod(:,ww), fs, 2);
        s2 = lowpass3(s1, fs, 0.5);
        Win_Size = round(fs*1);
        Sigstd = zeros(N - Win_Size, 1);
        for ilent = 1:N - Win_Size
            Sigstd(ilent) = std(s2(ilent:ilent+Win_Size));
        end
        qs = quantile(Sigstd, [.25 .50 .75]); IQR_std = qs(3) - qs(1);
        High_std = qs(3) + IQR_std*iqr2; Low_std = qs(1) - IQR_std*iqr2;
        grad = conv(s1, [-1, 0, 1]);                         % Sobel mask
        q = quantile(grad, [.25 .50 .75]); IQR1 = q(3) - q(1);
        High = q(3) + IQR1*iqr1; Low = q(1) - IQR1*iqr1;
        M_std = find(Sigstd > High_std | Sigstd < Low_std)';
        M_std = round(Win_Size/2) + M_std;
        gN = grad(1:N);
        M_sobel = find(gN > High | gN < Low)';
        M = union(M_sobel, M_std);
        s1 = [repmat(s1(1,:), extend, 1); s1; repmat(s1(end,:), extend, 1)];
        if isempty(M), continue, end                      % no artifact: channel stays unflagged
        M = M + extend;
        sig = ones(NE, 1); sig(M) = 0;
        temp = diff(sig);
        meanpL = s1(temp == 1)'; meanpH = s1(temp == -1)';
        motionkind = abs(meanpH - meanpL);
        stemp = s1;
        s1 = lowpass3(stemp, fs, 2);
        snoise2 = stemp;
        % runs of unflagged samples (Homer3 loop over i = 1:NE-1)
        sigtemp = {}; sigtempnoise = {}; zz = 0; tt = 1;
        for i = 1:NE-1
            if sig(i) == 1
                zz = zz + 1;
                sigtemp{1,tt}(1,zz) = s1(i); %#ok<AGROW>
                sigtempnoise{1,tt}(1,zz) = snoise2(i); %#ok<AGROW>
                if sig(i+1) == 0, tt = tt + 1; zz = 0; end
            end
        end
        Nthre = round(0.5*fs); ssttdd = 0;
        for i = 1:numel(sigtemp)
            tempo = sigtemp{1,i}; tempo2 = [];
            if length(tempo) > Nthre
                tempo2 = abs(tempo(1+Nthre:end) - tempo(1:end-Nthre));
            end
            ssttdd = [ssttdd tempo2]; %#ok<AGROW>
        end
        thrshld = quantile(ssttdd, 0.5);
        pointS = find(temp < 0); pointE = find(temp > 0);
        SNR_Thresh = [];
        for ks = 1:numel(sigtempnoise)
            if length(sigtempnoise{1,ks}) > 3*fs
                seg = sigtempnoise{1,ks};
                SNR_Thresh(end+1,1) = abs(mean(seg)) ./ (std(seg) + eps); %#ok<AGROW>
            end
        end
        if isempty(SNR_Thresh), SNR_Thre(ww) = NaN; else, SNR_Thre(ww) = mean(SNR_Thresh(2:end-1,1)); end
        sig2 = ones(NE, 1);
        for i = 1:length(pointS)
            if motionkind(i) > thrshld, sig2(pointS(i):pointE(i)) = 0; end
            dur = pointE(i) - pointS(i);
            if dur > 0.1*fs && dur < 0.49999*fs, sig2(pointS(i):pointE(i)) = 0; end
            if dur > fs, sig2(pointS(i):pointE(i)) = 0; end
        end
        tInc(:, ww) = sig2;
    end
    for w = 1:nC
        if isnan(SNR_Thre(w)) || SNR_Thre(w) == 0
            SNR_Thre(w) = abs(mean(dod(:,w))) ./ std(dod(:,w));
        end
    end
    lent = nC/2; SNRvalue = 3;
    for ww1 = 1:lent
        a = SNR_Thre(ww1); b = SNR_Thre(ww1+lent);
        if a < SNRvalue && b < SNRvalue
            tInc(:, ww1+lent) = 1; tInc(:, ww1) = 1;
        elseif a > SNRvalue && b < SNRvalue
            tInc(:, ww1+lent) = tInc(:, ww1);
        elseif a < SNRvalue && b > SNRvalue
            tInc(:, ww1) = tInc(:, ww1+lent);
        end
    end
    tIncCh = tInc(extend+1:end-extend, :);
end

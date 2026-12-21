%-----------------------------------------------
%step 2 - subfunctions for removing bad channels
%-----------------------------------------------
%depends on inpaint_nans function, written by John D'Errico 2012

%bad channel defined as any where detector saturation occurs for >2sec, 
%or where power spectrum resembles white noise. 
%Feel free to change these parameters if you have a good reason to do so
%
%reasoning for default choices:
%- if saturation occurs, data will be 'NaN'. But if this only lasts a
%short amount of time (e.g. <8 points=<2 seconds at 4Hz), we can fill in what 
%those data points would have likely been with reasonable confidence.
%
%- power spectrum of the signal shows how many sine waves at each freq.
%make up the raw signal. Good signal should have a large peak at lower
%frequencies. Pure noise will have random numbers of all freqencies. 
%We will use a modified version of the quartile coefficient of
%dispersion
%(https://en.wikipedia.org/wiki/Quartile_coefficient_of_dispersion)
%to automatically decide which channels have good or bad
%signal. Essentially, it sums the frequency amplitudes in the
%first and fourth quartiles of the frequency range, and then
%compares them via (Q1-Q4)/(Q1+Q4). Larger QCoD is cleaner
%signal. Default threshold is set to 0.6-0.03*samprate based on 
%simulations of how much signal can be recovered at r=0.85 from imposed 
%noise (preprint in prep). Change first parameter to <0.6 to allow more 
%noise in the signal, or change to >0.6 for more stringency.  

% FIXED 2026-10-18: an earlier copy looped
% for c=1:size(d,2) (all 2N columns) and wrote channelmask(1,c), so a saturation run in a
% second-wavelength column grew the mask past N entries and flagged the wrong index; the
% another earlier copy passed a column vector to strfind and errored on any
% NaN. This version loops over channels, checks both wavelengths, and uses a row vector.
% Usage: removeBadChannels(d, samprate, P)  with P = pipelineParams(...) (preferred: thresholds from settings/defaults.json),
%        or removeBadChannels(d, samprate, satlength, QCoDthresh) with explicit values.
function [d, channelmask] = removeBadChannels(d, samprate, satlength, QCoDthresh)
    if isstruct(satlength)
        Pbc = satlength; QCoDthresh = qcodThreshold(Pbc, samprate); satlength = Pbc.badChannels.satlength_s;
    end
    % Exact-zero raw intensity is not a measurement: it is how a detector dropout / saturation can show up in exported .nirs
    % files. Treat it as missing so it is handled like any other saturation (short gaps filled, runs >= satlength flag the
    % channel). Left as zero it becomes Inf in optical density and crashes the wavelet step. Only EXACT zeros are touched:
    % some recordings contain many tiny negative values that are ordinary noise-level
    % readings, which hmrIntensity2OD handles with an absolute value. (2026-10-18)
    d(d == 0) = NaN;
    numchannels = size(d,2)/2;
    channelmask = ones(1,numchannels);
    runlen = true(1,round(satlength*samprate));
    for c=1:numchannels
        % both wavelengths of channel c: column c and column c+numchannels
        for col = [c, c+numchannels]
            if sum(isnan(d(:,col)))>0
                % a saturation run of >= satlength flags the channel; shorter gaps are only filled in
                if ~isempty(strfind(isnan(d(:,col))', runlen))
                    channelmask(1,c)=0;
                end
                d(:,col) = inpaint_nans(d(:,col),4);
            end
        end
        meand=d(:,c)-mean(d(:,c));
        [psd1,~]=pwelch(meand,[],[],[],samprate);
        psdquarters=round(length(psd1)/4);
        Q1 = sum(psd1(1:psdquarters));
        Q4 = sum(psd1(3*psdquarters+1:end));
        QCoD = (Q1-Q4)/(Q1+Q4);
        if ~(QCoD>=QCoDthresh)      % a flat channel has no power, so QCoD is NaN: it fails too
            channelmask(1,c)=0;
        end
        meand=d(:,c+numchannels)-mean(d(:,c+numchannels));
        [psd2,~]=pwelch(meand,[],[],[],samprate);
        Q1 = sum(psd2(1:psdquarters));
        Q4 = sum(psd2(3*psdquarters+1:end));
        QCoD = (Q1-Q4)/(Q1+Q4);
        if ~(QCoD>=QCoDthresh)
            channelmask(1,c)=0;
        end
    end
end

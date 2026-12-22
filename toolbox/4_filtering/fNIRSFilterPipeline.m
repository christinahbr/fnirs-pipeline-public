%-----------------------------------------------
% step 4 - our filtering pipeline
%-----------------------------------------------
% Note: depending on your correction choice raw data is converted at
% different times (i.e., raw > OD > Hb)
function [dconverted, dnormed, ssrInfo, auxInfo] = fNIRSFilterPipeline(d, SD, samprate, motionCorr, coords, t, ssrOpt, opts)
% d: raw intensity [T x (2*nMeas)] for TechEn (Homer2-style)
% SD: Homer SD struct
% motionCorr: method name (motionCorrMethod): 'spatialPC', 'cbsi', 'wavelet', 'ssrOnly', 'none', 'tpca' (targeted PCA in
%             optical density), 'tddr' (temporal derivative distribution repair in optical density), 'spline' (spline interpolation of
%             motion segments in optical density), 'splineWavelet' (spline, then wavelet), 'splineSG' (spline + Savitzky-Golay). Numbers are not accepted; baseline volatility and the SCN lab's PCA by channel were removed (docs/MOTION.md) (targeted PCA overrides: opts.pcaNSV, opts.pcaMaxIter)
% ssrOpt: short-channel regression (SSR) settings, run in addition to the selected
%         motionCorr method. Either a logical (true = run with the defaults below), or a
%         struct with any of these optional fields:
%           .doSSR          true = run SSR (error if the probe has no short channels), false = do not,
%                           'auto' = run it when the probe has short channels, otherwise skip (recorded in ssrInfo)
%           .shortThreshMM  channels with source-detector distance below this are
%                           "short" (default 15 mm)
%           .excludeBadShort true (default) = do not use short channels that are inactive
%                           in SD.MeasListAct (e.g. flagged by removeBadChannels) as regressors.
%           .fallbackToNextShort true (default) = a long channel whose nearest short channel is unusable uses the
%                           nearest usable short channel instead; false = leave it uncorrected (see
%                           shortSeparationRegression).
%           .regressor      'nearest' (default), 'correlated', 'mean' or 'pca': how the scalp signal is built from the short
%                           channels (see shortSeparationRegression). 'tcca': temporally embedded CCA (von Luhmann et al.,
%                           2020) of the short channels and, when given, the accelerometer, learned from opts.tccaFilter
%                           (from tccaTrain on a rest recording) or from opts.tccaTrainWindow_s of this recording
%                           ([start end] in seconds, or 'all'); with 'tcca' the accelerometer enters the tCCA and is not
%                           regressed separately.
%
% opts:   optional struct of pipeline options
%           .aux                  accelerometer/gyroscope data on the optical time grid
%                                 (T x 4 x 3 for NIRSport2, see auxMotionRegressors). If present and
%                                 non-trivial, its motion components are regressed out of the optical
%                                 density (OD-space methods: motionCorr 2, 5, 6, 7, 8, 9, 10, 11, 12) after the bandpass
%                                 and before SSR. Skipped, with the reason in auxInfo, if absent or all zeros.
%           .useAux               true (default when .aux is given). false = do not use aux.
%           .params               parameter set from pipelineParams('<dataset>'); ALL thresholds/settings default to settings/defaults.json
%                                 (+ dataset overrides) - none are hard-coded in this file.
%           .bandpassHz           [high-pass low-pass] in Hz; default P.bandpass.hz; see BANDPASS FILTER below.
%           .nanInactiveChannels  false (default). true = set columns with
%                                 SD.MeasListAct==0 to NaN before filtering.
%
% Outputs:
%   dconverted: Hb data [T x 3 x nCh] (HbO/HbR/HbT) AFTER wavelet/etc and optional SSR
%   dnormed:    z-scored version of dconverted
%   ssrInfo:    info about detected short/long channels and regression
%   auxInfo:    what the accelerometer step did (used, reason, nComponents, medianR2, ...)
    % All thresholds/settings come from the parameter set (settings/defaults.json + dataset overrides; see toolbox/config/pipelineParams.m).
    % Pass opts.params = pipelineParams('<dataset>') to use a dataset's values; otherwise the defaults file is used.
    if exist('opts','var') && isstruct(opts) && isfield(opts,'params'), P = opts.params; else, P = pipelineParams(); end
    motionCorr = motionCorrMethod(motionCorr);   % name -> internal code; stops with a clear message for numbers, removed or unknown methods
    ssrCfg = struct('doSSR', P.ssr.doSSR, 'shortThreshMM', P.ssr.shortThreshMM, 'excludeBadShort', P.ssr.excludeBadShort, ...
                    'fallbackToNextShort', P.ssr.fallbackToNextShort, 'regressor', 'nearest');
    if isfield(P.ssr, 'regressor'), ssrCfg.regressor = P.ssr.regressor; end      % parameter sets saved before this setting existed used the nearest short channel
    if exist('ssrOpt','var') && ~isempty(ssrOpt)
        if isstruct(ssrOpt)
            fn = fieldnames(ssrOpt);
            for k = 1:numel(fn)
                if isfield(ssrCfg, fn{k}), ssrCfg.(fn{k}) = ssrOpt.(fn{k}); end
            end
        else
            ssrCfg.doSSR = ssrOpt;
        end
    end
    % doSSR: true / false, or 'auto' = use short channels only if the probe has them (no error when it does not)
    ssrAuto = (ischar(ssrCfg.doSSR) || isstring(ssrCfg.doSSR)) && strcmpi(ssrCfg.doSSR, 'auto');
    if ssrAuto
        doSSR = true;
    elseif ischar(ssrCfg.doSSR) || isstring(ssrCfg.doSSR)
        error('fNIRSFilterPipeline:doSSR', 'ssr.doSSR must be true, false or ''auto'' (got ''%s'')', ssrCfg.doSSR);
    else
        doSSR = logical(ssrCfg.doSSR);
    end

    % shortIdx = channel numbers (order of unique source-detector pairs, wavelength 1);
    % shortMeas = MeasList rows of those channels (both wavelengths).
    ssrInfo = struct('didSSR', false, 'shortIdx', [], 'shortMeas', [], 'method', '', 'notes', '', ...
                     'shortThreshMM', ssrCfg.shortThreshMM, ...
                     'excludeBadShort', ssrCfg.excludeBadShort, 'fallbackToNextShort', ssrCfg.fallbackToNextShort, 'regressor', ssrCfg.regressor, 'shortUsed', [], 'shortExcluded', [], ...
                     'refShort', [], 'refDistMM', [], 'nearestShort', [], 'skippedLong', [], 'refShortWl', [], 'nShortComponents', NaN, 'nNonFiniteOD', 0, 'pcaComponents', NaN, 'motionFracFlagged', NaN);

    % ------------------------------------------------------------------------------------------------
    % BANDPASS FILTER -- every parameter, with sources. (The numeric values quoted below describe the 0.008-0.2 Hz band that was
    % measured; the band actually used is P.bandpass.hz from settings/defaults.json.) 
    % (The values come from the SCN fNIRS toolbox this pipeline descends from; that toolbox does not document
    % how they were chosen. The justification below is from the literature, added afterwards. The sources reviewed do not define
    % an "ideal" band; for synchrony/ISC work the band is explicitly described as arbitrary [Zhou 2026].)
    %
    %  HIGH-PASS 0.008 Hz (periods > ~125 s; -6 dB point, because the filter is run forward and backward)
    %     Must stay below the slowest signal you need: a cutoff above the task frequency attenuates the task
    %     component and "can lead to false negatives"; ~0.01 Hz removes trends as slow as ~100 s and is fine for
    %     blocks < 100 s, use lower for sustained activity [Pinti 2019]. Too high a value "can remove the actual
    %     desired brain signal"; drift can instead be modelled in a GLM [Yucel 2021, 3.4.6].
    %  LOW-PASS 0.2 Hz (-6 dB at 0.2, -22 dB at 0.3, -49 dB at 0.5 Hz)
    %     Removes cardiac (~1-1.3 Hz) and part of respiration (~0.25 Hz). Mayer waves (~0.1 Hz) stay inside the band
    %     and cannot be filtered out; use short-channel regression [Pinti 2019; Yucel 2021 3.5]. Common choices:
    %     0.01-0.5 Hz was the most frequent bandpass in 110 reviewed papers [Pinti 2019] and was used in an fNIRS ISC
    %     study [Somech 2022]; GLM guidance says "typically 0.5 Hz or higher" [Yucel 2021]; hyperscanning studies
    %     average ~0.14 Hz [Zhou 2026]. 0.2 Hz is therefore a reasonable ISC choice, not a standard.
    %  TYPE / ORDER  Butterworth, high-pass 5th order, low-pass 3rd order (orders fixed in hmrBandpassFilt)
    %     Reports should state type, order and cutoffs; Butterworth is common (3rd order zero-phase 0.01-0.5 Hz is
    %     the example in [Yucel 2021]; 2nd order in [Somech 2022]). A 5th-order Butterworth recovered the response as
    %     well as a 1000th-order FIR [Pinti 2019]. Numerical stability warnings in [Pinti 2019] concern high orders;
    %     measured here at 5.09 Hz this filter agrees with an exact reference to ~1e-4.
    %  ZERO-PHASE (filtfilt)  required offline so the phase response does not distort the signal [Yucel 2021].
    %  DOMAIN  optical density here; filtering OD or concentration made no significant difference [Pinti 2019].
    %  SCAN EDGES  the first ~40 s (and last ~40 s) of a filtered scan have inflated variance (measured, white-noise
    %     input; [Nastase 2019] advise dropping the first 10 s of an epoch and warn it may take longer). Filter the
    %     whole scan, then cut segments, and keep analysed segments >= ~40 s away from the scan edges.
    %
    %  ISC vs GLM.  For ISC the filtered series are correlated across people; serial correlation does not bias the
    %  correlation but invalidates parametric tests, so use circular-shift / phase-randomization / subject-wise
    %  bootstrap inference [Nastase 2019; Chen 2016; Somech 2022 used 10,000 circular shifts].
    %  For a GLM this prefilter should be revisited: noise is coloured and prefiltering biases beta estimates, so
    %  prewhitening (AR-IRLS) is generally recommended over prefiltering [Huppert 2016; Barker 2013]; sources differ
    %  (Pinti 2019 found precoloring best of the methods they tested and did not test prewhitening). Report whatever you use.
    %
    %  Change with opts.bandpassHz = [hp lp]; the accelerometer features use the same band automatically.
    %  To choose a band from your own ISC data see toolbox/5_qualityControl/iscBandDiagnostic.m (long vs short channels,
    %  after Zhou 2026). If you change the band, set it in your study's overrides file.
    %
    %  [Barker 2013] Biomed Opt Express 4(8):1366, doi:10.1364/BOE.4.001366   [Chen 2016] NeuroImage 142:248
    %  [Huppert 2016] Neurophotonics 3(1):010401, doi:10.1117/1.NPh.3.1.010401  [Nastase 2019] SCAN 14(6):667, doi:10.1093/scan/nsz037
    %  [Pinti 2019] Front Hum Neurosci 12:505, doi:10.3389/fnhum.2018.00505    [Somech 2022] Front Neurosci 16:913540
    %  [Yucel 2021] Neurophotonics 8(1):012101, doi:10.1117/1.NPh.8.1.012101  [Zhou 2026] Sci Rep 16:19400, doi:10.1038/s41598-026-50540-z
    % ------------------------------------------------------------------------------------------------
    bp = P.bandpass.hz;
    if exist('opts','var') && isstruct(opts) && isfield(opts,'bandpassHz') && numel(opts.bandpassHz) == 2
        bp = opts.bandpassHz(:)';
    end

    auxIn = []; useAux = true;
    if exist('opts','var') && isstruct(opts)
        if isfield(opts,'aux'), auxIn = opts.aux; end
        if isfield(opts,'useAux') && ~opts.useAux, useAux = false; end
    end
    auxInfo = struct('used', false, 'reason', 'no aux provided', 'source', '', 'nFeatures', 0, ...
                     'nComponents', 0, 'varExplainedPCA', NaN, 'medianR2', NaN, 'maxR2', NaN);
    if ~useAux, auxInfo.reason = 'disabled (opts.useAux = false)'; end
    if ~isempty(auxIn) && useAux && ~(motionCorr==2 || motionCorr==5 || motionCorr==6 || motionCorr==7 || motionCorr==8 || motionCorr==9 || motionCorr==10 || motionCorr==11 || motionCorr==12)
        auxInfo.reason = 'aux regression is only implemented for OD-space methods (spatialPC, wavelet, ssrOnly, none, tpca, tddr, spline, splineWavelet, splineSG)';
        useAux = false;
    end

    warning off; % Homer warnings
    if exist('opts','var') && isstruct(opts) && isfield(opts,'nanInactiveChannels') && opts.nanInactiveChannels
        d(:,SD.MeasListAct==0)=NaN; % doesn't matter if this happens before or after z-scoring (z-scores are within channel)
    end
    dconverted = [];
    dnormed    = [];

    if motionCorr==4
        dfiltered = d;
        [dconverted, ~] = hmrIntensity2Conc(dfiltered, SD, samprate, bp(1), bp(2), P.ppf);
    end

    if motionCorr==4
        dconverted = hmrMotionCorrectCbsi(dconverted, SD);
    end

    if motionCorr==2 || motionCorr==5 || motionCorr==6 || motionCorr==7 || motionCorr==8 || motionCorr==9 || motionCorr==10 || motionCorr==11 || motionCorr==12

        dod = hmrIntensity2OD(d);
        % safety net: non-finite optical density (e.g. zero intensity that was not removed upstream) would crash the wavelet step
        nf = ~isfinite(dod);
        if any(nf(:))
            ssrInfo.nNonFiniteOD = nnz(nf);
            dod(nf) = NaN; dod = fillmissing(dod, 'linear', 'EndValues', 'nearest');
        end

        % ---- Motion correction in OD space ----
        if motionCorr==2
            % spatial PC filter: runs on HbO and HbR after conversion, below (Zhang et al., 2016). Needs channel coordinates from a probeInfo file.
            if ~exist('coords','var') || isempty(coords)
                error('fNIRSFilterPipeline:noCoords', 'spatialPC (spatial PC filter) needs channel coordinates from a *_probeInfo.mat file in the scan folder; none found');
            end
        elseif motionCorr==5
            dod = hmrMotionCorrectWavelet(dod, SD, P.motionCorrection.waveletIQR);
        elseif motionCorr==9
            % TDDR (Fishburn et al., 2019): the authors' reference code on the unfiltered optical density of the channels in use
            [dod, tddrInfo] = motionCorrectTDDR(dod, SD, samprate);
            ssrInfo.tddrChannelsCorrected = tddrInfo.nCorrected;
        elseif motionCorr==10 || motionCorr==11
            % Spline interpolation of the motion segments in optical density (Scholkmann et al., 2010; Homer2's hmrMotionCorrectSpline,
            % p = P.motionCorrection.splineP). Motion is detected on the same unfiltered optical density with the P.motionDetection
            % thresholds, as for targeted PCA. 'splineWavelet' then runs wavelet filtering (waveletIQR) on the result, the order
            % Di Lorenzo et al. (2019) tested ("Spl + Wav").
            md = P.motionDetection;
            [tIncS, tIncChS] = hmrMotionArtifactByChannel(dod, samprate, SD, ones(size(dod,1),1), md.tMotion_s, md.tMask_s, md.stdThresh, md.ampThresh);
            tS = (0:size(dod,1)-1)' / samprate;
            dod = hmrMotionCorrectSpline(dod, tS, SD, tIncChS, P.motionCorrection.splineP);
            ssrInfo.motionFracFlagged = mean(tIncS == 0);
            if motionCorr==11
                dod = hmrMotionCorrectWavelet(dod, SD, P.motionCorrection.waveletIQR);
            end
        elseif motionCorr==12
            % spline + Savitzky-Golay (Jahani et al., 2018; port of Homer3 hmrR_MotionCorrectSplineSG). The method uses its own
            % baseline-shift detector, not the P.motionDetection thresholds.
            [dod, tIncSG] = hmrMotionCorrectSplineSG(dod, samprate, SD, P.motionCorrection.splineP, P.motionCorrection.splineSGFrame_s);
            ssrInfo.motionFracFlagged = mean(any(tIncSG(:, SD.MeasListAct==1) == 0, 2));
        elseif motionCorr==8
            % Targeted PCA in optical density as published (Yucel et al., 2014; port of Homer3 hmrR_MotionCorrectPCArecurse).
            % Motion is detected on the optical density (P.motionDetection thresholds) before every pass.
            pv = P.motionCorrection.tpca.nSV; pi_ = P.motionCorrection.tpca.maxIter;
            if exist('opts','var') && isstruct(opts)
                if isfield(opts,'pcaNSV') && ~isempty(opts.pcaNSV), pv = opts.pcaNSV; end
                if isfield(opts,'pcaMaxIter') && ~isempty(opts.pcaMaxIter), pi_ = opts.pcaMaxIter; end
            end
            [dod, tIncP, ~, nUsedP, tInc0P] = hmrMotionCorrectTPCA(dod, samprate, SD, ones(size(dod,1),1), P.motionDetection, pv, pi_);
            ssrInfo.pcaComponents = nUsedP; ssrInfo.motionFracFlagged = mean(tInc0P == 0); ssrInfo.motionFracLeftAfterTPCA = mean(tIncP == 0);
        elseif motionCorr==7
            % no motion-correction step. Short-channel and accelerometer regression still follow their own settings (ssr.doSSR, opts.useAux),
            % as with every OD-space code (2026-11-01). Before 2026-10-30 code 7 went intensity -> Hb in one step with neither regression;
            % with both off the result is unchanged. Analyses that used motionCorr 2 without probe coordinates as "no correction" get the
            % same result from code 7 (code 2 now stops when it has no coordinates instead of silently skipping the filter).
        elseif motionCorr==6
            % SSR-only mode (no wavelet)
            doSSR = true;
            ssrCfg.doSSR = true;
        end

        % ---- Bandpass in OD ----
        dod = hmrBandpassFilt(dod, samprate, bp(1), bp(2), P.bandpass.highpassOrder, P.bandpass.lowpassOrder);

        % ---- accelerometer/gyroscope regression in OD (when aux data are available) ----
        useTCCA = doSSR && strcmpi(ssrCfg.regressor, 'tcca');
        if useAux && ~isempty(auxIn) && ~useTCCA
            if isnumeric(auxIn) && size(auxIn,1) ~= size(dod,1)
                auxInfo.reason = sprintf('aux length (%d) does not match data length (%d)', size(auxIn,1), size(dod,1));
            else
                optsAux = opts; optsAux.bandpass = bp; optsAux.t = t(:);
                if ~isfield(optsAux,'maxComponents'), optsAux.maxComponents = P.aux.maxComponents; end
                if ~isfield(optsAux,'varExplained'), optsAux.varExplained = P.aux.varExplained; end
                if ~isfield(optsAux,'nativeDetrendSec'), optsAux.nativeDetrendSec = P.aux.nativeDetrendSec; end   % accelerometer features use the same band as the optical data
                [Raux, ainfo] = auxMotionRegressors(auxIn, samprate, optsAux);
                if isempty(Raux)
                    auxInfo.reason = ainfo.reason;
                else
                    [dod, r2aux] = hmrAuxRegress(dod, Raux);
                    auxInfo.used = true; auxInfo.reason = ''; auxInfo.source = ainfo.source;
                    auxInfo.nFeatures = ainfo.nFeatures; auxInfo.nComponents = ainfo.nComponents;
                    auxInfo.varExplainedPCA = ainfo.varExplained;
                    auxInfo.medianR2 = median(r2aux,'omitnan'); auxInfo.maxR2 = max(r2aux);
                end
            end
        end

        % ---- SSR in OD (optional) ----
        if doSSR
            [ssrInfo.shortIdx, ssrInfo.shortMeas] = findShortChannels(SD, ssrCfg.shortThreshMM);
            if isempty(ssrInfo.shortIdx)
                ssrInfo.method = 'ssr_skipped_no_short_channels';
                ssrInfo.notes  = sprintf('no channels shorter than %g mm in SD', ssrCfg.shortThreshMM);
                if all(SD.SrcPos(:) == 0) && all(SD.DetPos(:) == 0), ssrInfo.notes = 'the probe positions are all zero, so short channels cannot be found from the geometry'; end
                if ~ssrAuto, error('SSR requested but %s', ssrInfo.notes); end
            end
        end
        if doSSR && ~isempty(ssrInfo.shortIdx)
            dodBefore = dod;
            if useTCCA
                % temporally embedded CCA (von Luhmann et al., 2020; port of Homer3 hmrR_tCCA). AUX = active short channels
                % (both wavelengths) plus the accelerometer when given, bandpassed like the optical data.
                shortAct = ssrInfo.shortMeas(SD.MeasListAct(ssrInfo.shortMeas) == 1);
                longIdx = setdiff(find(SD.MeasListAct == 1), ssrInfo.shortMeas);
                AUXt = dod(:, shortAct);
                if useAux && isnumeric(auxIn) && ~isempty(auxIn) && size(auxIn,1) == size(dod,1)
                    A2 = reshape(auxIn, size(auxIn,1), []); A2 = A2(:, std(A2) > 0);
                    if ~isempty(A2), AUXt = [AUXt hmrBandpassFilt(A2, samprate, bp(1), bp(2), P.bandpass.highpassOrder, P.bandpass.lowpassOrder)]; auxInfo.used = true; auxInfo.reason = 'entered the tCCA'; end
                end
                if exist('opts','var') && isstruct(opts) && isfield(opts,'tccaFilter') && ~isempty(opts.tccaFilter)
                    Ft = opts.tccaFilter;
                elseif exist('opts','var') && isstruct(opts) && isfield(opts,'tccaTrainWindow_s') && ~isempty(opts.tccaTrainWindow_s)
                    w = opts.tccaTrainWindow_s;
                    if ischar(w) && strcmpi(w, 'all'), rows = true(size(dod,1),1); else, tt = (0:size(dod,1)-1)'/samprate; rows = tt >= w(1) & tt <= w(2); end
                    Ft = tccaTrain(dod(rows, longIdx), AUXt(rows,:), samprate, P.tcca);
                else
                    error('fNIRSFilterPipeline:tccaTraining', 'ssr.regressor ''tcca'' needs opts.tccaFilter (tccaTrain on a rest recording) or opts.tccaTrainWindow_s');
                end
                [dod, tinfo] = tccaRegress(dod, longIdx, tccaRegressors(AUXt, Ft));
                ssrInfo.tccaNRegressors = size(Ft.filter, 2); ssrInfo.tccaCorr = Ft.ccac; ssrInfo.tccaMedianR2 = median(tinfo.r2, 'omitnan');
                ssrInfo.tccaWarning = Ft.warning;
                hinfo = struct('shortUsed', shortAct, 'shortExcluded', setdiff(ssrInfo.shortMeas, shortAct), 'refShort', [], 'refDistMM', [], ...
                               'nearestShort', [], 'skippedLong', [], 'refShortWl', [], 'nComponents', size(Ft.filter,2), 'noRef', isempty(shortAct) && size(AUXt,2) == 0);
            else
                [dod, hinfo] = shortSeparationRegression(dod, SD, ssrCfg.shortThreshMM, ssrCfg.excludeBadShort, ssrCfg.fallbackToNextShort, ssrCfg.regressor);
            end
            ssrInfo.method = 'ssr_on_OD';
            ssrInfo.shortUsed = hinfo.shortUsed;
            ssrInfo.shortExcluded = hinfo.shortExcluded;
            ssrInfo.refShort = hinfo.refShort; ssrInfo.refDistMM = hinfo.refDistMM;
            ssrInfo.nearestShort = hinfo.nearestShort; ssrInfo.skippedLong = hinfo.skippedLong;
            ssrInfo.refShortWl = hinfo.refShortWl; ssrInfo.nShortComponents = hinfo.nComponents;
            if hinfo.noRef, ssrInfo.method = 'ssr_skipped_no_active_short_channels'; end
            % record what actually happened, not just that the call returned
            ssrInfo.didSSR = ~isequaln(dod, dodBefore);
            if ~ssrInfo.didSSR
                if strcmp(ssrInfo.method,'ssr_skipped_no_active_short_channels')
                    ssrInfo.notes = 'all short channels inactive in SD.MeasListAct; SSR skipped';
                else
                    ssrInfo.notes = 'short-channel regression left the data unchanged';
                end
            end
        end

        % ---- Convert OD -> Hb ----
        ppf = P.ppf;
        dconverted = hmrOD2Conc(dod, SD, ppf);
        if motionCorr==2, dconverted = spatialFilterHb(dconverted, SD, coords, ssrCfg.shortThreshMM, P.motionCorrection.spatialPCSigmaDeg); end
    elseif doSSR
        % short-channel regression is applied to optical density, so it only runs with the OD-space methods (as the accelerometer step)
        ssrInfo.method = 'ssr_skipped_method';
        ssrInfo.notes  = sprintf('short-channel regression runs only with spatialPC, wavelet, ssrOnly, none, tpca, tddr, spline or splineWavelet (got internal code %d)', motionCorr);
    end

    dnormed = zscore(dconverted);
    warning on;
    if strcmp(ssrInfo.method, 'ssr_skipped_method') && ~ssrAuto
        warning('fNIRSFilterPipeline:ssrSkipped', '%s; the data were NOT short-channel corrected', ssrInfo.notes);
    end

end

function dc = spatialFilterHb(dc, SD, coords, threshMM, sigmaDeg)
% Spatial PC filter on HbO and on HbR separately, over the active long channels (Zhang et al., 2016); HbT is their sum.
    N = size(dc, 3);
    if size(coords, 1) ~= N, error('fNIRSFilterPipeline:coords', 'spatialPC: %d channel coordinates for %d channels', size(coords, 1), N); end
    act = true(N, 1);
    if isfield(SD, 'MeasListAct') && numel(SD.MeasListAct) == 2 * N, act = SD.MeasListAct(1:N) ~= 0 & SD.MeasListAct(N+1:end) ~= 0; end
    use = act(:); use(findShortChannels(SD, threshMM)) = false;
    if any(use) && nnz(use) < 3        % one channel is its own "global" signal and comes back as zero; two share one component
        error('fNIRSFilterPipeline:spatialPCChannels', 'spatialPC: only %d long channels remain after screening; the spatial PC filter needs wide head coverage', nnz(use));
    end
    for hb = 1:2
        dc(:, hb, use) = spatialPCFilter(reshape(dc(:, hb, use), size(dc, 1), []), coords(use, :), sigmaDeg);
    end
    dc(:, 3, :) = dc(:, 1, :) + dc(:, 2, :);
end

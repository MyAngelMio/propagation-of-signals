function [channel, generationInfo] = generateStatisticalChannel( ...
    parameters, scenarioId, request)
%GENERATESTATISTICALCHANNEL Generate an empirical Snapshot-bootstrap channel.
%
% Each realization samples one complete clean Snapshot with replacement.
% request.samplingMode: "scenario" (default) or "nearest" with neighborCount.
% Distance selects a pool in nearest mode; no geometric delay/Doppler shift.
% The 15 alpha/tau/nu records remain paired. The source alpha scale is
% removed using the Phase 3 effective gain at the source distance and the
% target gain is applied once. No shadow-fading term or random phase is added.

arguments
    parameters (1,1) struct
    scenarioId (1,1) string
    request (1,1) struct
end

requiredRequest = {'targetDistance_m', 'numRealizations', 'localTime_s', ...
    'frequencyOffset_Hz', 'randomSeed'};
for k = 1:numel(requiredRequest)
    if ~isfield(request, requiredRequest{k})
        error('generateStatisticalChannel:MissingRequestField', ...
            'request is missing required field %s.', requiredRequest{k});
    end
end

scenarioParameter = findScenario(parameters.scenarios, scenarioId);
for k = 1:numel(requiredRequest)
    key = requiredRequest{k};
    v = request.(key);
    if ~isnumeric(v) || ~isreal(v) || ~isvector(v) || isempty(v) || any(~isfinite(v(:)))
        error('generateStatisticalChannel:InvalidNumericInput', ...
            '%s must contain finite real numeric values in a scalar or vector.',key);
    end
end
targetDistance_m = double(request.targetDistance_m);
numRealizations = double(request.numRealizations);
localTime_s = double(request.localTime_s(:));
frequencyOffset_Hz = double(request.frequencyOffset_Hz(:).');
randomSeed = double(request.randomSeed);

if ~isscalar(targetDistance_m) || targetDistance_m <= 0
    error('generateStatisticalChannel:InvalidTargetDistance', ...
        'targetDistance_m must be one finite positive scalar.');
end
if ~isscalar(numRealizations) || ...
        numRealizations < 1 || numRealizations ~= floor(numRealizations)
    error('generateStatisticalChannel:InvalidRealizationCount', ...
        'numRealizations must be a positive integer.');
end
if ~isscalar(randomSeed) || randomSeed<0 || randomSeed>double(intmax('uint32')) || ...
        randomSeed ~= floor(randomSeed)
    error('generateStatisticalChannel:InvalidRandomSeed', ...
        'randomSeed must be an integer in [0, 2^32-1].');
end

% Reuse the Phase 5.1 data boundary and infer the project root from the
% parameter source contract. This keeps source selection centralized.
projectRoot = fileparts(fileparts(fileparts(parameters.sourceFiles.cleanMPCMAT)));
data = loadCleanMPCData(scenarioId, string(projectRoot));
% Use full-precision clean endpoints, not rounded Phase 3 report values.
limits = [min(data.snapshotDistance_m),max(data.snapshotDistance_m)];
if targetDistance_m < limits(1) || targetDistance_m > limits(2)
    error('generateStatisticalChannel:DistanceExtrapolation', ...
        'Target distance %.16g m is outside [%.16g, %.16g] m for %s.', ...
        targetDistance_m,limits(1),limits(2),scenarioId);
end

mode = "scenario";
if isfield(request,'samplingMode')
    mode = string(request.samplingMode);
end
if ~isscalar(mode) || ismissing(mode) || ~ismember(mode,["scenario","nearest"])
    error('generateStatisticalChannel:InvalidMode','Use scenario or nearest.');
end
if mode == "nearest"
    if ~isfield(request,'neighborCount')
        error('generateStatisticalChannel:MissingNeighborCount','Specify neighborCount in nearest mode.');
    end
    pool = nearestSnapshotRows(data.snapshotDistance_m,targetDistance_m,request.neighborCount);
else
    if isfield(request,'neighborCount')
        error('generateStatisticalChannel:UnexpectedNeighborCount','neighborCount requires nearest mode.');
    end
    pool = (1:data.numSnapshots)';
end

oldRng = rng;
cleanup = onCleanup(@() rng(oldRng)); %#ok<NASGU>
rng(randomSeed, 'twister');
sampledCleanSnapshotRow = pool(randi(numel(pool),numRealizations,1));

sourceDistance_m = data.snapshotDistance_m(sampledCleanSnapshotRow);
sourceAlpha = data.alpha(sampledCleanSnapshotRow, :);
sourceTau_s = data.tau_s(sampledCleanSnapshotRow, :);
sourceNu_Hz = data.nu_Hz(sampledCleanSnapshotRow, :);

sourceGain = effectiveLargeScaleGain(scenarioParameter.largeScale, sourceDistance_m);
targetGain = effectiveLargeScaleGain(scenarioParameter.largeScale, targetDistance_m);
amplitudeScaleFactor = sqrt(targetGain ./ sourceGain);
powerScaleFactor = targetGain ./ sourceGain;
for factor = {sourceGain,targetGain,amplitudeScaleFactor,powerScaleFactor}
    v = factor{1};
    if ~isreal(v) || any(~isfinite(v) | v<=0,'all')
        error('generateStatisticalChannel:InvalidGain','Expected finite positive real gains.');
    end
end

% Only the amplitude scale changes. Path delays, Doppler, and relative
% complex alpha phases are copied as one complete Snapshot.
alphaScaled = sourceAlpha .* amplitudeScaleFactor;

T = numel(localTime_s);
F = numel(frequencyOffset_Hz);
N = data.numMPC;
pathGains = complex(zeros(numRealizations, T, N));
frequencyResponse = complex(zeros(numRealizations, T, F));
for realization = 1:numRealizations
    alpha = alphaScaled(realization, :).';
    tau_s = sourceTau_s(realization, :).';
    nu_Hz = sourceNu_Hz(realization, :).';
    realizationPathGains = exp(1i * 2 * pi * (localTime_s * nu_Hz.')) .* alpha.';
    realizationFrequencyPhase = exp(-1i * 2 * pi * (tau_s * frequencyOffset_Hz));
    realizationFrequencyResponse = realizationPathGains * realizationFrequencyPhase;
    pathGains(realization, :, :) = reshape(realizationPathGains, [1, T, N]);
    frequencyResponse(realization, :, :) = reshape(realizationFrequencyResponse, [1, T, F]);
end

channel = struct();
channel.schemaVersion = "phase5.3";
channel.delayReference = data.delayReference;
channel.scenarioId = scenarioId;
channel.realizationIndex = (1:numRealizations).';
channel.cleanSnapshotRow = sampledCleanSnapshotRow;
channel.originalSnapshotIndex = data.snapshotIndex(sampledCleanSnapshotRow);
channel.sourceDistance_m = sourceDistance_m;
channel.samplingMode = mode;
channel.sourceMinusTarget_m = sourceDistance_m - targetDistance_m;
channel.targetDistance_m = targetDistance_m;
channel.measurementTime_s = data.snapshotTime_s(sampledCleanSnapshotRow);
channel.localTime_s = localTime_s;
channel.frequencyOffset_Hz = frequencyOffset_Hz;
channel.alpha_original = sourceAlpha;
channel.alpha_scaled = alphaScaled;
channel.alpha = alphaScaled;
channel.tau_s = sourceTau_s;
channel.tau_us = sourceTau_s .* 1e6;
channel.nu_Hz = sourceNu_Hz;
channel.doppler_Hz = sourceNu_Hz;
channel.sourceLargeScaleGain_linear = sourceGain;
channel.targetLargeScaleGain_linear = repmat(targetGain, numRealizations, 1);
channel.amplitudeScaleFactor = amplitudeScaleFactor;
channel.powerScaleFactor = powerScaleFactor;
channel.pathGains = pathGains;
channel.pathPower_linear = abs(pathGains).^2;
channel.frequencyResponse = frequencyResponse;
channel.envelope = abs(frequencyResponse);
channel.power_linear = abs(frequencyResponse).^2;
channel.impulseResponse = struct( ...
    'representation', "discrete complete Snapshot MPC groups", ...
    'pathGains', pathGains, ...
    'pathDelay_s', sourceTau_s, ...
    'pathPower_linear', abs(pathGains).^2);

generationInfo = struct();
generationInfo.schemaVersion = "phase5.3";
generationInfo.modelName = "empirical_snapshot_bootstrap";
generationInfo.dataOrigin = "clean measured MPC data resampled by complete Snapshot";
generationInfo.scenarioId = scenarioId;
generationInfo.targetDistance_m = targetDistance_m;
generationInfo.distanceRange_m = limits;
generationInfo.numRealizations = numRealizations;
generationInfo.randomSeed = randomSeed;
generationInfo.mpcPerRealization = N;
generationInfo.samplingMode = mode;
generationInfo.candidateCleanRows = pool;
generationInfo.candidateCount = numel(pool);
generationInfo.maxCandidateGap_m = max(abs(data.snapshotDistance_m(pool)-targetDistance_m));
generationInfo.distanceConditionsSampling = mode == "nearest" && numel(pool)<data.numSnapshots;
generationInfo.sampledSnapshotRule = "uniform with replacement over complete clean Snapshots";
if mode == "nearest"
    generationInfo.sampledSnapshotRule = "uniform with replacement over nearest complete Snapshots by horizontal distance";
end
generationInfo.alphaScalingRule = "alpha_scaled=alpha_original*sqrt(G_LS(target)/G_LS(source))";
generationInfo.largeScaleGainAppliedOnce = true;
generationInfo.shadowFadingAdded = false;
generationInfo.randomPhaseAdded = false;
generationInfo.independentMPCSampling = false;
generationInfo.scenarioParametersMixed = false;
generationInfo.localTimeUnit = "s";
generationInfo.frequencyOffsetUnit = "Hz";
generationInfo.delayUnit = "s";
generationInfo.delayReference = channel.delayReference;
generationInfo.targetDistanceAdjustsDelay = false;
generationInfo.targetDistanceAdjustsDoppler = false;
generationInfo.measurementTimeReference = "source Snapshot only; not target flight time";
generationInfo.formula = "H=sum_l alpha_scaled_l*exp(+j*2*pi*nu_l*u)*exp(-j*2*pi*f*tau_l)";
generationInfo.sourceFiles = data.source;
generationInfo.assumptions = [ ...
    "The clean Snapshot is the atomic empirical sample.", ...
    "The model is intended for the measured distance range only.", ...
    "No joint alpha/tau/nu distribution beyond complete-Snapshot resampling is assumed.", ...
    "The Phase 3 model is relative/effective power, not absolute calibrated path loss."]; 
end

function scenarioParameter = findScenario(scenarios, scenarioId)
for k = 1:numel(scenarios)
    if string(scenarios(k).scenarioId) == scenarioId
        scenarioParameter = scenarios(k);
        return;
    end
end
error('generateStatisticalChannel:UnknownScenario', 'Scenario is absent from parameters: %s', scenarioId);
end

function gain = effectiveLargeScaleGain(model, distance_m)
effectiveLoss_dB = model.interceptEffectiveLoss_dB + ...
    model.slope_dB_per_decade .* log10(distance_m ./ model.referenceDistance_m);
gain = 10 .^ (-effectiveLoss_dB ./ 10);
end

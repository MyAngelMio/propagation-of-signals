function [channel, generationInfo] = generateStatisticalChannel( ...
    parameters, scenarioId, request)
%GENERATESTATISTICALCHANNEL Generate an empirical Snapshot-bootstrap channel.
%
% Each realization samples one complete clean Snapshot with replacement.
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
targetDistance_m = double(request.targetDistance_m);
numRealizations = double(request.numRealizations);
localTime_s = double(request.localTime_s(:));
frequencyOffset_Hz = double(request.frequencyOffset_Hz(:).');
randomSeed = double(request.randomSeed);

if ~isscalar(targetDistance_m) || ~isfinite(targetDistance_m) || targetDistance_m <= 0
    error('generateStatisticalChannel:InvalidTargetDistance', ...
        'targetDistance_m must be one finite positive scalar.');
end
if targetDistance_m < scenarioParameter.distanceRange_m(1) || ...
        targetDistance_m > scenarioParameter.distanceRange_m(2)
    error('generateStatisticalChannel:DistanceExtrapolation', ...
        'Target distance %.6g m is outside the measured range [%.6g, %.6g] m for %s.', ...
        targetDistance_m, scenarioParameter.distanceRange_m(1), ...
        scenarioParameter.distanceRange_m(2), scenarioId);
end
if ~isscalar(numRealizations) || ~isfinite(numRealizations) || ...
        numRealizations < 1 || numRealizations ~= floor(numRealizations)
    error('generateStatisticalChannel:InvalidRealizationCount', ...
        'numRealizations must be a positive integer.');
end
if isempty(localTime_s) || any(~isfinite(localTime_s)) || ~isreal(localTime_s)
    error('generateStatisticalChannel:InvalidLocalTime', ...
        'localTime_s must contain finite real seconds.');
end
if isempty(frequencyOffset_Hz) || any(~isfinite(frequencyOffset_Hz)) || ...
        ~isreal(frequencyOffset_Hz)
    error('generateStatisticalChannel:InvalidFrequencyGrid', ...
        'frequencyOffset_Hz must contain finite real hertz values.');
end
if ~isscalar(randomSeed) || ~isfinite(randomSeed) || ...
        randomSeed ~= floor(randomSeed)
    error('generateStatisticalChannel:InvalidRandomSeed', ...
        'randomSeed must be one finite integer.');
end

% Reuse the Phase 5.1 data boundary and infer the project root from the
% parameter source contract. This keeps source selection centralized.
projectRoot = fileparts(fileparts(fileparts(parameters.sourceFiles.cleanMPCMAT)));
data = loadCleanMPCData(scenarioId, string(projectRoot));

oldRng = rng;
cleanup = onCleanup(@() rng(oldRng)); %#ok<NASGU>
rng(randomSeed, 'twister');
sampledCleanSnapshotRow = randi(data.numSnapshots, numRealizations, 1);

sourceDistance_m = data.snapshotDistance_m(sampledCleanSnapshotRow);
sourceAlpha = data.alpha(sampledCleanSnapshotRow, :);
sourceTau_s = data.tau_s(sampledCleanSnapshotRow, :);
sourceNu_Hz = data.nu_Hz(sampledCleanSnapshotRow, :);

sourceGain = effectiveLargeScaleGain(scenarioParameter.largeScale, sourceDistance_m);
targetGain = effectiveLargeScaleGain(scenarioParameter.largeScale, targetDistance_m);
amplitudeScaleFactor = sqrt(targetGain ./ sourceGain);
powerScaleFactor = targetGain ./ sourceGain;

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
channel.scenarioId = scenarioId;
channel.realizationIndex = (1:numRealizations).';
channel.cleanSnapshotRow = sampledCleanSnapshotRow;
channel.originalSnapshotIndex = data.snapshotIndex(sampledCleanSnapshotRow);
channel.sourceDistance_m = sourceDistance_m;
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
generationInfo.distanceRange_m = scenarioParameter.distanceRange_m;
generationInfo.numRealizations = numRealizations;
generationInfo.randomSeed = randomSeed;
generationInfo.mpcPerRealization = N;
generationInfo.sampledSnapshotRule = "uniform with replacement over complete clean Snapshots";
generationInfo.alphaScalingRule = "alpha_scaled=alpha_original*sqrt(G_LS(target)/G_LS(source))";
generationInfo.largeScaleGainAppliedOnce = true;
generationInfo.shadowFadingAdded = false;
generationInfo.randomPhaseAdded = false;
generationInfo.independentMPCSampling = false;
generationInfo.scenarioParametersMixed = false;
generationInfo.localTimeUnit = "s";
generationInfo.frequencyOffsetUnit = "Hz";
generationInfo.delayUnit = "s";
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

function results = phase5_3_main(projectRoot)
%PHASE5_3_MAIN Validate and demonstrate the empirical snapshot bootstrap model.
%
% This stage deliberately samples complete clean Snapshots with replacement.
% It does not independently sample or recombine MPC parameters.

if nargin < 1 || strlength(string(projectRoot)) == 0
    thisFile = mfilename('fullpath');
    projectRoot = fileparts(fileparts(thisFile));
end
projectRoot = char(projectRoot);
modelRoot = fullfile(projectRoot, 'model');
addpath(modelRoot);

figureRoot = fullfile(projectRoot, 'phase5_3', 'figures');
resultRoot = fullfile(projectRoot, 'phase5_3', 'results');
if ~isfolder(figureRoot), mkdir(figureRoot); end
if ~isfolder(resultRoot), mkdir(resultRoot); end

parameters = channelModelParameters(projectRoot);
phase41 = load(fullfile(projectRoot, 'data', 'processed', ...
    'phase4_1_pdp_doppler.mat'), 'allSnapshotTable');
phase42 = load(fullfile(projectRoot, 'data', 'processed', ...
    'phase4_2_envelope_distributions.mat'), ...
    'allSnapshotTable', 'allFitSummary');

scenarioIds = ["Scenario I", "Scenario II"];
numRealizations = 1000;
statsData = cell(1, numel(scenarioIds));
validationRows = cell(1, numel(scenarioIds));

for k = 1:numel(scenarioIds)
    scenarioId = scenarioIds(k);
    data = loadCleanMPCData(scenarioId, projectRoot);
    scenarioParameters = parameters.scenarios(k);
    targetDistance_m = median(data.snapshotDistance_m);
    seed = 20261210 + k;

    request = struct();
    request.targetDistance_m = targetDistance_m;
    request.numRealizations = numRealizations;
    request.localTime_s = 0;
    request.frequencyOffset_Hz = 0;
    request.randomSeed = seed;

    [generated, generationInfo] = generateStatisticalChannel( ...
        parameters, scenarioId, request);
    [generatedAgain, ~] = generateStatisticalChannel(parameters, scenarioId, request);

    sameSeedSampleError = max(abs(generated.cleanSnapshotRow - ...
        generatedAgain.cleanSnapshotRow));
    sameSeedResponseError = max(abs(generated.frequencyResponse(:) - ...
        generatedAgain.frequencyResponse(:)));

    sameDistanceRequest = request;
    sameDistanceRequest.numRealizations = 1;
    sameDistanceRequest.targetDistance_m = generated.sourceDistance_m(1);
    sameDistanceRequest.randomSeed = seed;
    [sameDistanceGenerated, ~] = generateStatisticalChannel( ...
        parameters, scenarioId, sameDistanceRequest);
    [directChannel, ~] = reconstructChannel( ...
        data, generated.cleanSnapshotRow(1), 0, 0);
    sameDistanceError = abs(sameDistanceGenerated.frequencyResponse(1,1,1) - ...
        directChannel.frequencyResponse(1,1));

    distancePair = quantile(data.snapshotDistance_m, [0.25, 0.75]);
    scaleRequest = request;
    scaleRequest.numRealizations = 32;
    scaleRequest.randomSeed = seed + 100;
    scaleRequest.targetDistance_m = distancePair(1);
    [scale1, ~] = generateStatisticalChannel(parameters, scenarioId, scaleRequest);
    scaleRequest.targetDistance_m = distancePair(2);
    [scale2, ~] = generateStatisticalChannel(parameters, scenarioId, scaleRequest);
    expectedPowerRatio = effectiveGain(scenarioParameters.largeScale, distancePair(2)) / ...
        effectiveGain(scenarioParameters.largeScale, distancePair(1));
    observedPowerRatio = scale2.power_linear(:) ./ scale1.power_linear(:);
    finiteRatio = isfinite(observedPowerRatio) & observedPowerRatio > 0;
    scaleRatioError = max(abs(observedPowerRatio(finiteRatio) - expectedPowerRatio));

    phase41Rows = selectScenario(phase41.allSnapshotTable, scenarioId);
    phase42Rows = selectScenario(phase42.allSnapshotTable, scenarioId);
    originalMetrics = lookupSnapshotMetrics(phase41Rows, phase41Rows.SnapshotIndex);
    generatedMetrics = lookupSnapshotMetrics(phase41Rows, generated.originalSnapshotIndex);
    originalEnvelope = phase42Rows.NormalizedEnvelope_r;
    generatedEnvelope = reshape(generated.envelope, [], 1) ./ ...
        sqrt(generated.targetLargeScaleGain_linear(1));
    ricianFit = selectDistribution(phase42.allFitSummary, scenarioId, "Rician");

    stats = struct();
    stats.scenarioId = scenarioId;
    stats.height_m = scenarioParameters.flightHeight_m;
    stats.targetDistance_m = targetDistance_m;
    stats.numOriginalSnapshots = data.numSnapshots;
    stats.numGeneratedRealizations = numRealizations;
    stats.randomSeed = seed;
    stats.generated = generated;
    stats.generationInfo = generationInfo;
    stats.originalEnvelope = originalEnvelope;
    stats.generatedEnvelope = generatedEnvelope;
    stats.ricianFit = ricianFit;
    stats.originalRMSDelaySpread_us = originalMetrics.RMSDelaySpread_us;
    stats.generatedRMSDelaySpread_us = generatedMetrics.RMSDelaySpread_us;
    stats.originalMeanDoppler_Hz = originalMetrics.MeanDoppler_Hz;
    stats.generatedMeanDoppler_Hz = generatedMetrics.MeanDoppler_Hz;
    stats.originalDopplerSpread_Hz = originalMetrics.DopplerSpread_Hz;
    stats.generatedDopplerSpread_Hz = generatedMetrics.DopplerSpread_Hz;
    statsData{k} = stats;

    validationRows{k} = {scenarioId, data.numSnapshots, data.numMPC, ...
        targetDistance_m, sameSeedSampleError, sameSeedResponseError, ...
        sameDistanceError, scaleRatioError, expectedPowerRatio, ...
        logical(generationInfo.largeScaleGainAppliedOnce), ...
        logical(generationInfo.shadowFadingAdded), ...
        logical(generationInfo.randomPhaseAdded), ...
        logical(generationInfo.independentMPCSampling)};
end

validationTable = cell2table(vertcat(validationRows{:}), ...
    'VariableNames', {'Scenario','CleanSnapshots','MPCPerSnapshot', ...
    'TargetDistance_m','SameSeedSampleMaxError','SameSeedResponseMaxError', ...
    'SameDistanceResponseMaxError','LargeScalePowerRatioMaxError', ...
    'ExpectedLargeScalePowerRatio','LargeScaleAppliedOnce', ...
    'ShadowFadingAdded','RandomPhaseAdded','IndependentMPCSampling'});
validationTable.Scenario = string(validationTable.Scenario);
summaryTable = makeSummaryRows(statsData);

writetable(validationTable, fullfile(resultRoot, ...
    'phase5_3_generation_validation.csv'));
writetable(summaryTable, fullfile(resultRoot, ...
    'phase5_3_summary_statistics.csv'));
save(fullfile(resultRoot, 'phase5_3_1000_realizations.mat'), ...
    'statsData', 'validationTable', 'summaryTable', '-v7.3');

makeEnvelopeCDFFigure(statsData, figureRoot);
makeDistributionFigure(statsData, figureRoot, ...
    'RMS Delay Spread (microseconds)', 'originalRMSDelaySpread_us', ...
    'generatedRMSDelaySpread_us', 'phase5_3_rms_delay_spread_distribution');
makeDistributionFigure(statsData, figureRoot, ...
    'Doppler Spread (Hz)', 'originalDopplerSpread_Hz', ...
    'generatedDopplerSpread_Hz', 'phase5_3_doppler_spread_distribution');
makeRandomEnvelopeFigure(parameters, projectRoot, figureRoot);

validation = struct();
validation.sameSeedPassed = all(validationTable.SameSeedSampleMaxError < 1e-12) && ...
    all(validationTable.SameSeedResponseMaxError < 1e-12);
validation.sameDistancePassed = all(validationTable.SameDistanceResponseMaxError < 1e-12);
validation.largeScaleScalingPassed = all(validationTable.LargeScalePowerRatioMaxError < 1e-12);
validation.completeSnapshotPassed = all(validationTable.MPCPerSnapshot == 15) && ...
    all(cellfun(@(s) size(s.generated.alpha,2) == 15, statsData));
validation.noShadowFading = all(~validationTable.ShadowFadingAdded);
validation.noRandomPhase = all(~validationTable.RandomPhaseAdded);
validation.independentMPCSampling = any(validationTable.IndependentMPCSampling);
validation.allFinite = all(cellfun(@(s) all(isfinite(s.generated.frequencyResponse(:))), statsData));
validation.allScenarioCountsCorrect = all(validationTable.CleanSnapshots == [83;57]);
validation.allMPCCountsCorrect = all(validationTable.MPCPerSnapshot == 15);
validation.ok = validation.sameSeedPassed && validation.sameDistancePassed && ...
    validation.largeScaleScalingPassed && validation.completeSnapshotPassed && ...
    validation.noShadowFading && validation.noRandomPhase && ...
    ~validation.independentMPCSampling && validation.allFinite && ...
    validation.allScenarioCountsCorrect && validation.allMPCCountsCorrect;
save(fullfile(resultRoot, 'phase5_3_validation.mat'), 'validation');

results = struct('parameters', parameters, 'statsData', {statsData}, ...
    'validationTable', validationTable, 'summaryTable', summaryTable, ...
    'validation', validation, 'outputRoot', resultRoot);
disp(validationTable);
disp(validation);
fprintf('Phase 5.3 outputs written to: %s\n', resultRoot);
end

function T = selectScenario(T, scenarioId)
T = T(string(T.Scenario) == string(scenarioId), :);
end

function row = selectDistribution(T, scenarioId, distribution)
mask = string(T.Scenario) == string(scenarioId) & ...
    string(T.Distribution) == string(distribution);
row = T(find(mask, 1, 'first'), :);
end

function metrics = lookupSnapshotMetrics(T, snapshotIndices)
[isFound, loc] = ismember(snapshotIndices, T.SnapshotIndex);
assert(all(isFound), 'A generated Snapshot index was not found in Phase 4.1 results.');
metrics.RMSDelaySpread_us = T.RMSDelaySpread_us(loc);
metrics.MeanDoppler_Hz = T.PowerWeightedMeanDoppler_Hz(loc);
metrics.DopplerSpread_Hz = T.PowerWeightedDopplerSpread_Hz(loc);
end

function gain = effectiveGain(model, distance_m)
loss_dB = model.interceptEffectiveLoss_dB + ...
    model.slope_dB_per_decade .* log10(distance_m ./ model.referenceDistance_m);
gain = 10.^(-loss_dB ./ 10);
end

function summaryTable = makeSummaryRows(statsData)
rows = cell(4*numel(statsData), 10);
rowIndex = 0;
for k = 1:numel(statsData)
    s = statsData{k};
    values = {
        'Normalized envelope', s.originalEnvelope, s.generatedEnvelope, 'linear amplitude', ...
        'Snapshot-level values; generated values are bootstrap draws', 'Phase 4.2 + Phase 5.3';
        'RMS delay spread', s.originalRMSDelaySpread_us, s.generatedRMSDelaySpread_us, 'microseconds', ...
        'Snapshot-level values; complete Snapshot reused', 'Phase 4.1 + Phase 5.3';
        'Mean Doppler', s.originalMeanDoppler_Hz, s.generatedMeanDoppler_Hz, 'Hz', ...
        'Power-weighted Snapshot metric; complete Snapshot reused', 'Phase 4.1 + Phase 5.3';
        'Doppler spread', s.originalDopplerSpread_Hz, s.generatedDopplerSpread_Hz, 'Hz', ...
        'Power-weighted Snapshot metric; complete Snapshot reused', 'Phase 4.1 + Phase 5.3'};
    for m = 1:4
        rowIndex = rowIndex + 1;
        original = values{m,2};
        generated = values{m,3};
        rows(rowIndex,:) = {s.scenarioId, values{m,1}, median(original), ...
            iqr(original), median(generated), iqr(generated), ...
            numel(original), numel(generated), values{m,4}, values{m,5}};
    end
end
summaryTable = cell2table(rows, 'VariableNames', ...
    {'Scenario','Metric','OriginalMedian','OriginalIQR','GeneratedMedian', ...
    'GeneratedIQR','OriginalCount','GeneratedCount','Unit','Definition'});
summaryTable.Scenario = string(summaryTable.Scenario);
summaryTable.Metric = string(summaryTable.Metric);
summaryTable.Unit = string(summaryTable.Unit);
summaryTable.Definition = string(summaryTable.Definition);
end

function makeEnvelopeCDFFigure(statsData, figureRoot)
fig = figure('Visible','off','Color','w','Position',[100 100 1200 520]);
for k = 1:numel(statsData)
    s = statsData{k};
    subplot(1,2,k); hold on;
    [x1,y1] = empiricalCDF(s.originalEnvelope);
    [x2,y2] = empiricalCDF(s.generatedEnvelope);
    plot(x1,y1,'k-','LineWidth',1.6,'DisplayName','Original clean data');
    plot(x2,y2,'b--','LineWidth',1.4,'DisplayName','1000 bootstrap realizations');
    if all(ismember({'RicianSigma','RicianS'}, s.ricianFit.Properties.VariableNames))
        sigma = s.ricianFit.RicianSigma(1);
        noncentrality = s.ricianFit.RicianS(1);
        envelopeGrid = linspace(0,max([x1;x2])*1.05,400).';
        plot(envelopeGrid, ricianCDF(envelopeGrid,sigma,noncentrality), ...
            'r-.','LineWidth',1.2,'DisplayName','Phase 4.2 Rician reference');
    end
    grid on; xlabel('Normalized envelope r'); ylabel('Empirical CDF');
    title(sprintf('%s (h = %g m)', s.scenarioId, s.height_m));
    legend('Location','southeast'); ylim([0 1]);
end
exportgraphics(fig, fullfile(figureRoot, 'phase5_3_normalized_envelope_cdf.png'), 'Resolution',180);
savefig(fig, fullfile(figureRoot, 'phase5_3_normalized_envelope_cdf.fig'));
close(fig);
end

function makeDistributionFigure(statsData, figureRoot, xLabel, originalField, generatedField, fileStem)
fig = figure('Visible','off','Color','w','Position',[100 100 1200 520]);
for k = 1:numel(statsData)
    s = statsData{k};
    subplot(1,2,k); hold on;
    original = s.(originalField);
    generated = s.(generatedField);
    allValues = [original(:); generated(:)];
    edges = linspace(min(allValues), max(allValues), 20);
    if edges(1) == edges(end), edges = edges(1) + (-0.5:0.5); end
    histogram(original, edges, 'Normalization','probability', ...
        'FaceColor',[0.2 0.2 0.2], 'FaceAlpha',0.35, 'DisplayName','Original clean data');
    histogram(generated, edges, 'Normalization','probability', ...
        'FaceColor',[0.1 0.4 0.8], 'FaceAlpha',0.35, 'DisplayName','1000 bootstrap realizations');
    grid on; xlabel(xLabel); ylabel('Probability per bin');
    title(sprintf('%s (h = %g m)', s.scenarioId, s.height_m));
    legend('Location','best');
end
exportgraphics(fig, fullfile(figureRoot, [fileStem '.png']), 'Resolution',180);
savefig(fig, fullfile(figureRoot, [fileStem '.fig']));
close(fig);
end

function makeRandomEnvelopeFigure(parameters, projectRoot, figureRoot)
fig = figure('Visible','off','Color','w','Position',[100 100 1200 700]);
scenarioIds = ["Scenario I", "Scenario II"];
for k = 1:numel(scenarioIds)
    scenarioParameter = parameters.scenarios(k);
    request = struct('targetDistance_m', median(scenarioParameter.distanceRange_m), ...
        'numRealizations', 4, ...
        'localTime_s', linspace(-0.02,0.02,401), ...
        'frequencyOffset_Hz', 0, 'randomSeed', 20261250 + k);
    [generated, ~] = generateStatisticalChannel(parameters, scenarioIds(k), request);
    subplot(2,1,k); hold on;
    for r = 1:request.numRealizations
        plot(generated.localTime_s*1e3, squeeze(generated.envelope(r,:,1)), ...
            'LineWidth',1.1, 'DisplayName', sprintf('Realization %d', r));
    end
    grid on; xlabel('Local time u (ms)'); ylabel('|H(u,0)|');
    title(sprintf('%s: generated envelope examples', scenarioIds(k)));
    legend('Location','best');
end
exportgraphics(fig, fullfile(figureRoot, ...
    'phase5_3_random_realization_local_time_envelopes.png'), 'Resolution',180);
savefig(fig, fullfile(figureRoot, ...
    'phase5_3_random_realization_local_time_envelopes.fig'));
close(fig);
end

function [x,y] = empiricalCDF(values)
values = sort(values(isfinite(values)));
x = values(:);
y = (1:numel(x)).' ./ numel(x);
end

function cdf = ricianCDF(x, sigma, noncentrality)
x = double(x(:));
upper = max([x; 1]);
 integrationGrid = linspace(0, upper, 20001).';
 z = integrationGrid .* noncentrality ./ sigma.^2;
 pdf = integrationGrid ./ sigma.^2 .* exp(-(integrationGrid.^2 + noncentrality.^2) ./ (2*sigma.^2)) .* besseli(0,z);
 cumulative = cumtrapz(integrationGrid, pdf);
cumulative = cumulative ./ cumulative(end);
cdf = interp1(integrationGrid, cumulative, x, 'linear', 'extrap');
cdf = min(max(cdf,0),1);
end

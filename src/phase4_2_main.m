function phase4_2_main()
%PHASE4_2_MAIN Reconstruct Snapshot narrowband envelopes and fit fading laws.
%
% H_i = sum_l alpha_i,l at local reference time u=0 and baseband frequency
% offset f=0. Each Snapshot contributes exactly one complex sample. The
% Phase 3 power model is used only for relative normalization.

srcRoot = fileparts(mfilename('fullpath'));
projectRoot = fileparts(srcRoot);
processedRoot = fullfile(projectRoot, 'data', 'processed');
tableRoot = fullfile(projectRoot, 'results', 'tables');
figureRoot = fullfile(projectRoot, 'results', 'figures', 'phase4_2');
if ~isfolder(tableRoot)
    mkdir(tableRoot);
end
if ~isfolder(figureRoot)
    mkdir(figureRoot);
end
addpath(srcRoot);

bootstrapReplicates = 300;
randomSeed = 20261211;
[cleanTable, cleanMPCData, phase2Metadata] = loadPhase2CleanDataset(projectRoot);
phase3 = load(fullfile(processedRoot, 'phase3_all_large_scale.mat'), 'models');

configs = struct( ...
    'scenario', {"Scenario I", "Scenario II"}, ...
    'height_m', {25, 90});

snapshotTables = cell(numel(configs), 1);
fitSummaries = cell(numel(configs), 1);
fitResults = cell(numel(configs), 1);
validationRows = cell(numel(configs), 1);
scenarioResults = cell(numel(configs), 1);

for k = 1:numel(configs)
    mask = string(cleanTable.Scenario) == configs(k).scenario;
    featureTable = cleanTable(mask, :);
    data = cleanMPCData{k};
    model = phase3.models{k};
    [snapshotTable, normalizedEnvelope, validation] = ...
        reconstructSnapshotEnvelopes(data, featureTable, model, configs(k));
    [fitSummary, fitResult] = fitEnvelopeDistributions(...
        normalizedEnvelope, configs(k).scenario, bootstrapReplicates, randomSeed + k);
    validation.DistributionFitsFinite = all(isfinite(fitSummary.AIC)) && ...
        all(isfinite(fitSummary.BIC)) && all(fitSummary.FitConverged);
    validation.AllBootstrapPValuesValid = all(fitSummary.KSParametricBootstrapPValue >= 0 & ...
        fitSummary.KSParametricBootstrapPValue <= 1);
    validation.ValidationPassed = validation.ValidationPassed && ...
        validation.DistributionFitsFinite && validation.AllBootstrapPValuesValid;
    if ~validation.ValidationPassed
        error('phase4_2_main:ValidationFailed', '%s validation failed.', configs(k).scenario);
    end

    stem = lower(strrep(configs(k).scenario, ' ', '_')) + "__" + ...
        string(configs(k).height_m) + "_m";
    perScenarioFile = fullfile(processedRoot, 'phase4_2_' + stem + '.mat');
    save(perScenarioFile, 'snapshotTable', 'fitSummary', 'fitResult', ...
        'model', 'validation', 'bootstrapReplicates', 'randomSeed', ...
        'phase2Metadata', '-v7');

    makeScenarioFigures(snapshotTable, normalizedEnvelope, fitResult, ...
        configs(k).scenario, figureRoot, stem);

    snapshotTables{k} = snapshotTable;
    fitSummaries{k} = fitSummary;
    fitResults{k} = fitResult;
    validationRows{k} = validation;
    scenarioResults{k} = struct('scenario', configs(k).scenario, ...
        'height_m', configs(k).height_m, 'snapshotTable', snapshotTable, ...
        'fitSummary', fitSummary, 'fitResult', {fitResult}, ...
        'validation', validation, 'outputFile', perScenarioFile);

    fprintf('%s - %g m: %d samples, validation=%d\n', ...
        configs(k).scenario, configs(k).height_m, height(snapshotTable), ...
        validation.ValidationPassed);
    disp(fitSummary(:, {'Distribution', 'AIC', 'BIC', ...
        'KSStatistic', 'KSParametricBootstrapPValue', 'RicianK'}));
end

allSnapshotTable = vertcat(snapshotTables{:});
allFitSummary = vertcat(fitSummaries{:});
allValidationTable = vertcat(validationRows{:});
combinedFile = fullfile(processedRoot, 'phase4_2_envelope_distributions.mat');
save(combinedFile, 'allSnapshotTable', 'allFitSummary', 'allValidationTable', ...
    'scenarioResults', 'bootstrapReplicates', 'randomSeed', 'phase2Metadata', '-v7');

writetable(allSnapshotTable, fullfile(tableRoot, 'phase4_2_snapshot_channel_envelopes.csv'));
writetable(allFitSummary, fullfile(tableRoot, 'phase4_2_distribution_fit_summary.csv'));
writetable(allValidationTable, fullfile(tableRoot, 'phase4_2_validation_summary.csv'));
makeComparisonFigure(allSnapshotTable, fitSummaries, figureRoot);

fprintf('Phase 4.2 complete: %d clean Snapshot envelope samples.\n', ...
    height(allSnapshotTable));
fprintf('Combined file: %s\n', combinedFile);
end

function [snapshotTable, normalizedEnvelope, validation] = ...
    reconstructSnapshotEnvelopes(data, featureTable, model, config)
if data.numSnapshots ~= height(featureTable) || data.numMPC ~= 15
    error('phase4_2_main:InputSizeMismatch', ...
        '%s clean data does not have expected Snapshot/MPC dimensions.', config.scenario);
end
if any(~logical(featureTable.IncludedInCleanDataset)) || ...
        any(logical(featureTable.PotentialOutlier))
    error('phase4_2_main:NonCleanInput', ...
        '%s contains a non-clean row.', config.scenario);
end
if any(data.originalSnapshotIndex(:) ~= featureTable.SnapshotIndex(:))
    error('phase4_2_main:SnapshotAlignment', ...
        '%s MPC rows and feature rows are not aligned.', config.scenario);
end

n = data.numSnapshots;
H = sum(data.alpha, 2);
envelope = abs(H);
narrowbandPower = envelope.^2;
d = featureTable.Distance_m;
P_LS_effectiveLoss_dB = model.interceptEffectiveLoss_dB + ...
    model.slope_dB_per_decade .* log10(d ./ model.referenceDistance_m);
P_LS_power_dB = -P_LS_effectiveLoss_dB;
P_LS_linear = 10 .^ (P_LS_power_dB / 10);
normalizedEnvelope = envelope ./ sqrt(P_LS_linear);
normalizedPower = normalizedEnvelope.^2;

H_loop = zeros(n, 1);
for i = 1:n
    H_loop(i) = sum(data.alpha(i, :));
end

snapshotTable = table( ...
    repmat(config.scenario, n, 1), repmat(config.height_m, n, 1), ...
    featureTable.SnapshotIndex, featureTable.Distance_m, featureTable.Time_s, ...
    real(H), imag(H), envelope, narrowbandPower, ...
    P_LS_effectiveLoss_dB, P_LS_power_dB, P_LS_linear, ...
    normalizedEnvelope, normalizedPower, ...
    repmat("measured_alpha_coherent_sum_at_u0_f0", n, 1), ...
    repmat("phase3_relative_power_model_normalization", n, 1), ...
    'VariableNames', {'Scenario', 'FlightHeight_m', 'SnapshotIndex', ...
    'Distance_m', 'Time_s', 'H_Real', 'H_Imag', 'RawEnvelope_R', ...
    'RawNarrowbandPower_linear', 'Phase3_LS_EffectiveLoss_dB', ...
    'Phase3_LS_Power_dB', 'Phase3_LS_Power_linear', ...
    'NormalizedEnvelope_r', ...
    'NormalizedNarrowbandPower', 'DataOrigin', 'NormalizationMethod'});

validation = table(config.scenario, config.height_m, n, 15, ...
    all(logical(featureTable.IncludedInCleanDataset)), ...
    ~any(logical(featureTable.PotentialOutlier)), ...
    max(abs(H - H_loop)), max(abs(narrowbandPower - envelope.^2)), ...
    all(isfinite(H)) && all(isfinite(envelope)) && ...
    all(isfinite(narrowbandPower)) && all(isfinite(normalizedEnvelope)), ...
    all(normalizedEnvelope > 0), ...
    false, false, false, ...
    'VariableNames', {'Scenario', 'FlightHeight_m', 'CleanSnapshots', ...
    'MPCPerSnapshot', 'AllRowsClean', 'NoPotentialOutliers', ...
    'MaxCoherentSumFormulaError', 'MaxEnvelopePowerFormulaError', ...
    'AllFinite', 'AllNormalizedEnvelopesPositive', ...
    'DistributionFitsFinite', 'AllBootstrapPValuesValid', ...
    'ValidationPassed'});
validation.ValidationPassed = validation.AllRowsClean && ...
    validation.NoPotentialOutliers && ...
    validation.MaxCoherentSumFormulaError < 1e-12 && ...
    validation.MaxEnvelopePowerFormulaError < 1e-12 && ...
    validation.AllFinite && validation.AllNormalizedEnvelopesPositive;
end

function makeScenarioFigures(snapshotTable, x, fitResults, scenario, figureRoot, stem)
[d, order] = sort(snapshotTable.Distance_m);
fig = figure('Visible', 'off', 'Color', 'w');
plot(d, snapshotTable.RawEnvelope_R(order), 'o-', 'LineWidth', 1.1, 'MarkerSize', 4);
grid on;
xlabel('Horizontal distance d (m)');
ylabel('Raw coherent envelope |H_i|');
title(scenario + ' - raw narrowband envelope at u=0, f=0');
outputStem = fullfile(figureRoot, stem + '_raw_envelope_vs_distance');
exportgraphics(fig, string(outputStem) + '.png', 'Resolution', 200);
savefig(fig, string(outputStem) + '.fig');
close(fig);

makeDistributionFigure(x, fitResults, scenario, figureRoot, stem, false);
makeDistributionFigure(x, fitResults, scenario, figureRoot, stem, true);
end

function makeDistributionFigure(x, fitResults, scenario, figureRoot, stem, isCDF)
x = sort(x(:));
if isCDF
    fig = figure('Visible', 'off', 'Color', 'w');
    plot(x, (1:numel(x)) / numel(x), 'ko', 'MarkerSize', 4, ...
        'DisplayName', 'Empirical CDF');
    hold on;
    grid on;
    xlabel('Normalized envelope r');
    ylabel('CDF');
    title(scenario + ' - normalized envelope CDF');
    legendEntries = strings(1, numel(fitResults) + 1);
    legendEntries(1) = "Empirical CDF";
    xx = linspace(0, max(x) * 1.05, 400).';
    for k = 1:numel(fitResults)
        plot(xx, fitResults{k}.cdfFunction(xx), 'LineWidth', 1.4, ...
            'DisplayName', fitResults{k}.Distribution);
        legendEntries(k + 1) = fitResults{k}.Distribution;
    end
    legend('Location', 'best');
    outputStem = fullfile(figureRoot, stem + '_normalized_envelope_cdf');
else
    fig = figure('Visible', 'off', 'Color', 'w');
    histogram(x, 'Normalization', 'pdf', 'NumBins', max(8, round(sqrt(numel(x)))), ...
        'DisplayName', 'Empirical PDF');
    hold on;
    grid on;
    xlabel('Normalized envelope r');
    ylabel('Probability density');
    title(scenario + ' - normalized envelope PDF comparison');
    xx = linspace(0, max(x) * 1.05, 400).';
    for k = 1:numel(fitResults)
        plot(xx, fitResults{k}.pdfFunction(xx), 'LineWidth', 1.4, ...
            'DisplayName', fitResults{k}.Distribution);
    end
    legend('Location', 'best');
    outputStem = fullfile(figureRoot, stem + '_normalized_envelope_pdf');
end
exportgraphics(fig, string(outputStem) + '.png', 'Resolution', 200);
savefig(fig, string(outputStem) + '.fig');
close(fig);
end

function makeComparisonFigure(snapshotTable, fitSummaries, figureRoot)
fig = figure('Visible', 'off', 'Color', 'w');
scenarios = ["Scenario I", "Scenario II"];
for k = 1:2
    subplot(2, 1, k);
    mask = string(snapshotTable.Scenario) == scenarios(k);
    T = snapshotTable(mask, :);
    histogram(T.NormalizedEnvelope_r, 'Normalization', 'pdf', ...
        'NumBins', max(8, round(sqrt(height(T)))), 'DisplayName', 'Empirical PDF');
    grid on;
    xlabel('Normalized envelope r');
    ylabel('Density');
    title(scenarios(k) + ' - normalized envelope comparison');
    legend('Location', 'best');
end
outputStem = fullfile(figureRoot, 'scenario_comparison_normalized_envelope');
exportgraphics(fig, string(outputStem) + '.png', 'Resolution', 200);
savefig(fig, string(outputStem) + '.fig');
close(fig);
end

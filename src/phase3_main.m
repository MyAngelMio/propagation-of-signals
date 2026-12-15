function phase3_main()
%PHASE3_MAIN Run Phase 3 large-scale propagation analysis.
%
% The approved Phase 2 clean dataset is the only model input. The complete
% and excluded Phase 2 datasets remain available for audit, but are not used
% in this normal-state large-scale fit.

srcRoot = fileparts(mfilename('fullpath'));
projectRoot = fileparts(srcRoot);
addpath(srcRoot);

processedRoot = fullfile(projectRoot, 'data', 'processed');
tableRoot = fullfile(projectRoot, 'results', 'tables');
figureRoot = fullfile(projectRoot, 'results', 'figures', 'phase3');
if ~isfolder(tableRoot)
    mkdir(tableRoot);
end
if ~isfolder(figureRoot)
    mkdir(figureRoot);
end

referenceDistance_m = 1;
[cleanTable, cleanMPCData, phase2Metadata] = loadPhase2CleanDataset(projectRoot);

configs = struct( ...
    'scenario', {"Scenario I", "Scenario II"}, ...
    'height_m', {25, 90});

models = cell(numel(configs), 1);
resultTables = cell(numel(configs), 1);
validationRows = cell(numel(configs), 1);
modelRows = cell(numel(configs), 1);

for k = 1:numel(configs)
    scenarioMask = string(cleanTable.Scenario) == configs(k).scenario;
    scenarioTable = cleanTable(scenarioMask, :);
    if isempty(scenarioTable)
        error('phase3_main:MissingScenario', '%s is absent from the clean dataset.', ...
            configs(k).scenario);
    end

    [model, resultTable] = fitLogDistanceModel(scenarioTable, referenceDistance_m);
    validation = validateLargeScaleModel(resultTable, model);
    if ~validation.ok
        error('phase3_main:ValidationFailed', '%s validation failed: %s', ...
            configs(k).scenario, strjoin(validation.errors, ' | '));
    end

    models{k} = model;
    resultTables{k} = resultTable;
    validationRows{k} = makeValidationRow(configs(k), model, validation, cleanMPCData, k);
    modelRows{k} = makeModelSummaryRow(model);

    stem = lower(strrep(configs(k).scenario, ' ', '_')) + "__" + ...
        string(configs(k).height_m) + "_m";
    perScenarioFile = fullfile(processedRoot, 'phase3_large_scale_' + stem + '.mat');
    save(perScenarioFile, 'model', 'resultTable', 'validation', ...
        'referenceDistance_m', 'phase2Metadata', '-v7');

    makeLargeScaleFitFigure(resultTable, model, figureRoot, stem);
    makeResidualHistogram(resultTable, model, figureRoot, stem);

    fprintf('%s - %g m: n=%.6f, RMSE=%.6f dB, shadow proxy std=%.6f dB, R^2=%.6f, validation=%d\n', ...
        configs(k).scenario, configs(k).height_m, model.pathLossExponent_n, ...
        model.rmse_dB, model.shadowFadingProxyStd_dB, model.rSquared, validation.ok);
end

allResultTable = vertcat(resultTables{:});
modelSummary = vertcat(modelRows{:});
validationSummary = vertcat(validationRows{:});

allModelFile = fullfile(processedRoot, 'phase3_all_large_scale.mat');
save(allModelFile, 'allResultTable', 'models', 'modelSummary', ...
    'validationSummary', 'referenceDistance_m', 'phase2Metadata', '-v7');

writetable(allResultTable, fullfile(tableRoot, 'phase3_snapshot_large_scale_features.csv'));
writetable(modelSummary, fullfile(tableRoot, 'phase3_large_scale_model_summary.csv'));
writetable(validationSummary, fullfile(tableRoot, 'phase3_validation_summary.csv'));
makeScenarioComparisonFigure(models, allResultTable, figureRoot);

fprintf('Phase 3 clean input: %d snapshots (%d Scenario I, %d Scenario II).\n', ...
    height(cleanTable), height(resultTables{1}), height(resultTables{2}));
fprintf('Phase 3 complete. Combined file: %s\n', allModelFile);
end

function row = makeModelSummaryRow(model)
row = table(model.Scenario, model.FlightHeight_m, model.referenceDistance_m, ...
    model.numSnapshots, model.distanceRange_m(1), model.distanceRange_m(2), ...
    model.interceptEffectiveLoss_dB, model.slope_dB_per_decade, ...
    model.pathLossExponent_n, model.rmse_dB, model.mae_dB, ...
    model.shadowFadingProxyStd_dB, model.rSquared, model.meanResidual_dB, ...
    model.maxAbsResidual_dB, model.calibrationStatus, ...
    'VariableNames', {'Scenario', 'FlightHeight_m', 'ReferenceDistance_m', ...
    'NumSnapshots', 'DistanceMin_m', 'DistanceMax_m', ...
    'InterceptEffectiveLoss_dB', 'Slope_dBPerDecade', 'PathLossExponent_n', ...
    'RMSE_dB', 'MAE_dB', 'ShadowFadingProxyStd_dB', 'R2', ...
    'MeanResidual_dB', 'MaxAbsResidual_dB', 'CalibrationStatus'});
end

function row = makeValidationRow(config, model, validation, cleanMPCData, scenarioIndex)
mpcSnapshotCount = cleanMPCData{scenarioIndex}.numSnapshots;
mpcPerSnapshot = cleanMPCData{scenarioIndex}.numMPC;
row = table(config.scenario, config.height_m, model.numSnapshots, ...
    mpcSnapshotCount, mpcPerSnapshot, validation.allRowsIncluded, ...
    validation.noPotentialOutliers, validation.allFinite, ...
    validation.maxPowerTransformError_dB, ...
    validation.maxResidualReconstructionError_dB, validation.ok, ...
    'VariableNames', {'Scenario', 'FlightHeight_m', 'FeatureRows', ...
    'CleanMPCSnapshots', 'MPCPerSnapshot', 'AllRowsClean', ...
    'NoPotentialOutliers', 'AllFinite', 'MaxPowerTransformError_dB', ...
    'MaxResidualReconstructionError_dB', 'ValidationPassed'});
end

function makeLargeScaleFitFigure(T, model, figureRoot, stem)
[distance, order] = sort(double(T.Distance_m));
powerDb = double(T.TotalMultipathPower_dB(order));
residual = double(T.ShadowFadingProxyResidual_dB(order));

lineDistance = linspace(min(distance), max(distance), 200).';
lineEffectiveLoss = model.interceptEffectiveLoss_dB + ...
    model.slope_dB_per_decade .* log10(lineDistance ./ model.referenceDistance_m);
linePower = -lineEffectiveLoss;

fig = figure('Visible', 'off', 'Color', 'w');
tiledlayout(2, 1, 'TileSpacing', 'compact');

nexttile;
plot(distance, powerDb, 'o', 'MarkerSize', 4, 'DisplayName', 'Clean snapshots');
hold on;
plot(lineDistance, linePower, '-', 'LineWidth', 1.5, 'DisplayName', 'Log-distance fit');
grid on;
xlabel('Horizontal distance d (m)');
ylabel('Total multipath power (dB, relative)');
title(string(T.Scenario(1)) + ' - clean relative power and log-distance fit');
legend('Location', 'best');

nexttile;
plot(distance, residual, 'o-', 'LineWidth', 1.0, 'MarkerSize', 4);
hold on;
yline(0, 'k--');
grid on;
xlabel('Horizontal distance d (m)');
ylabel('Large-scale residual (dB)');
title(sprintf('Shadow-fading proxy residual, std = %.3f dB', model.shadowFadingProxyStd_dB));

outputStem = fullfile(figureRoot, stem + '_large_scale_fit');
exportgraphics(fig, string(outputStem) + '.png', 'Resolution', 200);
savefig(fig, string(outputStem) + '.fig');
close(fig);
end

function makeResidualHistogram(T, model, figureRoot, stem)
residual = double(T.ShadowFadingProxyResidual_dB);
fig = figure('Visible', 'off', 'Color', 'w');
histogram(residual, 'BinMethod', 'fd', 'FaceColor', [0.2, 0.45, 0.75]);
grid on;
xlabel('Large-scale residual (dB)');
ylabel('Snapshot count');
title(string(T.Scenario(1)) + sprintf(' - residual distribution (std = %.3f dB)', ...
    model.shadowFadingProxyStd_dB));
outputStem = fullfile(figureRoot, stem + '_residual_histogram');
exportgraphics(fig, string(outputStem) + '.png', 'Resolution', 200);
savefig(fig, string(outputStem) + '.fig');
close(fig);
end

function makeScenarioComparisonFigure(models, allResultTable, figureRoot)
fig = figure('Visible', 'off', 'Color', 'w');
hold on;
colors = [0.00, 0.45, 0.74; 0.85, 0.33, 0.10];
for k = 1:numel(models)
    model = models{k};
    mask = string(allResultTable.Scenario) == model.Scenario;
    T = allResultTable(mask, :);
    [distance, order] = sort(double(T.Distance_m));
    plot(distance, double(T.TotalMultipathPower_dB(order)), 'o', ...
        'Color', colors(k, :), 'MarkerSize', 4, ...
        'DisplayName', model.Scenario + ' clean snapshots');
    lineDistance = linspace(min(distance), max(distance), 200).';
    lineLoss = model.interceptEffectiveLoss_dB + ...
        model.slope_dB_per_decade .* log10(lineDistance ./ model.referenceDistance_m);
    plot(lineDistance, -lineLoss, '-', 'Color', colors(k, :), ...
        'LineWidth', 1.5, 'DisplayName', model.Scenario + ' fit');
end
grid on;
xlabel('Horizontal distance d (m)');
ylabel('Total multipath power (dB, relative)');
title('Phase 3 - clean relative power and fitted large-scale trends');
legend('Location', 'best');
outputStem = fullfile(figureRoot, 'scenario_comparison_large_scale_fit');
exportgraphics(fig, string(outputStem) + '.png', 'Resolution', 200);
savefig(fig, string(outputStem) + '.fig');
close(fig);
end

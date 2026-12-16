function results = phase2_main(validateOnly)
%PHASE2_MAIN Run Phase 2 and create all, clean, and excluded datasets.
%
% Original MAT files and Phase 1 outputs are never modified. The complete
% feature table is retained, while clean tables and exclusion records are
% generated for downstream statistical modeling.

if nargin==0, validateOnly=false; end
srcRoot = fileparts(mfilename('fullpath'));
projectRoot = fileparts(srcRoot);
processedRoot = fullfile(projectRoot, 'data', 'processed');
figureRoot = fullfile(projectRoot, 'results', 'figures', 'phase2');
comparisonFigureRoot = fullfile(figureRoot, 'all_snapshots_before_exclusion');
tableRoot = fullfile(projectRoot, 'results', 'tables');

if ~isfolder(figureRoot)
    mkdir(figureRoot);
end
if ~isfolder(comparisonFigureRoot)
    mkdir(comparisonFigureRoot);
end
if ~isfolder(tableRoot)
    mkdir(tableRoot);
end

configs = struct( ...
    'scenario', {"Scenario I", "Scenario II"}, ...
    'height_m', {25, 90}, ...
    'phase1File', { ...
    fullfile(processedRoot, 'phase1_scenario_i__25_m.mat'), ...
    fullfile(processedRoot, 'phase1_scenario_ii__90_m.mat')});

scenarioResults = cell(numel(configs), 1);
featureTables = cell(numel(configs), 1);
cleanTables = cell(numel(configs), 1);
excludedTables = cell(numel(configs), 1);
cleanMPCData = cell(numel(configs), 1);
excludedMPCData = cell(numel(configs), 1);
validationRows = cell(numel(configs), 1);
comparisonRows = cell(numel(configs), 1);

for k = 1:numel(configs)
    phase1 = load(configs(k).phase1File, 'data', 'validation');
    features = calculateSnapshotFeatures(phase1.data, ...
        configs(k).scenario, configs(k).height_m);
    features.outlierAssessment = assessSnapshotOutliers(features);
    phase2Validation = validateSnapshotFeatures(phase1.data, features, phase1.validation);
    featureTable = makeSnapshotFeatureTable(features);
    cleanTable = featureTable(featureTable.IncludedInCleanDataset, :);
    excludedTable = featureTable(~featureTable.IncludedInCleanDataset, :);
    cleanMPCData{k} = subsetSnapshotData(phase1.data, featureTable.IncludedInCleanDataset);
    excludedMPCData{k} = subsetSnapshotData(phase1.data, ~featureTable.IncludedInCleanDataset);
    cleanMPCData{k}.scenarioId = configs(k).scenario;
    cleanMPCData{k}.flightHeight_m = configs(k).height_m;
    excludedMPCData{k}.scenarioId = configs(k).scenario;
    excludedMPCData{k}.flightHeight_m = configs(k).height_m;

    scenarioResults{k} = struct( ...
        'scenario', configs(k).scenario, ...
        'flightHeight_m', configs(k).height_m, ...
        'features', features, ...
        'featureTable', featureTable, ...
        'cleanTable', cleanTable, ...
        'excludedTable', excludedTable, ...
        'cleanMPCData', cleanMPCData{k}, ...
        'excludedMPCData', excludedMPCData{k}, ...
        'validation', phase2Validation, ...
        'outputFile', "");
    featureTables{k} = featureTable;
    cleanTables{k} = cleanTable;
    excludedTables{k} = excludedTable;
    validationRows{k} = makeValidationRow(configs(k), features, phase2Validation);
    comparisonRows{k} = makeComparisonRows(configs(k), featureTable, cleanTable);
end

% Fail before publishing either scenario, including figures.
checkPhase2Release(scenarioResults,projectRoot);
if nargout, results=scenarioResults; end
if validateOnly, return; end
for k = 1:numel(configs)
    features = scenarioResults{k}.features;
    phase2Validation = scenarioResults{k}.validation;
    featureTable = featureTables{k};
    cleanTable = cleanTables{k};
    excludedTable = excludedTables{k};
    stem = lower(strrep(configs(k).scenario, ' ', '_')) + ...
        "__" + string(configs(k).height_m) + "_m";
    perScenarioFile = fullfile(processedRoot, "phase2_features_" + stem + ".mat");
    scenarioResults{k}.outputFile = perScenarioFile;
    save(perScenarioFile, 'features', 'featureTable', 'cleanTable', ...
        'excludedTable', 'phase2Validation', '-v7');
    localRows = struct('cleanMPCData',cleanMPCData{k},'excludedMPCData',excludedMPCData{k});
    save(perScenarioFile,'-struct','localRows','-append');

    % Main figures: clean dataset only.
    makeDistancePlots(cleanTable, configs(k).scenario, figureRoot, false);
    makeCDFPlot(cleanTable, configs(k).scenario, figureRoot, false);

    % Audit figures: all Snapshots, with formally excluded points highlighted.
    makeDistancePlots(featureTable, configs(k).scenario, comparisonFigureRoot, true);
    makeCDFPlot(featureTable, configs(k).scenario, comparisonFigureRoot, true);

    fprintf('%s - %g m: %d total, %d clean, %d excluded, validation=%d\n', ...
        configs(k).scenario, configs(k).height_m, height(featureTable), ...
        height(cleanTable), height(excludedTable), phase2Validation.ok);
end

featureTable = vertcat(featureTables{:});
cleanFeatureTable = vertcat(cleanTables{:});
excludedFeatureTable = vertcat(excludedTables{:});
validationSummary = vertcat(validationRows{:});
comparisonSummary = vertcat(comparisonRows{:});

outlierSensitivity = makeOutlierSensitivityTable(scenarioResults);

combinedFile = fullfile(processedRoot, 'phase2_all_features.mat');
save(combinedFile, 'featureTable', 'cleanFeatureTable', ...
    'excludedFeatureTable', 'cleanMPCData', 'excludedMPCData', ...
    'scenarioResults', 'validationSummary', ...
    'comparisonSummary', 'outlierSensitivity', '-v7');

cleanFile = fullfile(processedRoot, 'phase2_clean_features.mat');
cleanDatasetName = "clean_phase2_snapshot_dataset";
cleanDatasetRule = "Exclude the four formally approved low-power suspected-low-SNR Snapshots; no interpolation or replacement.";
save(cleanFile, 'cleanFeatureTable', 'cleanMPCData', 'cleanDatasetName', ...
    'cleanDatasetRule', '-v7');

excludedFile = fullfile(processedRoot, 'phase2_excluded_features.mat');
excludedDatasetName = "phase2_excluded_snapshot_events";
excludedDatasetRule = "Retain excluded records for audit and independent-event analysis; do not use in normal-state fitting.";
save(excludedFile, 'excludedFeatureTable', 'excludedMPCData', ...
    'excludedDatasetName', 'excludedDatasetRule', '-v7');

cleanMPCFile = fullfile(processedRoot, 'phase2_clean_mpc_data.mat');
cleanMPCDatasetName = "clean_phase2_mpc_dataset";
save(cleanMPCFile, 'cleanMPCData', 'cleanMPCDatasetName', ...
    'cleanDatasetRule', '-v7');

excludedMPCFile = fullfile(processedRoot, 'phase2_excluded_mpc_data.mat');
excludedMPCDatasetName = "phase2_excluded_mpc_events";
save(excludedMPCFile, 'excludedMPCData', 'excludedMPCDatasetName', ...
    'excludedDatasetRule', '-v7');

writetable(featureTable, fullfile(tableRoot, 'phase2_snapshot_features.csv'));
writetable(cleanFeatureTable, fullfile(tableRoot, 'phase2_snapshot_features_clean.csv'));
writetable(excludedFeatureTable, fullfile(tableRoot, 'phase2_snapshot_features_excluded.csv'));
writetable(validationSummary, fullfile(tableRoot, 'phase2_validation_summary.csv'));
writetable(comparisonSummary, fullfile(tableRoot, 'phase2_all_vs_clean_summary.csv'));
writetable(featureTable(featureTable.PotentialOutlier,:), fullfile(tableRoot, 'phase2_potential_outliers.csv'));
writetable(outlierSensitivity, fullfile(tableRoot, 'phase2_outlier_sensitivity.csv'));

fprintf('Complete table: %d rows; clean table: %d rows; excluded table: %d rows\n', ...
    height(featureTable), height(cleanFeatureTable), height(excludedFeatureTable));
fprintf('Phase 2 clean/excluded datasets complete. Combined file: %s\n', combinedFile);
end

function row = makeValidationRow(config, features, report)
row = table( ...
    config.scenario, config.height_m, report.numSnapshots, report.numMPC, ...
    report.numSnapshotsWithAllMPCsValid, report.ok, ...
    report.meanDelayInSourceRange, report.numPotentialOutliers, ...
    report.formulaErrors.totalPowerLinear, ...
    report.formulaErrors.meanDelay_us, report.formulaErrors.rmsDelaySpread_us, ...
    string(strjoin(report.errors, ' | ')), string(strjoin(report.warnings, ' | ')), ...
    'VariableNames', {'Scenario', 'FlightHeight_m', 'NumSnapshots', ...
    'MPCPerSnapshot', 'SnapshotsWithAllMPCsValid', 'ValidationPassed', ...
    'MeanDelayInSourceRange', 'PotentialOutlierCount', ...
    'MaxPowerFormulaError', 'MaxMeanDelayFormulaError_us', ...
    'MaxRMSFormulaError_us', 'Errors', 'Warnings'});

if numel(features.snapshotIndex) ~= report.numSnapshots
    error('phase2_main:InternalSizeError', 'Feature and validation sizes disagree.');
end
end

function rows = makeComparisonRows(config, allTable, cleanTable)
rows = [makeOneComparisonRow(config, allTable, "all_snapshots"); ...
    makeOneComparisonRow(config, cleanTable, "clean_dataset")];
end

function row = makeOneComparisonRow(config, T, datasetName)
row = table( ...
    config.scenario, config.height_m, datasetName, height(T), ...
    mean(T.TotalMultipathPower_dB), median(T.TotalMultipathPower_dB), ...
    min(T.TotalMultipathPower_dB), max(T.TotalMultipathPower_dB), ...
    mean(T.MeanDelay_us), median(T.MeanDelay_us), ...
    min(T.MeanDelay_us), max(T.MeanDelay_us), ...
    mean(T.RMSDelaySpread_us), median(T.RMSDelaySpread_us), ...
    min(T.RMSDelaySpread_us), max(T.RMSDelaySpread_us), ...
    'VariableNames', {'Scenario', 'FlightHeight_m', 'Dataset', ...
    'NumSnapshots', 'MeanPower_dB', 'MedianPower_dB', 'MinPower_dB', ...
    'MaxPower_dB', 'MeanDelay_us', 'MedianDelay_us', 'MinMeanDelay_us', ...
    'MaxMeanDelay_us', 'MeanRMSDelaySpread_us', ...
    'MedianRMSDelaySpread_us', 'MinRMSDelaySpread_us', ...
    'MaxRMSDelaySpread_us'});
end

function sensitivity = makeOutlierSensitivityTable(scenarioResults)
rows = cell(numel(scenarioResults), 1);
for k = 1:numel(scenarioResults)
    S = scenarioResults{k};
    sensitivity = S.features.outlierAssessment.sensitivity;
    sensitivity.Scenario = repmat(S.scenario, height(sensitivity), 1);
    sensitivity.FlightHeight_m = repmat(S.flightHeight_m, height(sensitivity), 1);
    rows{k} = movevars(sensitivity, {'Scenario', 'FlightHeight_m'}, 'Before', 1);
end
sensitivity = vertcat(rows{:});
end

function makeDistancePlots(T, scenarioName, figureRoot, showExcluded)
scenarioStem = lower(strrep(scenarioName, ' ', '_'));
plotFeatureVsDistance(T, 'TotalMultipathPower_dB', ...
    'Total multipath power (dB, relative channel power)', ...
    'Total multipath power (dB)', ...
    fullfile(figureRoot, scenarioStem + '_total_power_db_vs_distance'), showExcluded);
plotFeatureVsDistance(T, 'MeanDelay_us', 'Mean delay (microseconds)', ...
    'Mean delay (\mus)', ...
    fullfile(figureRoot, scenarioStem + '_mean_delay_vs_distance'), showExcluded);
plotFeatureVsDistance(T, 'RMSDelaySpread_us', 'RMS delay spread (microseconds)', ...
    'RMS delay spread (\mus)', ...
    fullfile(figureRoot, scenarioStem + '_rms_delay_spread_vs_distance'), showExcluded);
end

function plotFeatureVsDistance(T, featureName, titleText, yLabelText, outputStem, showExcluded)
[distance, order] = sort(T.Distance_m);
values = T.(featureName);
values = values(order);
flagged = T.PotentialOutlier(order);

fig = figure('Visible', 'off', 'Color', 'w');
plot(distance, values, 'o-', 'LineWidth', 1.1, 'MarkerSize', 4, ...
    'DisplayName', 'Dataset');
hold on;
if showExcluded && any(flagged)
    plot(distance(flagged), values(flagged), 'ro', 'LineWidth', 1.5, ...
        'MarkerSize', 8, 'DisplayName', 'Excluded: review event');
    legend('Location', 'best');
end
grid on;
xlabel('Horizontal distance d (m)');
ylabel(yLabelText);
if showExcluded
    title(string(T.Scenario(1)) + " - " + titleText + " vs distance (all Snapshots)");
else
    title(string(T.Scenario(1)) + " - " + titleText + " vs distance (clean dataset)");
end
exportgraphics(fig, outputStem + '.png', 'Resolution', 200);
savefig(fig, outputStem + '.fig');
close(fig);
end

function makeCDFPlot(T, scenarioName, figureRoot, showExcluded)
scenarioStem = lower(strrep(scenarioName, ' ', '_'));
fig = figure('Visible', 'off', 'Color', 'w');
tiledlayout(3, 1, 'TileSpacing', 'compact');
plotCDF(T.TotalMultipathPower_dB, T.PotentialOutlier, ...
    'Total multipath power (dB)', 'Empirical CDF of total multipath power', showExcluded);
plotCDF(T.MeanDelay_us, T.PotentialOutlier, 'Mean delay (\mus)', ...
    'Empirical CDF of mean delay', showExcluded);
plotCDF(T.RMSDelaySpread_us, T.PotentialOutlier, 'RMS delay spread (\mus)', ...
    'Empirical CDF of RMS delay spread', showExcluded);
if showExcluded
    sgtitle(string(scenarioName) + " - Snapshot feature distributions (all Snapshots)");
else
    sgtitle(string(scenarioName) + " - Snapshot feature distributions (clean dataset)");
end
exportgraphics(fig, fullfile(figureRoot, scenarioStem + '_feature_cdfs.png'), ...
    'Resolution', 200);
savefig(fig, fullfile(figureRoot, scenarioStem + '_feature_cdfs.fig'));
close(fig);
end

function plotCDF(values, flags, xLabelText, titleText, showFlags)
nexttile;
valid = isfinite(values);
values = values(valid);
flags = flags(valid);
[values, order] = sort(values);
flags = flags(order);
n = numel(values);
y = (1:n).' / n;
plot(values, y, 'LineWidth', 1.2, 'DisplayName', 'Dataset');
hold on;
if showFlags && any(flags)
    plot(values(flags), y(flags), 'ro', 'LineWidth', 1.2, ...
        'MarkerSize', 6, 'DisplayName', 'Excluded: review event');
    legend('Location', 'best');
end
grid on;
xlabel(xLabelText);
ylabel('F(x)');
title(titleText);
end

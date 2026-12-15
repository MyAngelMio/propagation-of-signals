function phase4_3_main()
%PHASE4_3_MAIN Doppler spectrum and model-based temporal correlation.
%
% This phase uses clean MPC data and the already completed Phase 4.1
% Snapshot Doppler statistics. It does not estimate a Doppler PSD by FFT
% from the sparse measurement timestamps. The spectrum is the discrete
% MPC-derived power spectrum, displayed with fixed 2-Hz histogram bins.

srcRoot = fileparts(mfilename('fullpath'));
projectRoot = fileparts(srcRoot);
processedRoot = fullfile(projectRoot, 'data', 'processed');
tableRoot = fullfile(projectRoot, 'results', 'tables');
figureRoot = fullfile(projectRoot, 'results', 'figures', 'phase4_3');
if ~isfolder(tableRoot)
    mkdir(tableRoot);
end
if ~isfolder(figureRoot)
    mkdir(figureRoot);
end
addpath(srcRoot);

parameters = struct();
parameters.boundary_Hz = 75;
parameters.sensitivityThreshold_Hz = 0.5;
parameters.sensitivityThresholds_Hz = [0.001, 0.01, 0.1, 0.5, 1.0];
parameters.binEdges_Hz = -80:2:80;
parameters.lag_s = (0:5e-5:0.1).';

[cleanTable, cleanMPCData, phase2Metadata] = loadPhase2CleanDataset(projectRoot);
phase41Table = readtable(fullfile(tableRoot, ...
    'phase4_1_snapshot_pdp_doppler_features.csv'));

configs = struct( ...
    'scenario', {"Scenario I", "Scenario II"}, ...
    'height_m', {25, 90});

scenarioResults = cell(numel(configs), 1);
for k = 1:numel(configs)
    mask = string(cleanTable.Scenario) == configs(k).scenario;
    featureTable = cleanTable(mask, :);
    data = cleanMPCData{k};
    result = computeDopplerTemporalScenario(data, featureTable, phase41Table, ...
        configs(k), parameters);
    if ~result.validation.ValidationPassed
        error('phase4_3_main:ValidationFailed', '%s validation failed.', ...
            configs(k).scenario);
    end

    stem = lower(strrep(configs(k).scenario, ' ', '_')) + "__" + ...
        string(configs(k).height_m) + "_m";
    perScenarioFile = fullfile(processedRoot, 'phase4_3_' + stem + '.mat');
    save(perScenarioFile, 'result', 'parameters', 'phase2Metadata', '-v7');
    result.outputFile = perScenarioFile;
    scenarioResults{k} = result;

    fprintf('%s - %g m: %d clean Snapshots, %d MPC, ', ...
        configs(k).scenario, configs(k).height_m, ...
        result.validation.CleanSnapshots, result.validation.MPCPerSnapshot * ...
        result.validation.CleanSnapshots);
    fprintf('mean Doppler = %.6f Hz, global spread = %.6f Hz, ', ...
        result.summaryTable.EqualSnapshotMeanDoppler_Hz, ...
        result.summaryTable.GlobalPowerWeightedDopplerSpread_Hz);
    fprintf('near-boundary MPC = %d, validation=%d\n', ...
        result.validation.NearBoundaryMPCCount_0p5Hz, ...
        result.validation.ValidationPassed);
    disp(result.summaryTable(:, {'Scenario', ...
        'EqualSnapshotMeanDoppler_Hz', 'GlobalPowerWeightedMeanDoppler_Hz', ...
        'EqualSnapshotMeanDopplerSpread_Hz', ...
        'GlobalPowerWeightedDopplerSpread_Hz', ...
        'EqualSnapshotEnergy5Percent_Hz', 'EqualSnapshotEnergy95Percent_Hz'}));
end

snapshotCells = cellfun(@(x) x.snapshotTable, scenarioResults, 'UniformOutput', false);
mpcCells = cellfun(@(x) x.mpcTable, scenarioResults, 'UniformOutput', false);
snapshotSpectrumCells = cellfun(@(x) x.snapshotSpectrumTable, scenarioResults, 'UniformOutput', false);
sceneSpectrumCells = cellfun(@(x) x.sceneSpectrumTable, scenarioResults, 'UniformOutput', false);
snapshotACFCells = cellfun(@(x) x.snapshotACFTable, scenarioResults, 'UniformOutput', false);
sceneACFCells = cellfun(@(x) x.sceneACFTable, scenarioResults, 'UniformOutput', false);
summaryCells = cellfun(@(x) x.summaryTable, scenarioResults, 'UniformOutput', false);
sensitivityCells = cellfun(@(x) x.sensitivityTable, scenarioResults, 'UniformOutput', false);
candidateCells = cellfun(@(x) x.candidateTable, scenarioResults, 'UniformOutput', false);
validationCells = cellfun(@(x) x.validation, scenarioResults, 'UniformOutput', false);
allSnapshotTable = vertcat(snapshotCells{:}); %#ok<NASGU>
allMPC = vertcat(mpcCells{:}); %#ok<NASGU>
allSnapshotSpectrum = vertcat(snapshotSpectrumCells{:}); %#ok<NASGU>
allSceneSpectrum = vertcat(sceneSpectrumCells{:}); %#ok<NASGU>
allSnapshotACF = vertcat(snapshotACFCells{:}); %#ok<NASGU>
allSceneACF = vertcat(sceneACFCells{:}); %#ok<NASGU>
allSummary = vertcat(summaryCells{:}); %#ok<NASGU>
allSensitivity = vertcat(sensitivityCells{:}); %#ok<NASGU>
allCandidates = vertcat(candidateCells{:}); %#ok<NASGU>
allValidation = vertcat(validationCells{:}); %#ok<NASGU>

combinedFile = fullfile(processedRoot, 'phase4_3_doppler_temporal_correlation.mat');
save(combinedFile, 'scenarioResults', 'allSnapshotTable', 'allMPC', ...
    'allSnapshotSpectrum', 'allSceneSpectrum', 'allSnapshotACF', 'allSceneACF', ...
    'allSummary', 'allSensitivity', 'allCandidates', 'allValidation', ...
    'parameters', 'phase2Metadata', '-v7');

writetable(allSnapshotTable, fullfile(tableRoot, ...
    'phase4_3_snapshot_doppler_summary.csv'));
writetable(allMPC, fullfile(tableRoot, ...
    'phase4_3_snapshot_doppler_mpc_records.csv'));
writetable(allSnapshotSpectrum, fullfile(tableRoot, ...
    'phase4_3_snapshot_doppler_binned_spectrum.csv'));
writetable(allSceneSpectrum, fullfile(tableRoot, ...
    'phase4_3_scene_doppler_spectrum_summary.csv'));
writetable(allSnapshotACF, fullfile(tableRoot, ...
    'phase4_3_snapshot_model_acf.csv'));
writetable(allSceneACF, fullfile(tableRoot, ...
    'phase4_3_scene_model_acf.csv'));
writetable(allSummary, fullfile(tableRoot, 'phase4_3_doppler_summary.csv'));
writetable(allSensitivity, fullfile(tableRoot, ...
    'phase4_3_boundary_sensitivity.csv'));
writetable(allCandidates, fullfile(tableRoot, ...
    'phase4_3_boundary_candidates_0p5Hz.csv'));
writetable(allValidation, fullfile(tableRoot, ...
    'phase4_3_validation_summary.csv'));

makeSpectrumFigures(scenarioResults, figureRoot);
makeACFFigures(scenarioResults, figureRoot);
makeBoundarySensitivityFigure(scenarioResults, figureRoot, parameters);

fprintf('Phase 4.3 complete: %d clean Snapshot rows, %d MPC rows.\n', ...
    height(allSnapshotTable), height(allMPC));
fprintf('Combined file: %s\n', combinedFile);
end

function makeSpectrumFigures(results, figureRoot)
colors = [0.0000, 0.4470, 0.7410; 0.8500, 0.3250, 0.0980];
fig = figure('Visible', 'off', 'Color', 'w');
hold on;
for k = 1:numel(results)
    T = results{k}.sceneSpectrumTable;
    y = max(T.MeanSnapshotRawPowerDensity_linear_per_Hz, realmin);
    semilogy(T.BinCenter_Hz, y, 'LineWidth', 1.5, ...
        'Color', colors(k, :), 'DisplayName', ...
        string(results{k}.scenario) + " mean Snapshot raw power");
end
grid on;
xlabel('Doppler frequency ν (Hz)');
ylabel('Mean Snapshot raw power density (linear/Hz)');
title('Phase 4.3 - raw power-weighted Doppler spectrum');
legend('Location', 'best');
outputStem = fullfile(figureRoot, 'scenario_comparison_doppler_spectrum_raw');
exportgraphics(fig, string(outputStem) + '.png', 'Resolution', 200);
savefig(fig, string(outputStem) + '.fig');
close(fig);

fig = figure('Visible', 'off', 'Color', 'w');
hold on;
styles = {'-', '--'};
for k = 1:numel(results)
    T = results{k}.sceneSpectrumTable;
    plot(T.BinCenter_Hz, T.SnapshotEqualWeightNormalizedPowerDensity_per_Hz, ...
        'LineWidth', 1.5, 'Color', colors(k, :), 'LineStyle', styles{1}, ...
        'DisplayName', string(results{k}.scenario) + " Snapshot-equal");
    plot(T.BinCenter_Hz, T.GlobalMPCPowerWeightedNormalizedPowerDensity_per_Hz, ...
        'LineWidth', 1.5, 'Color', colors(k, :), 'LineStyle', styles{2}, ...
        'DisplayName', string(results{k}.scenario) + " all-MPC power-weighted");
end
grid on;
xlabel('Doppler frequency ν (Hz)');
ylabel('Normalized Doppler power density (1/Hz)');
title('Phase 4.3 - normalized Doppler spectrum aggregation comparison');
legend('Location', 'best');
outputStem = fullfile(figureRoot, 'scenario_comparison_doppler_spectrum_normalized');
exportgraphics(fig, string(outputStem) + '.png', 'Resolution', 200);
savefig(fig, string(outputStem) + '.fig');
close(fig);

fig = figure('Visible', 'off', 'Color', 'w');
for k = 1:numel(results)
    subplot(numel(results), 1, k);
    imagesc(results{k}.binCenters_Hz, 1:size(results{k}.normalizedBinned, 1), ...
        results{k}.normalizedBinned);
    axis xy;
    colorbar;
    xlabel('Doppler frequency ν (Hz)');
    ylabel('Clean Snapshot row');
    title(string(results{k}.scenario) + " - Snapshot normalized Doppler spectrum");
end
outputStem = fullfile(figureRoot, 'snapshot_level_normalized_doppler_spectrum_heatmaps');
exportgraphics(fig, string(outputStem) + '.png', 'Resolution', 200);
savefig(fig, string(outputStem) + '.fig');
close(fig);
end

function makeACFFigures(results, figureRoot)
colors = [0.0000, 0.4470, 0.7410; 0.8500, 0.3250, 0.0980];
fig = figure('Visible', 'off', 'Color', 'w');
labels = {'ACF real part', 'ACF imaginary part', 'ACF magnitude'};
for p = 1:3
    subplot(3, 1, p);
    hold on;
    for k = 1:numel(results)
        y = selectACFComponent(results{k}.equalSnapshotACF, p);
        plot(results{k}.lag_s * 1e3, y, 'LineWidth', 1.4, ...
            'Color', colors(k, :), 'DisplayName', results{k}.scenario);
    end
    grid on;
    xlabel('Δt (ms)');
    ylabel(labels{p});
    legend('Location', 'best');
end
sgtitle('Phase 4.3 - equal-Snapshot average model ACF comparison');
outputStem = fullfile(figureRoot, 'scenario_comparison_model_acf');
exportgraphics(fig, string(outputStem) + '.png', 'Resolution', 200);
savefig(fig, string(outputStem) + '.fig');
close(fig);

for k = 1:numel(results)
    fig = figure('Visible', 'off', 'Color', 'w');
    fields = {'real', 'imag', 'abs'};
    labels = {'Real part', 'Imaginary part', 'Magnitude'};
    for p = 1:3
        subplot(3, 1, p);
        hold on;
        plot(results{k}.lag_s * 1e3, selectACFComponent(results{k}.equalSnapshotACF, p), ...
            'LineWidth', 1.5, 'DisplayName', 'Snapshot-equal average');
        plot(results{k}.lag_s * 1e3, selectACFComponent(results{k}.globalACF, p), ...
            '--', 'LineWidth', 1.5, 'DisplayName', 'Global MPC power-weighted');
        plot(results{k}.lag_s * 1e3, selectACFComponent(results{k}.representativeACF, p), ...
            ':', 'LineWidth', 1.2, 'DisplayName', 'Representative Snapshot');
        grid on;
        xlabel('Δt (ms)');
        ylabel(['ACF ', fields{p}]);
        title(labels{p});
        legend('Location', 'best');
    end
    sgtitle(string(results{k}.scenario) + ' - model ACF components');
    stem = lower(strrep(results{k}.scenario, ' ', '_')) + "__" + ...
        string(results{k}.height_m) + "_m_model_acf";
    outputStem = fullfile(figureRoot, stem);
    exportgraphics(fig, string(outputStem) + '.png', 'Resolution', 200);
    savefig(fig, string(outputStem) + '.fig');
    close(fig);
end
end

function y = selectACFComponent(acf, componentIndex)
switch componentIndex
    case 1
        y = real(acf);
    case 2
        y = imag(acf);
    case 3
        y = abs(acf);
end
end

function makeBoundarySensitivityFigure(results, figureRoot, parameters)
fig = figure('Visible', 'off', 'Color', 'w');
for k = 1:numel(results)
    masked = results{k}.sensitivityMasked{find(...
        abs(cellfun(@(x) x.threshold_Hz, results{k}.sensitivityMasked) - ...
        parameters.sensitivityThreshold_Hz) < eps, 1)};
    subplot(2, 2, k);
    plot(results{k}.binCenters_Hz, results{k}.equalSnapshotNormalizedSpectrum, ...
        'LineWidth', 1.4, 'DisplayName', 'Retain candidates');
    hold on;
    plot(results{k}.binCenters_Hz, masked.equalSpectrum, '--', ...
        'LineWidth', 1.4, 'DisplayName', 'Mask candidates for sensitivity');
    grid on;
    xlabel('ν (Hz)');
    ylabel('Equal-Snapshot normalized power');
    title(string(results{k}.scenario) + ' spectrum, ±0.5 Hz candidates');
    legend('Location', 'best');
    subplot(2, 2, k + 2);
    plot(results{k}.lag_s * 1e3, abs(results{k}.equalSnapshotACF), ...
        'LineWidth', 1.4, 'DisplayName', 'Retain candidates');
    hold on;
    plot(results{k}.lag_s * 1e3, abs(masked.equalACF), '--', ...
        'LineWidth', 1.4, 'DisplayName', 'Mask candidates for sensitivity');
    grid on;
    xlabel('Δt (ms)');
    ylabel('|ACF|');
    title(string(results{k}.scenario) + ' ACF magnitude, ±0.5 Hz candidates');
    legend('Location', 'best');
end
sgtitle('Phase 4.3 - ±75 Hz candidate sensitivity; no candidates removed from clean data');
outputStem = fullfile(figureRoot, 'doppler_boundary_candidate_sensitivity');
exportgraphics(fig, string(outputStem) + '.png', 'Resolution', 200);
savefig(fig, string(outputStem) + '.fig');
close(fig);
end

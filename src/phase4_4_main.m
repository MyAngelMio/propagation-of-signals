function phase4_4_main()
%PHASE4_4_MAIN Frequency correlation and coherence bandwidth analysis.
%
% This phase reuses Phase 2 RMS delay spread and Phase 4.1 PDP records.
% Frequency correlation is derived from the MPC PDP; no frequency sweep or
% directly measured frequency-response samples are assumed.

srcRoot = fileparts(mfilename('fullpath'));
projectRoot = fileparts(srcRoot);
processedRoot = fullfile(projectRoot, 'data', 'processed');
tableRoot = fullfile(projectRoot, 'results', 'tables');
figureRoot = fullfile(projectRoot, 'results', 'figures', 'phase4_4');
if ~isfolder(tableRoot)
    mkdir(tableRoot);
end
if ~isfolder(figureRoot)
    mkdir(figureRoot);
end
addpath(srcRoot);

parameters = struct();
parameters.correlationThreshold = 0.5;
parameters.ruleOfThumb_k = 1 / 5;
parameters.frequencyGridResolution_Hz = 1e4;
parameters.frequencyGrid_Hz = (0:parameters.frequencyGridResolution_Hz:50e6).';
parameters.powerTolerance = 1e-12;
parameters.delayTolerance_us = 1e-10;

[cleanTable, cleanMPCData, phase2Metadata] = loadPhase2CleanDataset(projectRoot);
phase41MPCTable = readtable(fullfile(tableRoot, ...
    'phase4_1_mpc_pdp_delay_doppler_records.csv'));

configs = struct( ...
    'scenario', {"Scenario I", "Scenario II"}, ...
    'height_m', {25, 90});
scenarioResults = cell(numel(configs), 1);
for k = 1:numel(configs)
    mask = string(cleanTable.Scenario) == configs(k).scenario;
    featureTable = cleanTable(mask, :);
    data = cleanMPCData{k};
    result = computeFrequencyCorrelationScenario(data, featureTable, ...
        phase41MPCTable, configs(k), parameters);
    if ~result.validation.ValidationPassed
        error('phase4_4_main:ValidationFailed', '%s validation failed.', ...
            configs(k).scenario);
    end
    stem = lower(strrep(configs(k).scenario, ' ', '_')) + "__" + ...
        string(configs(k).height_m) + "_m";
    perScenarioFile = fullfile(processedRoot, 'phase4_4_' + stem + '.mat');
    save(perScenarioFile, 'result', 'parameters', 'phase2Metadata', '-v7');
    result.outputFile = perScenarioFile;
    scenarioResults{k} = result;

    fprintf('%s - %g m: %d Snapshots, Bc50 reached=%d, unresolved=%d, validation=%d\n', ...
        configs(k).scenario, configs(k).height_m, height(result.snapshotTable), ...
        sum(result.snapshotTable.CorrelationThresholdReached), ...
        sum(~result.snapshotTable.CorrelationThresholdReached), ...
        result.validation.ValidationPassed);
    disp(result.summaryTable(:, {'Scenario', 'CorrelationBc50_Median_MHz', ...
        'CorrelationBc50_Q1_MHz', 'CorrelationBc50_Q3_MHz', ...
        'RMSDelaySpread_Median_us', 'RMSDelaySpread_Q1_us', ...
        'RMSDelaySpread_Q3_us'}));
end

snapshotCells = cellfun(@(x) x.snapshotTable, scenarioResults, 'UniformOutput', false);
correlationCells = cellfun(@(x) x.snapshotCorrelationTable, ...
    scenarioResults, 'UniformOutput', false);
sceneCells = cellfun(@(x) x.sceneTable, scenarioResults, 'UniformOutput', false);
summaryCells = cellfun(@(x) x.summaryTable, scenarioResults, 'UniformOutput', false);
validationCells = cellfun(@(x) x.validation, scenarioResults, 'UniformOutput', false);
allSnapshotTable = vertcat(snapshotCells{:});
allSnapshotCorrelation = vertcat(correlationCells{:});
allSceneCorrelation = vertcat(sceneCells{:});
allSummary = vertcat(summaryCells{:});
allValidation = vertcat(validationCells{:});

combinedFile = fullfile(processedRoot, 'phase4_4_frequency_correlation_coherence_bandwidth.mat');
save(combinedFile, 'scenarioResults', 'allSnapshotTable', ...
    'allSnapshotCorrelation', 'allSceneCorrelation', 'allSummary', ...
    'allValidation', 'parameters', 'phase2Metadata', '-v7');

writetable(allSnapshotTable, fullfile(tableRoot, ...
    'phase4_4_snapshot_coherence_bandwidth.csv'));
writetable(allSnapshotCorrelation, fullfile(tableRoot, ...
    'phase4_4_snapshot_frequency_correlation.csv'));
writetable(allSceneCorrelation, fullfile(tableRoot, ...
    'phase4_4_scene_frequency_correlation.csv'));
writetable(allSummary, fullfile(tableRoot, ...
    'phase4_4_coherence_bandwidth_summary.csv'));
writetable(allValidation, fullfile(tableRoot, ...
    'phase4_4_validation_summary.csv'));

makeFrequencyCorrelationFigure(scenarioResults, figureRoot, parameters);
makeBandwidthDistributionFigure(scenarioResults, figureRoot);
makeDelaySpreadBandwidthFigure(scenarioResults, figureRoot, parameters);

fprintf('Phase 4.4 complete: %d Snapshot rows, %d frequency-correlation rows.\n', ...
    height(allSnapshotTable), height(allSnapshotCorrelation));
fprintf('Combined file: %s\n', combinedFile);
end

function makeFrequencyCorrelationFigure(results, figureRoot, parameters)
colors = [0.0000, 0.4470, 0.7410; 0.8500, 0.3250, 0.0980];
fig = figure('Visible', 'off', 'Color', 'w');
hold on;
for k = 1:numel(results)
    T = results{k}.sceneTable;
    plot(T.DeltaF_MHz, T.MagnitudeOfMeanComplexCorrelation, ...
        'Color', colors(k, :), 'LineWidth', 1.6, ...
        'DisplayName', string(results{k}.scenario) + ' |mean ρ|');
    plot(T.DeltaF_MHz, T.MeanSnapshotMagnitude, '--', ...
        'Color', colors(k, :), 'LineWidth', 1.2, ...
        'DisplayName', string(results{k}.scenario) + ' mean |rho_i|');
end
yline(parameters.correlationThreshold, 'k:', '0.5 threshold', ...
    'LineWidth', 1.2, 'HandleVisibility', 'off');
grid on;
xlabel('Δf (MHz)');
ylabel('Frequency correlation magnitude');
title('Phase 4.4 - Snapshot-equal model frequency correlation');
legend('Location', 'best');
outputStem = fullfile(figureRoot, 'scenario_comparison_frequency_correlation');
exportgraphics(fig, string(outputStem) + '.png', 'Resolution', 200);
savefig(fig, string(outputStem) + '.fig');
close(fig);

for k = 1:numel(results)
    fig = figure('Visible', 'off', 'Color', 'w', 'Position',[100 100 880 460]);
    T = results{k}.sceneTable;
    plot(T.DeltaF_MHz, T.MagnitudeOfMeanComplexCorrelation, ...
        'LineWidth', 1.6, 'DisplayName', '|mean ρ|');
    hold on;
    plot(T.DeltaF_MHz, T.MeanSnapshotMagnitude, '--', ...
        'LineWidth', 1.2, 'DisplayName', 'mean |rho_i|');
    plot(T.DeltaF_MHz,abs(results{k}.representativeCorrelation), ...
        'Color',[0.12 0.55 0.38],'LineWidth',1.3,'Tag','Representative', ...
        'DisplayName',sprintf('Snapshot #%d (nearest median RMS delay spread)', ...
            results{k}.representativeSnapshotIndex));
    yline(parameters.correlationThreshold, 'k:', '0.5 threshold', ...
        'LineWidth', 1.2,'HandleVisibility','off');
    ylim([0 1.05]);
    grid on;
    xlabel('Δf (MHz)');
    ylabel('Frequency correlation magnitude');
    title(string(results{k}.scenario) + ' - model frequency correlation');
    legend('Location', 'southoutside','NumColumns',2);
    stem = lower(strrep(results{k}.scenario, ' ', '_')) + "__" + ...
        string(results{k}.height_m) + "_m_frequency_correlation";
    outputStem = fullfile(figureRoot, stem);
    exportgraphics(fig, string(outputStem) + '.png', 'Resolution', 200);
    savefig(fig, string(outputStem) + '.fig');
    close(fig);
end
end

function makeBandwidthDistributionFigure(results, figureRoot)
% Show individual crossings; two resolved observations do not support a PDF.
fig = figure('Visible','off','Color','w','Position',[100 100 880 365]);
hold on;
limit = max(results{1}.frequencyGrid_Hz)/1e6;
labels = strings(numel(results),1);
for k = 1:numel(results)
    T = results{k}.snapshotTable;
    keep = isfinite(T.CorrelationBc50_MHz);
    labels(k) = sprintf('%s   |   %d/%d unresolved',results{k}.scenario,nnz(~keep),height(T));
    if ~any(keep)
        text(limit/2,k,'No threshold crossing in the search range', ...
            'HorizontalAlignment','center','BackgroundColor','w','Color',[.32 .36 .42]);
        continue
    end
    x = T.CorrelationBc50_MHz(keep);
    scatter(x,k*ones(size(x)),75,[0 .38 .65],'filled','Tag','ResolvedBc50');
    ids = T.SnapshotIndex(keep);
    for j = 1:numel(x)
        align = 'left';
        if x(j)>limit/2, align = 'right'; end
        text(x(j),k-0.18,sprintf('#%d   %.4f MHz',ids(j),x(j)), ...
            'HorizontalAlignment',align,'FontWeight','bold','Color',[0 .27 .49]);
    end
end
set(gca,'YDir','reverse','YTick',1:numel(results),'YTickLabel',labels, ...
    'YLim',[.5 numel(results)+.5],'XLim',[0 limit],'FontSize',11);
grid on;
xlabel('First frequency separation with |\rho| \leq 0.5 (MHz)');
title('Snapshot coherence bandwidth: resolved crossings only');
outputStem = fullfile(figureRoot, 'coherence_bandwidth_distribution');
exportgraphics(fig, string(outputStem) + '.png', 'Resolution', 200);
savefig(fig, string(outputStem) + '.fig');
close(fig);
end

function makeDelaySpreadBandwidthFigure(results, figureRoot, parameters)
fig = figure('Visible', 'off', 'Color', 'w');
hold on;
colors = [0.0000, 0.4470, 0.7410; 0.8500, 0.3250, 0.0980];
for k = 1:numel(results)
    T = results{k}.snapshotTable;
    keep = isfinite(T.CorrelationBc50_MHz);
    if ~any(keep), continue; end
    scatter(T.RMSDelaySpread_us(keep), T.CorrelationBc50_MHz(keep), 24, ...
        colors(k, :), 'filled', 'DisplayName', sprintf('%s (%d/%d resolved)', ...
        results{k}.scenario,nnz(keep),height(T)));
end
xPositive = logspace(-2, 0, 200);
yRule = parameters.ruleOfThumb_k ./ xPositive;
plot(xPositive, yRule, 'k--', 'LineWidth', 1.2, ...
    'DisplayName', 'Approximation: 0.2/\sigma_{\tau}');
set(gca, 'XScale', 'log', 'YScale', 'log');
grid on;
xlabel('RMS delay spread σ_τ (μs)');
ylabel('Correlation-derived B_c (MHz)');
title('Phase 4.4 - RMS delay spread versus Coherence Bandwidth');
legend('Location', 'best');
outputStem = fullfile(figureRoot, 'rms_delay_spread_vs_coherence_bandwidth');
exportgraphics(fig, string(outputStem) + '.png', 'Resolution', 200);
savefig(fig, string(outputStem) + '.fig');
close(fig);
end

function phase4_4_coherence_bandwidth_diagnosis_main()
%PHASE4_4_COHERENCE_BANDWIDTH_DIAGNOSIS_MAIN
% Independently diagnose the Phase 4.4 Coherence Bandwidth result.
%
% This program intentionally does not use Phase 4.4 correlation outputs as
% calculation inputs. It loads the approved clean MPC data, independently
% recomputes the PDP-derived frequency correlation, and then compares the
% result with the existing Phase 4.4 snapshot table as a verification check.

srcRoot = fileparts(mfilename('fullpath'));
projectRoot = fileparts(srcRoot);
outputRoot = fullfile(projectRoot, 'phase4_4_diagnosis');
figureRoot = fullfile(outputRoot, 'figures');
tableRoot = fullfile(outputRoot, 'tables');
if ~isfolder(outputRoot), mkdir(outputRoot); end
if ~isfolder(figureRoot), mkdir(figureRoot); end
if ~isfolder(tableRoot), mkdir(tableRoot); end

[cleanTable, cleanMPCData] = loadPhase2CleanDataset(projectRoot);
existingFile = fullfile(projectRoot, 'results', 'tables', ...
    'phase4_4_snapshot_coherence_bandwidth.csv');
assert(isfile(existingFile), 'Existing Phase 4.4 snapshot table is missing.');
existingOpts = detectImportOptions(existingFile, 'TextType', 'string');
existingTable = readtable(existingFile, existingOpts);

scenarios = ["Scenario I", "Scenario II"]';
heights = [25; 90];
frequencyResolution_Hz = 1e4;
frequencyGrid_Hz = (0:frequencyResolution_Hz:50e6).';
threshold = 0.5;
expectedSnapshots = [83; 57];

diagnosticTables = cell(2, 1);
diagnosticResults = cell(2, 1);
validationRows = cell(2, 1);
representativeRows = cell(2, 1);

for s = 1:2
    scenario = scenarios(s);
    sceneRows = cleanTable(cleanTable.Scenario == scenario, :);
    raw = cleanMPCData{s};
    n = raw.numSnapshots;
    m = raw.numMPC;
    assert(n == expectedSnapshots(s), '%s clean Snapshot count mismatch.', scenario);
    assert(m == 15, '%s does not contain 15 MPC per Snapshot.', scenario);
    assert(height(sceneRows) == n, '%s feature/MPC row count mismatch.', scenario);
    assert(all(sceneRows.SnapshotIndex == raw.originalSnapshotIndex), ...
        '%s Snapshot grouping does not match original Snapshot indices.', scenario);
    assert(max(abs(sceneRows.Distance_m - raw.snapshotDistance_m)) < 1e-10, ...
        '%s distance grouping mismatch.', scenario);
    assert(max(abs(sceneRows.Time_s - raw.snapshotTime_s)) < 1e-10, ...
        '%s time grouping mismatch.', scenario);

    % Independent power and delay construction from clean alpha/tau.
    pathPower = abs(raw.alpha).^2;
    delay_us = raw.delay_us;
    delay_s = delay_us * 1e-6;
    totalPower = sum(pathPower, 2);
    normalizedPower = pathPower ./ totalPower;
    assert(all(isfinite(pathPower(:))) && all(pathPower(:) >= 0), ...
        '%s path power is invalid.', scenario);
    assert(max(abs(sum(normalizedPower, 2) - 1)) < 1e-12, ...
        '%s per-Snapshot power normalization failed.', scenario);

    nFreq = numel(frequencyGrid_Hz);
    rho = complex(zeros(n, nFreq));
    for i = 1:n
        % Frequency is in Hz and delay is in seconds. The exponent is the
        % complex Fourier phase -j*2*pi*DeltaF*tau.
        phase = exp(-1i * 2 * pi * (delay_s(i, :).'*frequencyGrid_Hz.'));
        rho(i, :) = normalizedPower(i, :) * phase;
    end
    rhoMagnitude = abs(rho);
    assert(max(abs(rho(:, 1) - 1)) < 1e-12, ...
        '%s rho(0) check failed.', scenario);

    bc_Hz = NaN(n, 1);
    thresholdReached = false(n, 1);
    for i = 1:n
        % The threshold is applied to the complex-correlation magnitude,
        % not to the real part or squared magnitude.
        crossing = find(frequencyGrid_Hz > 0 & ...
            (rhoMagnitude(i, :).') <= threshold, 1, 'first');
        if ~isempty(crossing)
            thresholdReached(i) = true;
            if crossing == 1
                bc_Hz(i) = frequencyGrid_Hz(crossing);
            else
                x1 = frequencyGrid_Hz(crossing - 1);
                x2 = frequencyGrid_Hz(crossing);
                y1 = rhoMagnitude(i, crossing - 1);
                y2 = rhoMagnitude(i, crossing);
                if y2 == y1
                    bc_Hz(i) = x2;
                else
                    bc_Hz(i) = x1 + (threshold - y1) * (x2 - x1) / (y2 - y1);
                end
            end
        end
    end

    top1Fraction = max(normalizedPower, [], 2);
    sortedPower = sort(normalizedPower, 2, 'descend');
    top2Fraction = sum(sortedPower(:, 1:2), 2);
    effectivePathCount = 1 ./ sum(normalizedPower.^2, 2);
    [~, strongestMPCIndex] = max(normalizedPower, [], 2);
    minMagnitude = min(rhoMagnitude, [], 2);
    [~, minIndex] = min(rhoMagnitude, [], 2);
    minFrequency_Hz = frequencyGrid_Hz(minIndex);

    selected = selectRepresentativeRows(sceneRows.RMSDelaySpread_us, top1Fraction);
    % Always show every actually resolved Snapshot as well, so the figure
    % contains the successful threshold crossings instead of only range
    % representatives.
    selected = unique([selected; find(thresholdReached)], 'stable');
    labels = representativeLabels(selected, sceneRows, top1Fraction, thresholdReached);
    rep = table(repmat(scenario, numel(selected), 1), sceneRows.SnapshotIndex(selected), ...
        sceneRows.Distance_m(selected), sceneRows.RMSDelaySpread_us(selected), ...
        top1Fraction(selected), effectivePathCount(selected), labels, ...
        'VariableNames', {'Scenario','SnapshotIndex','Distance_m', ...
        'RMSDelaySpread_us','StrongestMPCPowerFraction','EffectivePathCount', ...
        'SelectionBasis'});
    representativeRows{s} = rep;

    normalizedPowerNames = "NormalizedPower_MPC" + compose('%02d', 1:m);
    diagnostic = table(repmat(scenario, n, 1), repmat(heights(s), n, 1), ...
        sceneRows.SnapshotIndex, sceneRows.Distance_m, sceneRows.MeanDelay_us, ...
        sceneRows.RMSDelaySpread_us, totalPower, strongestMPCIndex, top1Fraction, ...
        top2Fraction, effectivePathCount, rhoMagnitude(:, 1), ...
        interpolateAt(frequencyGrid_Hz, rhoMagnitude, 5e6), ...
        interpolateAt(frequencyGrid_Hz, rhoMagnitude, 10e6), ...
        interpolateAt(frequencyGrid_Hz, rhoMagnitude, 20e6), ...
        interpolateAt(frequencyGrid_Hz, rhoMagnitude, 50e6), minMagnitude, ...
        minFrequency_Hz / 1e6, bc_Hz / 1e6, thresholdReached, ...
        repmat(frequencyResolution_Hz, n, 1), repmat(frequencyGrid_Hz(end), n, 1), ...
        'VariableNames', {'Scenario','FlightHeight_m','SnapshotIndex','Distance_m', ...
        'MeanDelay_us','RMSDelaySpread_us','TotalMultipathPower_linear', ...
        'StrongestMPCIndex','StrongestMPCPowerFraction','TopTwoMPCPowerFraction', ...
        'EffectivePathCount','RhoMagnitude_0MHz','RhoMagnitude_5MHz', ...
        'RhoMagnitude_10MHz','RhoMagnitude_20MHz','RhoMagnitude_50MHz', ...
        'MinimumRhoMagnitude_0to50MHz','FrequencyAtMinimumRho_MHz', ...
        'IndependentBc50_MHz','ThresholdReached','FrequencyGridResolution_Hz', ...
        'FrequencyGridMaximum_Hz'});
    diagnostic = [diagnostic, array2table(normalizedPower, ...
        'VariableNames', cellstr(normalizedPowerNames))];
    diagnosticTables{s} = diagnostic;

    % Independent verification against the existing Phase 4.4 result only
    % happens after all quantities above have been recomputed.
    existingRows = existingTable(existingTable.Scenario == scenario, :);
    existingRows = sortrows(existingRows, 'SnapshotIndex');
    assert(all(existingRows.SnapshotIndex == sceneRows.SnapshotIndex), ...
        '%s existing Phase 4.4 Snapshot order mismatch.', scenario);
    existingBc = existingRows.CorrelationBc50_MHz;
    independentBc = bc_Hz / 1e6;
    finiteBoth = isfinite(existingBc) & isfinite(independentBc);
    sameNaN = isnan(existingBc) == isnan(independentBc);
    if any(finiteBoth)
        finiteDifferenceOk = max(abs(existingBc(finiteBoth) - independentBc(finiteBoth))) < 1e-8;
    else
        finiteDifferenceOk = true;
    end
    assert(all(sameNaN) && finiteDifferenceOk, ...
        '%s independent Bc50 does not reproduce the existing result.', scenario);

    powerMismatch = max(abs(totalPower - sceneRows.TotalMultipathPower_linear));
    meanDelayIndependent = sum(pathPower .* delay_us, 2) ./ totalPower;
    rmsIndependent = sqrt(sum(pathPower .* (delay_us - meanDelayIndependent).^2, 2) ./ totalPower);
    delayMeanMismatch = max(abs(meanDelayIndependent - sceneRows.MeanDelay_us));
    rmsMismatch = max(abs(rmsIndependent - sceneRows.RMSDelaySpread_us));
    validationRows{s} = table(scenario, heights(s), n, m, numel(frequencyGrid_Hz), ...
        frequencyGrid_Hz(1), frequencyGrid_Hz(end), frequencyResolution_Hz, ...
        max(abs(sum(normalizedPower, 2) - 1)), max(abs(rho(:, 1) - 1)), ...
        powerMismatch, delayMeanMismatch, rmsMismatch, ...
        sum(thresholdReached), sum(~thresholdReached), ...
        all(isfinite(rhoMagnitude(:))), ...
        'VariableNames', {'Scenario','FlightHeight_m','CleanSnapshots','MPCPerSnapshot', ...
        'FrequencyGridPoints','FrequencyMinimum_Hz','FrequencyMaximum_Hz', ...
        'FrequencyResolution_Hz','MaxPowerNormalizationError', ...
        'MaxRhoZeroError','MaxTotalPowerMismatch_linear', ...
        'MaxMeanDelayMismatch_us','MaxRMSDelayMismatch_us', ...
        'ThresholdReachedCount','ThresholdUnresolvedCount','AllFinite'});

    diagnosticResults{s} = struct('scenario', scenario, 'sceneRows', sceneRows, ...
        'normalizedPower', normalizedPower, 'rhoMagnitude', rhoMagnitude, ...
        'rho', rho, 'frequencyGrid_Hz', frequencyGrid_Hz, ...
        'top1Fraction', top1Fraction, 'top2Fraction', top2Fraction, ...
        'effectivePathCount', effectivePathCount, 'minMagnitude', minMagnitude, ...
        'minFrequency_Hz', minFrequency_Hz, 'bc_Hz', bc_Hz, ...
        'thresholdReached', thresholdReached, 'selected', selected, ...
        'representativeLabels', labels);
end

allDiagnostic = vertcat(diagnosticTables{:});
allValidation = vertcat(validationRows{:});
allRepresentatives = vertcat(representativeRows{:});
writetable(allDiagnostic, fullfile(tableRoot, ...
    'phase4_4_coherence_bandwidth_diagnosis_snapshot_table.csv'), ...
    'Encoding', 'UTF-8');
writetable(allValidation, fullfile(tableRoot, ...
    'phase4_4_coherence_bandwidth_diagnosis_validation.csv'), ...
    'Encoding', 'UTF-8');
writetable(allRepresentatives, fullfile(tableRoot, ...
    'phase4_4_coherence_bandwidth_diagnosis_representatives.csv'), ...
    'Encoding', 'UTF-8');

makeRepresentativeFigure(diagnosticResults, figureRoot, threshold);
makeComparisonFigure(diagnosticResults, figureRoot, threshold);
save(fullfile(outputRoot, 'phase4_4_coherence_bandwidth_diagnosis.mat'), ...
    'diagnosticResults', 'allDiagnostic', 'allValidation', ...
    'allRepresentatives', 'frequencyGrid_Hz', 'threshold', '-v7');

disp(allValidation);
for s = 1:2
    r = diagnosticResults{s};
    fprintf('%s: top1 median=%.6f, top2 median=%.6f, effective paths median=%.4f, min|rho| median=%.6f, resolved=%d/%d.\n', ...
        r.scenario, median(r.top1Fraction), median(r.top2Fraction), ...
        median(r.effectivePathCount), median(r.minMagnitude), ...
        sum(r.thresholdReached), numel(r.thresholdReached));
end
fprintf('Phase 4.4 diagnosis complete: %s\n', outputRoot);
end

function values = interpolateAt(grid_Hz, matrix, target_Hz)
[~, index] = min(abs(grid_Hz - target_Hz));
values = matrix(:, index);
end

function selected = selectRepresentativeRows(rms, top1)
rms = double(rms(:));
top1 = double(top1(:));
targetsRMS = [min(rms), median(rms), max(rms)];
targetsTop1 = [min(top1), median(top1), max(top1)];
selected = zeros(0, 1);
for k = 1:numel(targetsRMS)
    [~, idx] = min(abs(rms - targetsRMS(k)));
    selected(end+1, 1) = idx; %#ok<AGROW>
end
for k = 1:numel(targetsTop1)
    [~, idx] = min(abs(top1 - targetsTop1(k)));
    selected(end+1, 1) = idx; %#ok<AGROW>
end
selected = unique(selected, 'stable');
end

function labels = representativeLabels(selected, sceneRows, top1, thresholdReached)
labels = strings(numel(selected), 1);
for k = 1:numel(selected)
    suffix = '';
    if thresholdReached(selected(k))
        suffix = '; threshold crossed';
    end
    labels(k) = sprintf('selected: RMS %.5g us; strongest %.2f%%%s', ...
        sceneRows.RMSDelaySpread_us(selected(k)), 100*top1(selected(k)), suffix);
end
end

function makeRepresentativeFigure(results, figureRoot, threshold)
fig = figure('Visible','off','Color','w','Position',[100 100 1400 760]);
colors = lines(12);
tiledlayout(1,2,'TileSpacing','compact','Padding','compact');
for s = 1:2
    nexttile;
    r = results{s};
    hold on;
    for k = 1:numel(r.selected)
        idx = r.selected(k);
        if r.thresholdReached(idx)
            crossingLabel = ' *';
        else
            crossingLabel = '';
        end
        plot(r.frequencyGrid_Hz/1e6, r.rhoMagnitude(idx, :), ...
            'LineWidth', 1.2, 'Color', colors(k, :), ...
            'DisplayName', sprintf('Snapshot %d: RMS %.3g us, top1 %.1f%%%s', ...
            r.sceneRows.SnapshotIndex(idx), r.sceneRows.RMSDelaySpread_us(idx), ...
            100*r.top1Fraction(idx), crossingLabel));
    end
    yline(threshold, 'k--', '0.5 threshold', 'HandleVisibility','off');
    ylim([0 1.05]); xlim([0 50]); grid on; box on;
    xlabel('\Delta f (MHz)'); ylabel('|\rho(\Delta f)|');
    title(sprintf('%s representative Snapshots', r.scenario));
    legend('Location','eastoutside');
end
sgtitle('Phase 4.4 diagnosis: independent frequency-correlation recomputation');
exportgraphics(fig, fullfile(figureRoot, ...
    'phase4_4_representative_frequency_correlation.png'), 'Resolution', 180);
savefig(fig, fullfile(figureRoot, ...
    'phase4_4_representative_frequency_correlation.fig'));
close(fig);
end

function makeComparisonFigure(results, figureRoot, threshold)
fig = figure('Visible','off','Color','w','Position',[100 100 1200 850]);
groups = categorical([repmat("Scenario I", numel(results{1}.top1Fraction), 1); ...
    repmat("Scenario II", numel(results{2}.top1Fraction), 1)]);
tileData = { ...
    [results{1}.top1Fraction; results{2}.top1Fraction], ...
    [results{1}.top2Fraction; results{2}.top2Fraction], ...
    [results{1}.effectivePathCount; results{2}.effectivePathCount], ...
    [results{1}.minMagnitude; results{2}.minMagnitude]};
titles = {'Strongest MPC power fraction','Top-two MPC power fraction', ...
    'Effective path count 1/sum(w_l^2)', 'Minimum |rho| in 0-50 MHz'};
ylabels = {'fraction','fraction','paths','magnitude'};
tiledlayout(2,2,'TileSpacing','compact','Padding','compact');
for k = 1:4
    nexttile;
    boxchart(groups, tileData{k});
    grid on; box on; title(titles{k}, 'FontWeight','normal'); ylabel(ylabels{k});
    if k == 4
        yline(threshold, 'k--', '0.5 threshold', 'HandleVisibility','off');
    end
end
sgtitle('Phase 4.4 diagnosis: power concentration and correlation floor');
exportgraphics(fig, fullfile(figureRoot, ...
    'phase4_4_coherence_bandwidth_diagnosis_comparison.png'), 'Resolution', 180);
savefig(fig, fullfile(figureRoot, ...
    'phase4_4_coherence_bandwidth_diagnosis_comparison.fig'));
close(fig);
end

function phase4_1_main()
%PHASE4_1_MAIN Direct MPC-derived PDP and Doppler descriptive analysis.
%
% This phase uses only the approved Phase 2 clean dataset. It does not
% reconstruct a narrowband channel, fit fading distributions, or perform a
% Doppler FFT. The +/-75 Hz review is treated as a data-quality audit only;
% no MPC is removed from the Phase 4.1 descriptive results.

srcRoot = fileparts(mfilename('fullpath'));
projectRoot = fileparts(srcRoot);
addpath(srcRoot);

processedRoot = fullfile(projectRoot, 'data', 'processed');
tableRoot = fullfile(projectRoot, 'results', 'tables');
figureRoot = fullfile(projectRoot, 'results', 'figures', 'phase4_1');
if ~isfolder(tableRoot)
    mkdir(tableRoot);
end
if ~isfolder(figureRoot)
    mkdir(figureRoot);
end

candidateBoundary_Hz = 75;
boundaryThresholds_Hz = [0.001, 0.01, 0.1, 0.5, 1.0];
[cleanTable, cleanMPCData, phase2Metadata] = loadPhase2CleanDataset(projectRoot);
excludedLoaded = load(fullfile(processedRoot, 'phase2_excluded_mpc_data.mat'), ...
    'excludedMPCData');
excluded = readtable(fullfile(tableRoot,'phase2_snapshot_features_excluded.csv'));
excludedMPCData = {matchScenarioMPC(excludedLoaded.excludedMPCData,excluded,"Scenario I"); ...
    matchScenarioMPC(excludedLoaded.excludedMPCData,excluded,"Scenario II")};

configs = struct( ...
    'scenario', {"Scenario I", "Scenario II"}, ...
    'height_m', {25, 90});

snapshotTables = cell(numel(configs), 1);
mpcTables = cell(numel(configs), 1);
boundarySummaryRows = cell(numel(configs), 1);
sensitivityTables = cell(numel(configs), 1);
validationRows = cell(numel(configs), 1);
scenarioResults = cell(numel(configs), 1);

for k = 1:numel(configs)
    scenarioMask = string(cleanTable.Scenario) == configs(k).scenario;
    scenarioFeatureTable = cleanTable(scenarioMask, :);
    data = cleanMPCData{k};

    [snapshotTable, mpcTable, boundarySummary, sensitivityTable, validation] = ...
        analyzeScenario(data, scenarioFeatureTable, configs(k), ...
        candidateBoundary_Hz, boundaryThresholds_Hz);

    requirePDPValidation(validation);

    stem = lower(strrep(configs(k).scenario, ' ', '_')) + "__" + ...
        string(configs(k).height_m) + "_m";
    perScenarioFile = fullfile(processedRoot, 'phase4_1_' + stem + '.mat');
    save(perScenarioFile, 'snapshotTable', 'mpcTable', 'boundarySummary', ...
        'sensitivityTable', 'validation', 'candidateBoundary_Hz', ...
        'boundaryThresholds_Hz', 'phase2Metadata', '-v7');

    makeScenarioFigures(snapshotTable, mpcTable, boundarySummary, ...
        candidateBoundary_Hz, figureRoot, stem);

    snapshotTables{k} = snapshotTable;
    mpcTables{k} = mpcTable;
    boundarySummaryRows{k} = boundarySummary;
    sensitivityTables{k} = sensitivityTable;
    validationRows{k} = validation;
    scenarioResults{k} = struct('scenario', configs(k).scenario, ...
        'height_m', configs(k).height_m, 'snapshotTable', snapshotTable, ...
        'mpcTable', mpcTable, 'boundarySummary', boundarySummary, ...
        'sensitivityTable', sensitivityTable, 'validation', validation, ...
        'outputFile', perScenarioFile);

    fprintf('%s - %g m: %d clean Snapshots, %d MPC, max |nu|=%.6f Hz, ', ...
        configs(k).scenario, configs(k).height_m, height(snapshotTable), ...
        height(mpcTable), boundarySummary.MaxAbsDoppler_Hz);
    fprintf('within 0.5 Hz of +/-75 Hz: %d MPC, power fraction=%.6g, validation=%d\n', ...
        boundarySummary.NearBoundaryMPCCount_0p5Hz, ...
        boundarySummary.NearBoundaryPowerFraction_0p5Hz, validation.ValidationPassed);
end

allSnapshotTable = vertcat(snapshotTables{:});
allMPCTable = vertcat(mpcTables{:});
allBoundarySummary = vertcat(boundarySummaryRows{:});
allSensitivityTable = vertcat(sensitivityTables{:});
allValidationTable = vertcat(validationRows{:});
[allBoundaryAuditSummary, allBoundaryCandidateRecords] = makeFullBoundaryAudit( ...
    cleanMPCData, excludedMPCData, configs, candidateBoundary_Hz, boundaryThresholds_Hz);

combinedFile = fullfile(processedRoot, 'phase4_1_pdp_doppler.mat');
save(combinedFile, 'allSnapshotTable', 'allMPCTable', 'allBoundarySummary', ...
    'allSensitivityTable', 'allValidationTable', 'scenarioResults', ...
    'allBoundaryAuditSummary', 'allBoundaryCandidateRecords', ...
    'candidateBoundary_Hz', 'boundaryThresholds_Hz', 'phase2Metadata', '-v7');

writetable(allSnapshotTable, fullfile(tableRoot, 'phase4_1_snapshot_pdp_doppler_features.csv'));
writetable(allMPCTable, fullfile(tableRoot, 'phase4_1_mpc_pdp_delay_doppler_records.csv'));
writetable(allBoundarySummary, fullfile(tableRoot, 'phase4_1_doppler_boundary_summary.csv'));
writetable(allSensitivityTable, fullfile(tableRoot, 'phase4_1_doppler_boundary_sensitivity.csv'));
writetable(allValidationTable, fullfile(tableRoot, 'phase4_1_validation_summary.csv'));
writetable(allBoundaryAuditSummary, fullfile(tableRoot, ...
    'phase4_1_doppler_boundary_audit_all_snapshots.csv'));
writetable(allBoundaryCandidateRecords, fullfile(tableRoot, ...
    'phase4_1_doppler_boundary_candidate_records_all.csv'));

makeComparisonFigure(allSnapshotTable, figureRoot);

fprintf('Phase 4.1 complete: %d clean Snapshots, %d MPC records.\n', ...
    height(allSnapshotTable), height(allMPCTable));
fprintf('Combined file: %s\n', combinedFile);
end

function [snapshotTable, mpcTable, boundarySummary, sensitivityTable, validation] = ...
    analyzeScenario(data, featureTable, config, boundary_Hz, thresholds_Hz)

if data.numSnapshots ~= height(featureTable)
    error('phase4_1_main:SnapshotCountMismatch', ...
        '%s clean MPC and feature row counts disagree.', config.scenario);
end

if data.numMPC ~= 15
    error('phase4_1_main:UnexpectedMPCCount', ...
        '%s does not contain 15 MPC per Snapshot.', config.scenario);
end
if any(~logical(featureTable.IncludedInCleanDataset)) || ...
        any(logical(featureTable.PotentialOutlier))
    error('phase4_1_main:NonCleanInput', ...
        '%s contains a non-clean or excluded row.', config.scenario);
end

n = data.numSnapshots;
m = data.numMPC;
totalPower = zeros(n, 1);
weightedMeanDoppler = zeros(n, 1);
weightedDopplerSpread = zeros(n, 1);
dopplerMin = zeros(n, 1);
dopplerMax = zeros(n, 1);
nearBoundaryCount = zeros(n, numel(thresholds_Hz));
nearBoundaryPowerFraction = zeros(n, numel(thresholds_Hz));
normalizedPathPower = zeros(n, m);
pathPower = zeros(n, m);
boundaryDistance = zeros(n, m);

mpcScenario = strings(n * m, 1);
mpcHeight = zeros(n * m, 1);
mpcSnapshot = zeros(n * m, 1);
mpcCleanRow = zeros(n * m, 1);
mpcDistance = zeros(n * m, 1);
mpcTime = zeros(n * m, 1);
mpcIndex = zeros(n * m, 1);
mpcAlphaReal = zeros(n * m, 1);
mpcAlphaImag = zeros(n * m, 1);
mpcPathPower = zeros(n * m, 1);
mpcNormalizedPower = zeros(n * m, 1);
mpcDelay = zeros(n * m, 1);
mpcDoppler = zeros(n * m, 1);
mpcAbsDoppler = zeros(n * m, 1);
mpcBoundaryDistance = zeros(n * m, 1);
mpcAtBoundary = false(n * m, 1);
mpcNear001 = false(n * m, 1);
mpcNear01 = false(n * m, 1);
mpcNear05 = false(n * m, 1);
mpcNear1 = false(n * m, 1);

for i = 1:n
    alpha = data.alpha(i, :).';
    delay_us = data.delay_us(i, :).';
    doppler_Hz = data.doppler_Hz(i, :).';
    if any(~isfinite(alpha)) || any(~isfinite(delay_us)) || any(~isfinite(doppler_Hz))
        error('phase4_1_main:NonFiniteMPC', ...
            '%s Snapshot %d contains a non-finite MPC value.', config.scenario, i);
    end

    p = abs(alpha).^2;
    pTotal = sum(p);
    if ~isfinite(pTotal) || pTotal <= 0
        error('phase4_1_main:InvalidPower', ...
            '%s Snapshot %d has invalid total power.', config.scenario, i);
    end

    totalPower(i) = pTotal;
    normalizedPathPower(i, :) = (p ./ pTotal).';
    pathPower(i, :) = p.';
    weightedMeanDoppler(i) = sum(p .* doppler_Hz) / pTotal;
    weightedDopplerSpread(i) = sqrt(sum(p .* ...
        (doppler_Hz - weightedMeanDoppler(i)).^2) / pTotal);
    dopplerMin(i) = min(doppler_Hz);
    dopplerMax(i) = max(doppler_Hz);
    boundaryDistance(i, :) = (boundary_Hz - abs(doppler_Hz)).';

    for q = 1:numel(thresholds_Hz)
        near = abs(boundaryDistance(i, :)) <= thresholds_Hz(q);
        nearBoundaryCount(i, q) = sum(near);
        nearBoundaryPowerFraction(i, q) = sum(p(near)) / pTotal;
    end

    rowStart = (i - 1) * m + 1;
    rowEnd = i * m;
    rows = rowStart:rowEnd;
    originalSnapshot = featureTable.SnapshotIndex(i);
    mpcScenario(rows) = config.scenario;
    mpcHeight(rows) = config.height_m;
    mpcSnapshot(rows) = originalSnapshot;
    mpcCleanRow(rows) = i;
    mpcDistance(rows) = featureTable.Distance_m(i);
    mpcTime(rows) = featureTable.Time_s(i);
    mpcIndex(rows) = (1:m).';
    mpcAlphaReal(rows) = real(alpha);
    mpcAlphaImag(rows) = imag(alpha);
    mpcPathPower(rows) = p;
    mpcNormalizedPower(rows) = p ./ pTotal;
    mpcDelay(rows) = delay_us;
    mpcDoppler(rows) = doppler_Hz;
    mpcAbsDoppler(rows) = abs(doppler_Hz);
    mpcBoundaryDistance(rows) = boundary_Hz - abs(doppler_Hz);
    mpcAtBoundary(rows) = abs(mpcBoundaryDistance(rows)) <= thresholds_Hz(1);
    mpcNear001(rows) = abs(mpcBoundaryDistance(rows)) <= 0.01;
    mpcNear01(rows) = abs(mpcBoundaryDistance(rows)) <= 0.1;
    mpcNear05(rows) = abs(mpcBoundaryDistance(rows)) <= 0.5;
    mpcNear1(rows) = abs(mpcBoundaryDistance(rows)) <= 1.0;
end

snapshotTable = table( ...
    repmat(config.scenario, n, 1), repmat(config.height_m, n, 1), ...
    featureTable.SnapshotIndex, featureTable.Distance_m, featureTable.Time_s, ...
    featureTable.NumValidMPCs, totalPower, 10 * log10(totalPower), ...
    featureTable.MeanDelay_us, featureTable.RMSDelaySpread_us, ...
    weightedMeanDoppler, weightedDopplerSpread, dopplerMin, dopplerMax, ...
    nearBoundaryCount(:, 1), nearBoundaryCount(:, 2), ...
    nearBoundaryCount(:, 3), nearBoundaryCount(:, 4), nearBoundaryCount(:, 5), ...
    nearBoundaryPowerFraction(:, 1), nearBoundaryPowerFraction(:, 2), ...
    nearBoundaryPowerFraction(:, 3), nearBoundaryPowerFraction(:, 4), ...
    nearBoundaryPowerFraction(:, 5), ...
    repmat("measured_MPC_derived", n, 1), ...
    'VariableNames', {'Scenario', 'FlightHeight_m', 'SnapshotIndex', ...
    'Distance_m', 'Time_s', 'NumValidMPCs', 'TotalMultipathPower_linear', ...
    'TotalMultipathPower_dB', 'MeanDelay_us', 'RMSDelaySpread_us', ...
    'PowerWeightedMeanDoppler_Hz', 'PowerWeightedDopplerSpread_Hz', ...
    'DopplerMin_Hz', 'DopplerMax_Hz', 'NearBoundaryMPCCount_0p001Hz', ...
    'NearBoundaryMPCCount_0p01Hz', 'NearBoundaryMPCCount_0p1Hz', ...
    'NearBoundaryMPCCount_0p5Hz', 'NearBoundaryMPCCount_1Hz', ...
    'NearBoundaryPowerFraction_0p001Hz', 'NearBoundaryPowerFraction_0p01Hz', ...
    'NearBoundaryPowerFraction_0p1Hz', 'NearBoundaryPowerFraction_0p5Hz', ...
    'NearBoundaryPowerFraction_1Hz', 'DataOrigin'});

mpcTable = table(mpcScenario, mpcHeight, mpcSnapshot, mpcCleanRow, ...
    mpcDistance, mpcTime, mpcIndex, mpcAlphaReal, mpcAlphaImag, ...
    mpcPathPower, mpcNormalizedPower, mpcDelay, mpcDoppler, mpcAbsDoppler, ...
    mpcBoundaryDistance, mpcAtBoundary, mpcNear001, mpcNear01, mpcNear05, ...
    mpcNear1, repmat("measured_MPC_derived", n * m, 1), ...
    'VariableNames', {'Scenario', 'FlightHeight_m', 'SnapshotIndex', ...
    'CleanRowIndex', 'Distance_m', 'Time_s', 'MPCIndex', 'AlphaReal', ...
    'AlphaImag', 'PathPower_linear', 'NormalizedPathPower', 'Delay_us', ...
    'Doppler_Hz', 'AbsDoppler_Hz', 'DistanceTo75HzBoundary_Hz', ...
    'AtBoundary_0p001Hz', 'NearBoundary_0p01Hz', 'NearBoundary_0p1Hz', ...
    'NearBoundary_0p5Hz', 'NearBoundary_1Hz', 'DataOrigin'});

candidateMask = abs(mpcTable.DistanceTo75HzBoundary_Hz) <= thresholds_Hz(4);
allPower = sum(mpcTable.PathPower_linear);
nearPower = sum(mpcTable.PathPower_linear(candidateMask));
boundarySummary = table( ...
    config.scenario, config.height_m, n, n * m, ...
    max(abs(mpcTable.Doppler_Hz)), min(mpcTable.DistanceTo75HzBoundary_Hz), ...
    sum(abs(mpcTable.Doppler_Hz) > boundary_Hz), ...
    sum(mpcTable.AtBoundary_0p001Hz), sum(mpcTable.NearBoundary_0p01Hz), ...
    sum(mpcTable.NearBoundary_0p1Hz), sum(mpcTable.NearBoundary_0p5Hz), ...
    sum(mpcTable.NearBoundary_1Hz), ...
    sum(any(abs(data.doppler_Hz) >= boundary_Hz - thresholds_Hz(4), 2)), ...
    nearPower / allPower, ...
    sum(mpcTable.Doppler_Hz >= boundary_Hz - thresholds_Hz(4)), ...
    sum(mpcTable.Doppler_Hz <= -boundary_Hz + thresholds_Hz(4)), ...
    weightedAggregateMean(data.alpha, data.doppler_Hz), ...
    weightedAggregateSpread(data.alpha, data.doppler_Hz), ...
    "candidate_boundary_not_confirmed", ...
    'VariableNames', {'Scenario', 'FlightHeight_m', 'CleanSnapshots', ...
    'MPCRecords', 'MaxAbsDoppler_Hz', 'MinimumDistanceTo75HzBoundary_Hz', ...
    'OutOfRangeMPCCount', 'AtBoundaryMPCCount_0p001Hz', ...
    'NearBoundaryMPCCount_0p01Hz', 'NearBoundaryMPCCount_0p1Hz', ...
    'NearBoundaryMPCCount_0p5Hz', 'NearBoundaryMPCCount_1Hz', ...
    'NearBoundarySnapshotCount_0p5Hz', 'NearBoundaryPowerFraction_0p5Hz', ...
    'PositiveBoundaryMPCCount_0p5Hz', 'NegativeBoundaryMPCCount_0p5Hz', ...
    'AggregatePowerWeightedMeanDoppler_Hz', ...
    'AggregatePowerWeightedDopplerSpread_Hz', 'BoundaryInterpretation'});

sensitivityRows = cell(numel(thresholds_Hz), 1);
for q = 1:numel(thresholds_Hz)
    threshold = thresholds_Hz(q);
    near = abs(abs(data.doppler_Hz) - boundary_Hz) <= threshold;
    originalMean = zeros(n, 1);
    originalSpread = zeros(n, 1);
    maskedMean = NaN(n, 1);
    maskedSpread = NaN(n, 1);
    for i = 1:n
        p = abs(data.alpha(i, :)).^2;
        nu = data.doppler_Hz(i, :);
        originalMean(i) = sum(p .* nu) / sum(p);
        originalSpread(i) = sqrt(sum(p .* (nu - originalMean(i)).^2) / sum(p));
        keep = ~near(i, :);
        if any(keep)
            pk = p(keep);
            nuk = nu(keep);
            maskedMean(i) = sum(pk .* nuk) / sum(pk);
            maskedSpread(i) = sqrt(sum(pk .* (nuk - maskedMean(i)).^2) / sum(pk));
        end
    end
    aggregateMeanMasked = weightedAggregateMeanMasked(data.alpha, data.doppler_Hz, near);
    aggregateSpreadMasked = weightedAggregateSpreadMasked(data.alpha, data.doppler_Hz, near);
    sensitivityRows{q} = table(config.scenario, config.height_m, threshold, ...
        sum(near(:)), sum(any(near, 2)), sum(abs(data.alpha(near)).^2) / ...
        sum(abs(data.alpha(:)).^2), weightedAggregateMean(data.alpha, data.doppler_Hz), ...
        aggregateMeanMasked, weightedAggregateSpread(data.alpha, data.doppler_Hz), ...
        aggregateSpreadMasked, mean(abs(maskedMean - originalMean), 'omitnan'), ...
        max(abs(maskedMean - originalMean), [], 'omitnan'), ...
        mean(abs(maskedSpread - originalSpread), 'omitnan'), ...
        max(abs(maskedSpread - originalSpread), [], 'omitnan'), ...
        'VariableNames', {'Scenario', 'FlightHeight_m', 'BoundaryThreshold_Hz', ...
        'CandidateMPCCount', 'CandidateSnapshotCount', 'CandidatePowerFraction', ...
        'OriginalAggregateMeanDoppler_Hz', 'MaskedAggregateMeanDoppler_Hz', ...
        'OriginalAggregateDopplerSpread_Hz', 'MaskedAggregateDopplerSpread_Hz', ...
        'MeanAbsSnapshotMeanChange_Hz', 'MaxAbsSnapshotMeanChange_Hz', ...
        'MeanAbsSnapshotSpreadChange_Hz', 'MaxAbsSnapshotSpreadChange_Hz'});
end
sensitivityTable = vertcat(sensitivityRows{:});

powerFormulaError = max(abs(totalPower - featureTable.TotalMultipathPower_linear));
normalizedSumError = max(abs(sum(normalizedPathPower, 2) - 1));
meanInRange = all(weightedMeanDoppler >= dopplerMin & weightedMeanDoppler <= dopplerMax);
spreadNonnegative = all(weightedDopplerSpread >= 0);
finiteCheck = all(isfinite(totalPower)) && all(isfinite(weightedMeanDoppler)) && ...
    all(isfinite(weightedDopplerSpread)) && all(isfinite(mpcTable.Delay_us)) && ...
    all(isfinite(mpcTable.Doppler_Hz));
validation = table(config.scenario, config.height_m, n, m, ...
    all(logical(featureTable.IncludedInCleanDataset)), ...
    ~any(logical(featureTable.PotentialOutlier)), ...
    all(featureTable.NumValidMPCs == m), powerFormulaError, normalizedSumError, ...
    meanInRange, spreadNonnegative, finiteCheck, ...
    powerFormulaError < 1e-12 && normalizedSumError < 1e-12 && ...
    meanInRange && spreadNonnegative && finiteCheck, ...
    "measured_MPC_derived", ...
    'VariableNames', {'Scenario', 'FlightHeight_m', 'CleanSnapshots', ...
    'MPCPerSnapshot', 'AllRowsClean', 'NoPotentialOutliers', ...
    'AllSnapshotsHave15MPC', 'MaxPowerFormulaError', ...
    'MaxNormalizedPDPsumError', 'WeightedMeanDopplerInMPCRange', ...
    'DopplerSpreadNonnegative', 'AllFinite', 'ValidationPassed', 'DataOrigin'});
end

function [summaryTable, candidateTable] = makeFullBoundaryAudit( ...
    cleanMPCData, excludedMPCData, configs, boundary_Hz, thresholds_Hz)

summaryRows = cell(numel(configs) * 2, 1);
candidateRows = cell(numel(configs) * 2, 1);
rowNumber = 0;
candidateNumber = 0;
for k = 1:numel(configs)
    for statusIndex = 1:2
        if statusIndex == 1
            data = cleanMPCData{k};
            status = "clean";
        else
            data = excludedMPCData{k};
            status = "excluded";
        end
        rowNumber = rowNumber + 1;
        nu = data.doppler_Hz;
        p = abs(data.alpha).^2;
        boundaryDistance = boundary_Hz - abs(nu);
        candidate05 = abs(boundaryDistance) <= thresholds_Hz(4);
        summaryRows{rowNumber} = table(configs(k).scenario, configs(k).height_m, ...
            status, data.numSnapshots, numel(nu), max(abs(nu(:))), ...
            sum(abs(boundaryDistance(:)) <= thresholds_Hz(1)), ...
            sum(abs(boundaryDistance(:)) <= thresholds_Hz(2)), ...
            sum(abs(boundaryDistance(:)) <= thresholds_Hz(3)), ...
            sum(candidate05(:)), sum(abs(boundaryDistance(:)) <= thresholds_Hz(5)), ...
            sum(candidate05(:)) / numel(nu), ...
            sum(p(candidate05)) / sum(p(:)), ...
            'VariableNames', {'Scenario', 'FlightHeight_m', 'DatasetStatus', ...
            'SnapshotCount', 'MPCRecords', 'MaxAbsDoppler_Hz', ...
            'AtBoundaryMPCCount_0p001Hz', 'NearBoundaryMPCCount_0p01Hz', ...
            'NearBoundaryMPCCount_0p1Hz', 'NearBoundaryMPCCount_0p5Hz', ...
            'NearBoundaryMPCCount_1Hz', 'NearBoundaryMPCFraction_0p5Hz', ...
            'NearBoundaryPowerFraction_0p5Hz'});

        [snapshotIndex, mpcIndex] = find(candidate05);
        if ~isempty(snapshotIndex)
            count = numel(snapshotIndex);
            rows = candidateNumber + (1:count);
            candidateNumber = candidateNumber + count;
            candidateScenario = repmat(configs(k).scenario, count, 1);
            candidateStatus = repmat(status, count, 1);
            candidateSnapshot = data.originalSnapshotIndex(snapshotIndex);
            candidateDistance = data.snapshotDistance_m(snapshotIndex);
            candidateTime = data.snapshotTime_s(snapshotIndex);
            linearIndex = sub2ind(size(nu), snapshotIndex, mpcIndex);
            candidateRows{rowNumber} = table(candidateScenario, candidateStatus, ...
                repmat(configs(k).height_m, count, 1), candidateSnapshot, ...
                candidateDistance, candidateTime, mpcIndex, ...
                abs(data.alpha(linearIndex)).^2, ...
                abs(data.alpha(linearIndex)).^2 ./ sum(p(snapshotIndex, :), 2), ...
                data.delay_us(linearIndex), nu(linearIndex), ...
                boundaryDistance(linearIndex), ...
                abs(boundaryDistance(linearIndex)) <= thresholds_Hz(1), ...
                'VariableNames', {'Scenario', 'DatasetStatus', 'FlightHeight_m', ...
                'SnapshotIndex', 'Distance_m', 'Time_s', 'MPCIndex', ...
                'PathPower_linear', 'NormalizedPathPower', 'Delay_us', ...
                'Doppler_Hz', 'DistanceTo75HzBoundary_Hz', ...
                'AtBoundary_0p001Hz'});
            candidateRows{rowNumber}.RowNumber = rows.';
            candidateRows{rowNumber} = movevars(candidateRows{rowNumber}, ...
                'RowNumber', 'Before', 1);
        else
            candidateRows{rowNumber} = table();
        end
    end
end
summaryTable = vertcat(summaryRows{:});
nonEmpty = ~cellfun(@isempty, candidateRows);
if any(nonEmpty)
    candidateTable = vertcat(candidateRows{nonEmpty});
else
    candidateTable = table();
end
end

function meanValue = weightedAggregateMean(alpha, doppler)
p = abs(alpha).^2;
meanValue = sum(p(:) .* doppler(:)) / sum(p(:));
end

function spreadValue = weightedAggregateSpread(alpha, doppler)
p = abs(alpha).^2;
meanValue = sum(p(:) .* doppler(:)) / sum(p(:));
spreadValue = sqrt(sum(p(:) .* (doppler(:) - meanValue).^2) / sum(p(:)));
end

function meanValue = weightedAggregateMeanMasked(alpha, doppler, mask)
p = abs(alpha).^2;
keep = ~mask;
meanValue = sum(p(keep) .* doppler(keep)) / sum(p(keep));
end

function spreadValue = weightedAggregateSpreadMasked(alpha, doppler, mask)
p = abs(alpha).^2;
keep = ~mask;
pk = p(keep);
nuk = doppler(keep);
meanValue = sum(pk .* nuk) / sum(pk);
spreadValue = sqrt(sum(pk .* (nuk - meanValue).^2) / sum(pk));
end

function makeScenarioFigures(snapshotTable, mpcTable, boundarySummary, boundary_Hz, figureRoot, stem)
[distance, order] = sort(snapshotTable.Distance_m);
meanDoppler = snapshotTable.PowerWeightedMeanDoppler_Hz(order);
spreadDoppler = snapshotTable.PowerWeightedDopplerSpread_Hz(order);

fig = figure('Visible', 'off', 'Color', 'w');
tiledlayout(2, 1, 'TileSpacing', 'compact');
nexttile;
plot(distance, meanDoppler, 'o-', 'LineWidth', 1.1, 'MarkerSize', 4);
hold on;
yline(boundary_Hz, 'r--');
yline(-boundary_Hz, 'r--');
grid on;
xlabel('Horizontal distance d (m)');
ylabel('Power-weighted mean Doppler (Hz)');
title(string(snapshotTable.Scenario(1)) + ' - clean Snapshot Doppler mean');

nexttile;
plot(distance, spreadDoppler, 'o-', 'LineWidth', 1.1, 'MarkerSize', 4);
grid on;
xlabel('Horizontal distance d (m)');
ylabel('Power-weighted Doppler spread (Hz)');
title(sprintf('Doppler spread; %d MPC within 0.5 Hz of +/-75 Hz', ...
    boundarySummary.NearBoundaryMPCCount_0p5Hz));
outputStem = fullfile(figureRoot, stem + '_doppler_descriptive');
exportgraphics(fig, string(outputStem) + '.png', 'Resolution', 200);
savefig(fig, string(outputStem) + '.fig');
close(fig);

fig = figure('Visible', 'off', 'Color', 'w');
scatter(mpcTable.Distance_m, mpcTable.Delay_us, 16, ...
    10 * log10(mpcTable.NormalizedPathPower), 'filled');
grid on;
xlabel('Horizontal distance d (m)');
ylabel('MPC delay (microseconds)');
cb = colorbar;
cb.Label.String = 'Normalized MPC power (dB)';
title(string(snapshotTable.Scenario(1)) + ' - normalized PDP point cloud');
outputStem = fullfile(figureRoot, stem + '_normalized_pdp_vs_distance');
exportgraphics(fig, string(outputStem) + '.png', 'Resolution', 200);
savefig(fig, string(outputStem) + '.fig');
close(fig);

fig = figure('Visible', 'off', 'Color', 'w');
scatter(mpcTable.Delay_us, mpcTable.Doppler_Hz, 18, ...
    10 * log10(mpcTable.PathPower_linear), 'filled', ...
    'DisplayName', 'MPC records');
hold on;
yline(boundary_Hz, 'r--', 'DisplayName', '+75 Hz candidate boundary');
yline(-boundary_Hz, 'r--', 'DisplayName', '-75 Hz candidate boundary');
grid on;
xlabel('MPC delay (microseconds)');
ylabel('MPC Doppler frequency (Hz)');
cb = colorbar;
cb.Label.String = 'MPC power (dB, relative)';
title(string(snapshotTable.Scenario(1)) + ' - Delay-Doppler MPC point cloud');
legend('Location', 'best');
outputStem = fullfile(figureRoot, stem + '_delay_doppler_point_cloud');
exportgraphics(fig, string(outputStem) + '.png', 'Resolution', 200);
savefig(fig, string(outputStem) + '.fig');
close(fig);
end

function makeComparisonFigure(snapshotTable, figureRoot)
fig = figure('Visible', 'off', 'Color', 'w');
tiledlayout(2, 1, 'TileSpacing', 'compact');
scenarios = ["Scenario I", "Scenario II"];
colors = [0.00, 0.45, 0.74; 0.85, 0.33, 0.10];
for k = 1:numel(scenarios)
    nexttile(k);
    mask = string(snapshotTable.Scenario) == scenarios(k);
    T = snapshotTable(mask, :);
    [distance, order] = sort(T.Distance_m);
    yyaxis left;
    plot(distance, T.PowerWeightedMeanDoppler_Hz(order), 'o-', ...
        'Color', colors(k, :), 'LineWidth', 1.1, 'MarkerSize', 4);
    ylabel('Mean Doppler (Hz)');
    yyaxis right;
    plot(distance, T.PowerWeightedDopplerSpread_Hz(order), 's--', ...
        'Color', colors(k, :) * 0.65, 'LineWidth', 1.1, 'MarkerSize', 4);
    ylabel('Doppler spread (Hz)');
    grid on;
    xlabel('Horizontal distance d (m)');
    title(scenarios(k) + ' - clean Doppler descriptive statistics');
end
outputStem = fullfile(figureRoot, 'scenario_comparison_doppler_descriptive');
exportgraphics(fig, string(outputStem) + '.png', 'Resolution', 200);
savefig(fig, string(outputStem) + '.fig');
close(fig);
end

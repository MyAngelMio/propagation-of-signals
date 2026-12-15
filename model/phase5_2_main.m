function results = phase5_2_main(projectRoot)
%PHASE5_2_MAIN Run Phase 5.2 deterministic reconstruction validation/plots.
%
% This phase uses only clean measured MPC data. It does not generate random
% channel coefficients and does not apply the Phase 3 large-scale gain.

arguments
    projectRoot (1,1) string = string(fileparts(fileparts(mfilename('fullpath'))))
end

modelRoot = string(fileparts(mfilename('fullpath')));
addpath(modelRoot);
addpath(fullfile(projectRoot, 'src'));

outputRoot = fullfile(projectRoot, 'phase5_2');
figureRoot = fullfile(outputRoot, 'figures');
resultRoot = fullfile(outputRoot, 'results');
if ~isfolder(figureRoot), mkdir(figureRoot); end
if ~isfolder(resultRoot), mkdir(resultRoot); end

parameters = channelModelParameters(projectRoot);
datasets = cell(2, 1);
for k = 1:numel(parameters.scenarioIds)
    datasets{k} = loadCleanMPCData(parameters.scenarioIds(k), projectRoot);
end
inputValidation = validateModelInputs(parameters, datasets);
if ~inputValidation.ok
    error('phase5_2_main:InputValidationFailed', '%s', strjoin(inputValidation.errors, ' | '));
end

% Basic reconstruction at u=0, f=0 for every clean Snapshot.
zeroRows = cell(2, 1);
zeroError = zeros(2, 1);
zeroFinite = false(2, 1);
for k = 1:2
    data = datasets{k};
    n = data.numSnapshots;
    zeroTable = table('Size', [n 12], ...
        'VariableTypes', {'string','double','double','double','double','double', ...
        'double','double','double','double','double','string'}, ...
        'VariableNames', {'Scenario','CleanSnapshotRow','OriginalSnapshotIndex', ...
        'Distance_m','MeasurementTime_s','H_Real','H_Imag','Envelope_R', ...
        'Power_linear','ReferenceSum_Real','ReferenceSum_Imag','DataOrigin'});
    maxErr = 0;
    for row = 1:n
        [channel, diagnostics] = reconstructChannel(data, row, 0, 0);
        referenceH = sum(data.alpha(row, :));
        maxErr = max(maxErr, abs(channel.frequencyResponse(1, 1) - referenceH));
        zeroTable(row, :) = {channel.scenarioId, row, channel.originalSnapshotIndex, ...
            channel.distance_m, channel.measurementTime_s, real(channel.frequencyResponse), ...
            imag(channel.frequencyResponse), channel.envelope, channel.power_linear, ...
            real(referenceH), imag(referenceH), diagnostics.dataOrigin};
    end
    zeroRows{k} = zeroTable;
    zeroError(k) = maxErr;
    zeroFinite(k) = all(isfinite(zeroTable.H_Real)) && all(isfinite(zeroTable.H_Imag)) && ...
        all(isfinite(zeroTable.Power_linear)) && all(zeroTable.Power_linear >= 0);
end
zeroTableAll = vertcat(zeroRows{:});
writetable(zeroTableAll, fullfile(resultRoot, 'phase5_2_zero_time_zero_frequency.csv'));

% Representative Snapshot: nearest to the scenario median distance.
representativeRows = zeros(2, 1);
representative = cell(2, 1);
representativeDiagnostics = cell(2, 1);
independentErrors = zeros(2, 4);
for k = 1:2
    data = datasets{k};
    [~, representativeRows(k)] = min(abs(data.snapshotDistance_m - median(data.snapshotDistance_m)));
    times = [-5e-3; 0; 5e-3];
    frequencies = linspace(-5e6, 5e6, 401);
    [channel, diagnostics] = reconstructChannel(data, representativeRows(k), times, frequencies);
    representative{k} = channel;
    representativeDiagnostics{k} = diagnostics;

    testPairs = [0, 0; 0, 1.25e6; 2.5e-3, 0; 2.5e-3, 1.25e6];
    for q = 1:size(testPairs, 1)
        u = testPairs(q, 1);
        f = testPairs(q, 2);
        [testChannel, ~] = reconstructChannel(data, representativeRows(k), u, f);
        alpha = data.alpha(representativeRows(k), :).';
        tau = data.tau_s(representativeRows(k), :).';
        nu = data.nu_Hz(representativeRows(k), :).';
        independentH = sum(alpha .* exp(1i * 2 * pi * nu * u) .* exp(-1i * 2 * pi * f * tau));
        independentErrors(k, q) = abs(testChannel.frequencyResponse - independentH);
    end
end
save(fullfile(resultRoot, 'phase5_2_representative_responses.mat'), ...
    'representative', 'representativeDiagnostics', 'representativeRows', ...
    'independentErrors', '-v7');

% Figure 1: discrete PDP for one representative Snapshot in each scenario.
fig = figure('Visible', 'off', 'Color', 'w');
tiledlayout(2, 1, 'TileSpacing', 'compact');
for k = 1:2
    nexttile;
    c = representative{k};
    stem(c.pathDelay_us, abs(c.alpha).^2, 'filled', 'MarkerSize', 3);
    grid on;
    xlabel('MPC delay (\mus)');
    ylabel('Path power (linear)');
    title(sprintf('%s, clean row %d, original Snapshot %d: discrete PDP', ...
        c.scenarioId, c.cleanSnapshotRow, c.originalSnapshotIndex));
end
exportgraphics(fig, fullfile(figureRoot, 'phase5_2_representative_discrete_pdp.png'), 'Resolution', 200);
savefig(fig, fullfile(figureRoot, 'phase5_2_representative_discrete_pdp.fig'));
close(fig);

% Figure 2: raw amplitude frequency response at several local times.
fig = figure('Visible', 'off', 'Color', 'w');
tiledlayout(2, 1, 'TileSpacing', 'compact');
for k = 1:2
    nexttile;
    c = representative{k};
    plot(c.frequencyOffset_Hz / 1e6, c.envelope.', 'LineWidth', 1.0);
    grid on;
    xlabel('Frequency offset f (MHz)');
    ylabel('|H(u,f)|');
    title(sprintf('%s, raw measured alpha, frequency response', c.scenarioId));
    legend(compose('u = %.1f ms', c.localTime_s * 1e3), 'Location', 'best');
end
exportgraphics(fig, fullfile(figureRoot, 'phase5_2_frequency_response_magnitude.png'), 'Resolution', 200);
savefig(fig, fullfile(figureRoot, 'phase5_2_frequency_response_magnitude.fig'));
close(fig);

% Figure 3: envelope versus local time at f=0, with no temporal sampling
% interpretation as a measured time series.
fig = figure('Visible', 'off', 'Color', 'w');
tiledlayout(2, 1, 'TileSpacing', 'compact');
for k = 1:2
    data = datasets{k};
    localTime = linspace(-20e-3, 20e-3, 801).';
    c = reconstructChannel(data, representativeRows(k), localTime, 0);
    nexttile;
    plot(localTime * 1e3, c.envelope, 'LineWidth', 1.0);
    grid on;
    xlabel('Local time u (ms)');
    ylabel('|H(u,0)|');
    title(sprintf('%s, clean row %d: model-evaluated local-time envelope', ...
        c.scenarioId, c.cleanSnapshotRow));
end
exportgraphics(fig, fullfile(figureRoot, 'phase5_2_local_time_envelope.png'), 'Resolution', 200);
savefig(fig, fullfile(figureRoot, 'phase5_2_local_time_envelope.fig'));
close(fig);

validation = struct();
validation.ok = all(zeroError <= 1e-12) && all(zeroFinite) && all(independentErrors(:) <= 1e-12);
validation.zeroTimeZeroFrequencyMaxError = zeroError;
validation.zeroTimeZeroFrequencyFinite = zeroFinite;
validation.independentFormulaErrors = independentErrors;
validation.representativeRows_clean = representativeRows;
validation.representativeOriginalSnapshotIndex = [representative{1}.originalSnapshotIndex; representative{2}.originalSnapshotIndex];
validation.cleanSnapshotCounts = cellfun(@(x) x.numSnapshots, datasets).';
validation.mpcPerSnapshot = cellfun(@(x) x.numMPC, datasets).';
validation.noLargeScaleGainApplied = all(cellfun(@(x) ~x.appliedLargeScaleGain, representativeDiagnostics));
validation.noNormalizationApplied = all(cellfun(@(x) ~x.normalizationApplied, representativeDiagnostics));
validation.noRandomPhaseApplied = all(cellfun(@(x) ~x.randomPhaseAdded, representativeDiagnostics));
validation.dataOrigin = "clean measured MPC data";
save(fullfile(resultRoot, 'phase5_2_validation.mat'), 'validation', '-v7');

if ~validation.ok
    error('phase5_2_main:ValidationFailed', 'Phase 5.2 validation failed.');
end

results = struct();
results.parameters = parameters;
results.validation = validation;
results.representativeRows = representativeRows;
results.outputRoot = outputRoot;
fprintf('Phase 5.2 validation passed.\n');
fprintf('Zero-time/zero-frequency max errors: Scenario I %.3g, Scenario II %.3g.\n', ...
    zeroError(1), zeroError(2));
fprintf('Representative clean rows: Scenario I %d (original %d), Scenario II %d (original %d).\n', ...
    representativeRows(1), representative{1}.originalSnapshotIndex, ...
    representativeRows(2), representative{2}.originalSnapshotIndex);
fprintf('Outputs: %s\n', outputRoot);
end

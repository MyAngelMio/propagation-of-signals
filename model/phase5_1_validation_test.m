function report = phase5_1_validation_test(projectRoot)
%PHASE5_1_VALIDATION_TEST Execute the Phase 5.1 interface checks.

arguments
    projectRoot (1,1) string = string(fileparts(fileparts(mfilename('fullpath'))))
end

modelRoot = string(fileparts(mfilename('fullpath')));
addpath(modelRoot);
parameters = channelModelParameters(projectRoot);

datasets = cell(2, 1);
for k = 1:numel(parameters.scenarioIds)
    datasets{k} = loadCleanMPCData(parameters.scenarioIds(k), projectRoot);
end

validation = validateModelInputs(parameters, datasets);
if ~validation.ok
    error('phase5_1_validation_test:ValidationFailed', ...
        'Phase 5.1 validation failed: %s', strjoin(validation.errors, ' | '));
end

% Negative test: the validator must reject a missing/invalid canonical delay.
bad = datasets;
bad{1}.tau_s(1,1) = NaN;
mustReject(parameters,bad,"tau_s must be finite");
negativeTestPassed = true;
bad = datasets;
bad{2}.scenarioId = bad{1}.scenarioId;
mustReject(parameters,bad,"each scenario exactly once");
mustReject(parameters,{datasets{1},datasets{1}},"each scenario exactly once");
badP = parameters;
badP.scenarios(2).scenarioId = badP.scenarios(1).scenarioId;
mustReject(badP,datasets,"Parameter scenario IDs must be unique");
bad = datasets;
bad{2}.snapshotIndex(1) = NaN;
mustReject(parameters,bad,"finite positive integers");
bad = datasets;
bad{2}.snapshotIndex(1) = 999;
mustReject(parameters,bad,"does not match featureRows");
badP = parameters;
badP.scenarios(1).largeScale.slope_dB_per_decade = 0;
mustReject(badP,datasets,"large-scale slope");
badP = parameters;
badP.scenarios(1).largeScale.interceptEffectiveLoss_dB = Inf;
mustReject(badP,datasets,"large-scale intercept");
badP = parameters;
badP.scenarios(1).distanceRange_m = [1 2];
mustReject(badP,datasets,"distance range");

report = struct();
report.ok = true;
report.schemaVersion = parameters.schemaVersion;
report.scenarios = parameters.scenarioIds;
report.snapshotCounts = cellfun(@(x) x.numSnapshots, datasets).';
report.mpcPerSnapshot = cellfun(@(x) x.numMPC, datasets).';
report.tauConversionMaxError_s = cellfun(@(x) ...
    max(abs(x.tau_s - x.tau_us .* 1e-6), [], 'all'), datasets).';
report.alphaComplex = cellfun(@(x) ~isreal(x.alpha), datasets).';
report.sourceFilesExist = cellfun(@(x) isfile(x.source.rawMATFile), datasets).';
report.validatorChecks = validation;
report.negativeInvalidTauTestPassed = negativeTestPassed;
report.negativeChecksPassed = 9;

fprintf('Phase 5.1 validation passed.\n');
for k = 1:numel(datasets)
    d = datasets{k};
    fprintf('%s: %d Snapshots x %d MPC; tau conversion max error %.3g s; alpha complex=%d.\n', ...
        d.scenarioId, d.numSnapshots, d.numMPC, report.tauConversionMaxError_s(k), report.alphaComplex(k));
end
fprintf('Specific negative checks passed: %d.\n', report.negativeChecksPassed);
end

function mustReject(p,d,reason)
v = validateModelInputs(p,d);
assert(~v.ok && any(contains(v.errors,reason)), ...
    'phase5_1:WrongReason','Expected validation error containing %s',reason);
end

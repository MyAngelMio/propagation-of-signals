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
negativeData = datasets{1};
negativeData.tau_s(1, 1) = NaN;
negativeValidation = validateModelInputs(parameters, negativeData);
negativeTestPassed = ~negativeValidation.ok;
if ~negativeTestPassed
    error('phase5_1_validation_test:NegativeTestFailed', ...
        'Validator did not reject an invalid tau_s value.');
end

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

fprintf('Phase 5.1 validation passed.\\n');
for k = 1:numel(datasets)
    d = datasets{k};
    fprintf('%s: %d Snapshots x %d MPC; tau conversion max error %.3g s; alpha complex=%d.\\n', ...
        d.scenarioId, d.numSnapshots, d.numMPC, report.tauConversionMaxError_s(k), report.alphaComplex(k));
end
fprintf('Negative invalid-tau test passed: %d.\\n', negativeTestPassed);
end

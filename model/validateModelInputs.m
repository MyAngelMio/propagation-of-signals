function validation = validateModelInputs(parameters, scenarioData)
%VALIDATEMODELINPUTS Validate Phase 5.1 parameter and clean-data contracts.

arguments
    parameters (1,1) struct
    scenarioData
end

if iscell(scenarioData)
    dataList = scenarioData;
elseif isstruct(scenarioData)
    dataList = num2cell(scenarioData(:));
else
    error('validateModelInputs:InvalidDataContainer', 'scenarioData must be a struct or cell array of structs.');
end

errors = strings(0, 1);
warnings = strings(0, 1);
checks = struct();
checks.scenarioCount = numel(dataList);
checks.scenarioResults = cell(numel(dataList), 1);
seen = strings(0,1);

if ~isfield(parameters, 'scenarios') || ~isstruct(parameters.scenarios) || ...
        ~isfield(parameters.scenarios,'scenarioId')
    errors(end + 1) = "parameters.scenarios is missing or invalid."; %#ok<AGROW>
    parameters.scenarios = struct([]);
else
    ids = string({parameters.scenarios.scenarioId});
    if ~isfield(parameters,'scenarioIds') || ~isequal(sort(ids(:)),["Scenario I";"Scenario II"]) || ...
            ~isequal(string(parameters.scenarioIds(:)),ids(:))
        errors(end+1,1) = "Parameter scenario IDs must be unique and match scenarioIds.";
    end
    if numel(parameters.scenarios) ~= numel(dataList)
        errors(end + 1) = "Number of data scenarios does not match number of parameter scenarios."; %#ok<AGROW>
    end
end

for k = 1:numel(dataList)
    data = dataList{k};
    localErrors = strings(0, 1);
    if ~isstruct(data) || ~isscalar(data)
        localErrors(end + 1) = "Scenario data is not a struct."; %#ok<AGROW>
        checks.scenarioResults{k} = makeLocalResult(false, localErrors);
        errors = [errors(:); localErrors(:)]; %#ok<AGROW>
        continue;
    end

    required = {'scenarioId', 'numSnapshots', 'numMPC', 'snapshotIndex', ...
        'distance_m', 'time_s', 'alpha', 'tau_us', 'tau_s', 'nu_Hz','featureRows'};
    for j = 1:numel(required)
        if ~isfield(data, required{j})
            localErrors(end + 1) = "Missing data field: " + required{j}; %#ok<AGROW>
        end
    end
    if ~isempty(localErrors)
        checks.scenarioResults{k} = makeLocalResult(false, localErrors);
        errors = [errors(:); localErrors(:)]; %#ok<AGROW>
        continue;
    end

    if ~isscalar(string(data.scenarioId)) || ismissing(string(data.scenarioId))
        errors(end+1,1) = "Invalid data scenario ID.";
        continue
    end
    seen(end+1,1) = string(data.scenarioId);
    I = double(data.numSnapshots);
    N = double(data.numMPC);
    if ~isscalar(I) || I ~= floor(I) || I < 1
        localErrors(end + 1) = "numSnapshots must be a positive integer."; %#ok<AGROW>
    end
    if ~isscalar(N) || N ~= floor(N) || N ~= 15
        localErrors(end + 1) = "numMPC must equal the measured 15 MPC per Snapshot."; %#ok<AGROW>
    end
    expectedSize = [I N];
    matrixFields = {'distance_m', 'time_s', 'alpha', 'tau_us', 'tau_s', 'nu_Hz'};
    for j = 1:numel(matrixFields)
        fieldName = matrixFields{j};
        if ~isnumeric(data.(fieldName)) || ~isequal(size(data.(fieldName)), expectedSize)
            localErrors(end + 1) = fieldName + " must be a numeric [numSnapshots x numMPC] matrix."; %#ok<AGROW>
        end
    end
    if ~isnumeric(data.snapshotIndex) || ~isequal(size(data.snapshotIndex), [I 1])
        localErrors(end + 1) = "snapshotIndex must be a [numSnapshots x 1] vector."; %#ok<AGROW>
    elseif ~isreal(data.snapshotIndex) || any(~isfinite(data.snapshotIndex) | ...
            data.snapshotIndex<1 | data.snapshotIndex~=fix(data.snapshotIndex))
        localErrors(end+1) = "snapshotIndex must contain finite positive integers.";
    elseif ~istable(data.featureRows) || ~all(ismember({'Scenario','SnapshotIndex'}, ...
            data.featureRows.Properties.VariableNames)) || ...
            ~isequal(data.snapshotIndex,data.featureRows.SnapshotIndex) || ...
            ~all(string(data.featureRows.Scenario)==string(data.scenarioId))
        localErrors(end+1) = "snapshotIndex or scenario does not match featureRows.";
    end

    if isempty(localErrors)
        if ~isreal(data.distance_m) || any(~isfinite(data.distance_m), 'all') || any(data.distance_m <= 0, 'all')
            localErrors(end + 1) = "distance_m must be finite positive real values in metres."; %#ok<AGROW>
        end
        if ~isreal(data.time_s) || any(~isfinite(data.time_s), 'all')
            localErrors(end + 1) = "time_s must be finite real values in seconds."; %#ok<AGROW>
        end
        if ~isreal(data.tau_us) || any(~isfinite(data.tau_us), 'all') || any(data.tau_us < 0, 'all')
            localErrors(end + 1) = "tau_us must be finite nonnegative real values in microseconds."; %#ok<AGROW>
        end
        if ~isreal(data.tau_s) || any(~isfinite(data.tau_s), 'all') || any(data.tau_s < 0, 'all')
            localErrors(end + 1) = "tau_s must be finite nonnegative real values in seconds."; %#ok<AGROW>
        end
        if ~isreal(data.nu_Hz) || any(~isfinite(data.nu_Hz), 'all')
            localErrors(end + 1) = "nu_Hz must be finite real values in hertz."; %#ok<AGROW>
        end
        if isreal(data.alpha) || any(~isfinite(real(data.alpha)), 'all') || any(~isfinite(imag(data.alpha)), 'all')
            localErrors(end + 1) = "alpha must be finite complex values with amplitude and phase preserved."; %#ok<AGROW>
        end
        conversionError = max(abs(data.tau_s - data.tau_us .* 1e-6), [], 'all');
        if conversionError > 1e-18
            localErrors(end + 1) = "tau_s is not the single 1e-6 conversion of tau_us."; %#ok<AGROW>
        end
        if any(diff(double(data.snapshotIndex)) <= 0)
            localErrors(end + 1) = "snapshotIndex must be strictly increasing within a scenario."; %#ok<AGROW>
        end
        snapshotDistanceSpread = max(data.distance_m, [], 2) - min(data.distance_m, [], 2);
        snapshotTimeSpread = max(data.time_s, [], 2) - min(data.time_s, [], 2);
        if any(snapshotDistanceSpread > 1e-9) || any(snapshotTimeSpread > 1e-9)
            localErrors(end + 1) = "All MPC in a Snapshot must share its distance and measurement time."; %#ok<AGROW>
        end
    else
        conversionError = NaN;
        snapshotDistanceSpread = NaN;
        snapshotTimeSpread = NaN;
    end

    parameterMatch = false;
    if isfield(data, 'scenarioId') && isfield(parameters, 'scenarios')
        for j = 1:numel(parameters.scenarios)
            if string(parameters.scenarios(j).scenarioId) == string(data.scenarioId)
                parameterMatch = true;
                p = parameters.scenarios(j);
                if p.cleanSnapshotCount ~= I || p.mpcPerSnapshot ~= N
                    localErrors(end + 1) = "Scenario parameter counts do not match the clean MPC data."; %#ok<AGROW>
                end
                if ~isfinite(p.envelope.ricianK) || p.envelope.ricianK <= 0
                    localErrors(end + 1) = "Rician K-factor must be finite and positive."; %#ok<AGROW>
                end
                valid = @(v) isnumeric(v) && isscalar(v) && isreal(v) && isfinite(v);
                if ~valid(p.largeScale.slope_dB_per_decade) || p.largeScale.slope_dB_per_decade<=0
                    localErrors(end+1) = "Invalid large-scale slope.";
                end
                if ~valid(p.largeScale.interceptEffectiveLoss_dB)
                    localErrors(end+1) = "Invalid large-scale intercept.";
                end
                limits = p.distanceRange_m;
                if ~isnumeric(limits) || ~isreal(limits) || ~isequal(size(limits),[1 2]) || ...
                        any(~isfinite(limits)) || limits(1)<=0 || limits(2)<=limits(1) || ...
                        (isempty(localErrors) && any(abs(limits-[min(data.distance_m(:)) max(data.distance_m(:))])>1e-9))
                    localErrors(end+1) = "Invalid scenario distance range.";
                end
                if ~valid(p.largeScale.referenceDistance_m) || p.largeScale.referenceDistance_m <= 0
                    localErrors(end + 1) = "Large-scale reference distance must be finite and positive."; %#ok<AGROW>
                end
            end
        end
    end
    if ~parameterMatch
        localErrors(end + 1) = "Scenario data has no matching parameter record."; %#ok<AGROW>
    end

    localOk = isempty(localErrors);
    checks.scenarioResults{k} = makeLocalResult(localOk, localErrors);
    checks.scenarioResults{k}.tauConversionMaxError_s = conversionError;
    checks.scenarioResults{k}.maxDistanceSpread_m = max(snapshotDistanceSpread, [], 'all');
    checks.scenarioResults{k}.maxTimeSpread_s = max(snapshotTimeSpread, [], 'all');
    checks.scenarioResults{k}.parameterRecordMatched = parameterMatch;
    if ~localOk
        errors = [errors(:); localErrors(:)]; %#ok<AGROW>
    end
end
if ~isequal(sort(seen),["Scenario I";"Scenario II"])
    errors(end+1,1) = "Data scenario IDs must contain each scenario exactly once.";
end

validation = struct();
validation.ok = isempty(errors);
validation.errors = errors;
validation.warnings = warnings;
validation.checks = checks;
validation.contract = "phase5.1";
end

function result = makeLocalResult(ok, errors)
result = struct('ok', ok, 'errors', errors);
end

function report = validateScenarioData(data)
%VALIDATESCENARIODATA Check dimensions, finite values, and Snapshot alignment.

arguments
    data (1,1) struct
end

report = struct();
report.sourceFile = getFieldOrDefault(data, 'sourceFile', "");
report.errors = strings(0, 1);
report.warnings = strings(0, 1);
report.checks = struct();

matrixFields = {'distance_m', 'time_s', 'alpha', 'delay_us', 'doppler_Hz'};
sizes = zeros(numel(matrixFields), 2);
for k = 1:numel(matrixFields)
    fieldName = matrixFields{k};
    if ~isfield(data, fieldName) || ~isnumeric(data.(fieldName)) || ...
            ~ismatrix(data.(fieldName))
        report.errors(end+1, 1) = "Missing or invalid matrix: " + fieldName;
        continue;
    end
    sizes(k, :) = size(data.(fieldName));
end

if ~isempty(report.errors)
    report.ok = false;
    return
end

report.checks.matrixSizes = sizes;
report.checks.sameMatrixSize = all(sizes == sizes(1, :), 'all');
if ~report.checks.sameMatrixSize
    report.errors(end+1, 1) = "Core matrices do not have the same size.";
end

for k = 1:numel(matrixFields)
    fieldName = matrixFields{k};
    values = data.(fieldName);
    nanField = [fieldName, '_NaN'];
    infField = [fieldName, '_Inf'];
    report.checks.(nanField) = nnz(isnan(values));
    report.checks.(infField) = nnz(isinf(values));
    if report.checks.(nanField) > 0 || report.checks.(infField) > 0
        report.errors(end+1, 1) = "Non-finite values found in " + fieldName + ".";
    end
end

distance = data.distance_m;
time = data.time_s;
report.checks.maxDistanceRangeWithinSnapshot_m = max(max(distance, [], 2) - min(distance, [], 2));
report.checks.maxTimeRangeWithinSnapshot_s = max(max(time, [], 2) - min(time, [], 2));
report.checks.distanceAlignedWithinTolerance = report.checks.maxDistanceRangeWithinSnapshot_m <= 1e-9;
report.checks.timeAlignedWithinTolerance = report.checks.maxTimeRangeWithinSnapshot_s <= 1e-9;
if ~report.checks.distanceAlignedWithinTolerance
    report.errors(end+1, 1) = "Distance is not constant across MPCs within a Snapshot.";
end
if ~report.checks.timeAlignedWithinTolerance
    report.errors(end+1, 1) = "Time is not constant across MPCs within a Snapshot.";
end

report.checks.distanceRange_m = [min(distance, [], 'all'), max(distance, [], 'all')];
report.checks.timeRange_s = [min(time, [], 'all'), max(time, [], 'all')];
report.checks.delayRange_us = [min(data.delay_us, [], 'all'), max(data.delay_us, [], 'all')];
report.checks.dopplerRange_Hz = [min(data.doppler_Hz, [], 'all'), max(data.doppler_Hz, [], 'all')];
report.checks.alphaIsComplex = ~isreal(data.alpha);

if any(data.distance_m < 0, 'all')
    report.warnings(end+1, 1) = "Negative horizontal distance values found.";
end
if any(data.delay_us < 0, 'all')
    report.warnings(end+1, 1) = "Negative delay values found.";
end

snapshotTime = data.snapshotTime_s(:);
if numel(snapshotTime) >= 2
    deltaTime = diff(snapshotTime);
    report.checks.snapshotTimeRange_s = [min(snapshotTime), max(snapshotTime)];
    report.checks.snapshotDeltaRange_s = [min(deltaTime), max(deltaTime)];
    report.checks.snapshotDeltaMedian_s = median(deltaTime);
    report.checks.nonUnitSnapshotGaps = nnz(abs(deltaTime - 1) > 1e-6);
    if any(deltaTime <= 0)
        report.warnings(end+1, 1) = "Snapshot times are not strictly increasing.";
    end
else
    report.warnings(end+1, 1) = "Fewer than two Snapshot times are available.";
end

report.ok = isempty(report.errors);
end

function value = getFieldOrDefault(source, fieldName, defaultValue)
if isfield(source, fieldName)
    value = source.(fieldName);
else
    value = defaultValue;
end
end

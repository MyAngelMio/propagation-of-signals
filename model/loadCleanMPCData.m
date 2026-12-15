function data = loadCleanMPCData(scenarioId, projectRoot)
%LOADCLEANMPCDATA Load one approved clean scenario in the Phase 5 contract.
%
% Canonical internal units are metres, seconds, hertz, complex alpha, and
% linear power. The original tau values are retained in tau_us for audit,
% while tau_s is the only delay field intended for downstream calculations.

arguments
    scenarioId (1,1) string
    projectRoot (1,1) string = string(fileparts(fileparts(mfilename('fullpath'))))
end

featureFile = fullfile(projectRoot, 'data', 'processed', 'phase2_clean_features.mat');
mpcFile = fullfile(projectRoot, 'data', 'processed', 'phase2_clean_mpc_data.mat');
if ~isfile(featureFile)
    error('loadCleanMPCData:MissingFeatureFile', 'Missing clean feature file: %s', featureFile);
end
if ~isfile(mpcFile)
    error('loadCleanMPCData:MissingMPCFile', 'Missing clean MPC file: %s', mpcFile);
end

featureLoaded = load(featureFile, 'cleanFeatureTable');
mpcLoaded = load(mpcFile, 'cleanMPCData', 'cleanMPCDatasetName', 'cleanDatasetRule');
if ~isfield(featureLoaded, 'cleanFeatureTable') || ~istable(featureLoaded.cleanFeatureTable)
    error('loadCleanMPCData:MissingFeatureTable', 'cleanFeatureTable is missing or invalid.');
end
if ~isfield(mpcLoaded, 'cleanMPCData') || ~iscell(mpcLoaded.cleanMPCData)
    error('loadCleanMPCData:MissingMPCData', 'cleanMPCData is missing or invalid.');
end

T = featureLoaded.cleanFeatureTable;
scenarioRows = T(string(T.Scenario) == scenarioId & T.IncludedInCleanDataset, :);
if isempty(scenarioRows)
    error('loadCleanMPCData:UnknownScenario', 'Scenario is absent from the clean dataset: %s', scenarioId);
end
scenarioRows = sortrows(scenarioRows, 'SnapshotIndex');

% Identify the corresponding MPC cell by both row count and Snapshot IDs.
% This avoids silently relying on cell order.
candidates = zeros(0, 1);
for k = 1:numel(mpcLoaded.cleanMPCData)
    candidate = mpcLoaded.cleanMPCData{k};
    if ~isstruct(candidate) || ~isfield(candidate, 'originalSnapshotIndex')
        continue;
    end
    if candidate.numSnapshots ~= height(scenarioRows)
        continue;
    end
    if isequal(double(candidate.originalSnapshotIndex(:)), double(scenarioRows.SnapshotIndex(:)))
        candidates(end + 1, 1) = k; %#ok<AGROW>
    end
end
if numel(candidates) ~= 1
    error('loadCleanMPCData:AmbiguousScenarioCell', ...
        'Could not uniquely match %s to cleanMPCData by Snapshot IDs.', scenarioId);
end

raw = mpcLoaded.cleanMPCData{candidates};
required = {'numSnapshots', 'numMPC', 'distance_m', 'time_s', 'alpha', ...
    'delay_us', 'doppler_Hz', 'originalSnapshotIndex'};
for k = 1:numel(required)
    if ~isfield(raw, required{k})
        error('loadCleanMPCData:MissingField', ...
            'Clean MPC data is missing field %s.', required{k});
    end
end

data = struct();
data.schemaVersion = "phase5.1";
data.scenarioId = scenarioId;
data.numSnapshots = double(raw.numSnapshots);
data.numMPC = double(raw.numMPC);
data.snapshotIndex = double(raw.originalSnapshotIndex(:));
data.distance_m = double(raw.distance_m);
data.time_s = double(raw.time_s);
data.alpha = complex(double(real(raw.alpha)), double(imag(raw.alpha)));
data.tau_us = double(raw.delay_us);
data.tau_s = data.tau_us .* 1e-6;
data.nu_Hz = double(raw.doppler_Hz);
% Compatibility alias for existing project naming. nu_Hz is canonical here.
data.doppler_Hz = data.nu_Hz;
data.snapshotDistance_m = data.distance_m(:, 1);
data.snapshotTime_s = data.time_s(:, 1);
data.featureRows = scenarioRows;

data.units = struct( ...
    'distance', "m", ...
    'time', "s", ...
    'alpha', "complex linear amplitude coefficient", ...
    'tau_original', "us", ...
    'tau', "s", ...
    'nu', "Hz", ...
    'power', "linear power");
data.source = struct( ...
    'cleanFeatureFile', string(featureFile), ...
    'cleanMPCFile', string(mpcFile), ...
    'rawMATFile', string(raw.sourceFile), ...
    'datasetName', getFieldOrDefault(mpcLoaded, 'cleanMPCDatasetName', ""), ...
    'cleanDatasetRule', getFieldOrDefault(mpcLoaded, 'cleanDatasetRule', ""), ...
    'dataClass', "A: direct clean measured MPC data");
data.grouping = struct( ...
    'snapshotRowsAreAtomic', true, ...
    'mpcOrderPreservedWithinSnapshot', true, ...
    'alphaTauNuCorrespondencePreserved', true, ...
    'mpcAreIndependentSnapshotSamples', false);

end

function value = getFieldOrDefault(source, fieldName, defaultValue)
if isfield(source, fieldName)
    value = source.(fieldName);
else
    value = defaultValue;
end
end

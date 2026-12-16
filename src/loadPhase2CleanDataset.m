function [cleanTable, cleanMPCData, metadata] = loadPhase2CleanDataset(projectRoot)
%LOADPHASE2CLEANDATASET Load the approved clean Phase 2 dataset.
%
% Future statistical analysis should call this function rather than loading
% phase2_snapshot_features.csv directly. The complete and excluded tables
% remain available for audit, but are not returned here.

arguments
    projectRoot (1,1) string = string(fileparts(fileparts(mfilename('fullpath'))))
end

cleanFile = fullfile(projectRoot, 'results', 'tables', ...
    'phase2_snapshot_features_clean.csv');
cleanTable = readtable(cleanFile);

cleanMPCFile = fullfile(projectRoot, 'data', 'processed', ...
    'phase2_clean_mpc_data.mat');
loaded = load(cleanMPCFile, 'cleanMPCData');
assert(numel(loaded.cleanMPCData)==2 && height(cleanTable)==140,'Invalid clean population.');
cleanMPCData = {matchScenarioMPC(loaded.cleanMPCData,cleanTable,"Scenario I"); ...
    matchScenarioMPC(loaded.cleanMPCData,cleanTable,"Scenario II")};

if any(~cleanTable.IncludedInCleanDataset)
    error('loadPhase2CleanDataset:InvalidStatus', ...
        'Clean dataset contains a row not marked IncludedInCleanDataset=true.');
end
if any(cleanTable.PotentialOutlier)
    error('loadPhase2CleanDataset:OutlierPresent', ...
        'Clean dataset contains a PotentialOutlier row.');
end

metadata = struct();
metadata.datasetName = "clean_phase2_snapshot_dataset";
metadata.sourceFile = cleanFile;
metadata.rule = "Four approved low-power suspected-low-SNR Snapshots excluded; no interpolation or replacement.";
metadata.numRows = height(cleanTable);
metadata.numMPCRows = cellfun(@(x) x.numSnapshots, cleanMPCData);
end

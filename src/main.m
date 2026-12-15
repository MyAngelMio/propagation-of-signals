function results = main()
%MAIN Run Phase 1 loading, reshaping, and quality checks for Group 5.

srcRoot = fileparts(mfilename('fullpath'));
projectRoot = fileparts(srcRoot);
rawRoot = fullfile(projectRoot, 'data', 'raw');
processedRoot = fullfile(projectRoot, 'data', 'processed');
if ~isfolder(processedRoot)
    mkdir(processedRoot);
end

scenarios = struct( ...
    'name', {"Scenario I - 25 m", "Scenario II - 90 m"}, ...
    'file', { ...
        fullfile(rawRoot, 'Scenario_I', 'Omnidir_ScnI_freq2500_height25m_pindv0.mat'), ...
        fullfile(rawRoot, 'Scenario_II', 'Omnidir_ScnII_freq2500_height90m_pindv0.mat')}, ...
    'relativeFile', { ...
        fullfile('data', 'raw', 'Scenario_I', 'Omnidir_ScnI_freq2500_height25m_pindv0.mat'), ...
        fullfile('data', 'raw', 'Scenario_II', 'Omnidir_ScnII_freq2500_height90m_pindv0.mat')});

results = repmat(struct('name', "", 'file', "", 'data', [], 'validation', []), ...
    1, numel(scenarios));
summaryName = strings(numel(scenarios), 1);
summaryFile = strings(numel(scenarios), 1);
summaryN = zeros(numel(scenarios), 1);
summarySnapshots = zeros(numel(scenarios), 1);
summaryRecords = zeros(numel(scenarios), 1);
summaryOK = false(numel(scenarios), 1);

for k = 1:numel(scenarios)
    raw = loadScenarioData(string(scenarios(k).file));
    data = reshapeMPCData(raw);
    validation = validateScenarioData(data);

    results(k).name = scenarios(k).name;
    results(k).file = string(scenarios(k).file);
    results(k).data = data;
    results(k).validation = validation;

    outputName = sprintf('phase1_%s.mat', lower(strrep(strrep(scenarios(k).name, ' ', '_'), '-', '')));
    save(fullfile(processedRoot, outputName), 'data', 'validation', '-v7');

    summaryName(k) = scenarios(k).name;
    summaryFile(k) = string(scenarios(k).relativeFile);
    summaryN(k) = data.numMPC;
    summarySnapshots(k) = data.numSnapshots;
    summaryRecords(k) = data.numMPC * data.numSnapshots;
    summaryOK(k) = validation.ok;
end

summary = table(summaryName, summaryFile, summaryN, summarySnapshots, ...
    summaryRecords, summaryOK, ...
    'VariableNames', {'Scenario', 'SourceFile', 'MPCPerSnapshot', ...
    'Snapshots', 'TotalRecords', 'ValidationPassed'});
writetable(summary, fullfile(processedRoot, 'phase1_validation_summary.csv'));
save(fullfile(processedRoot, 'phase1_all_results.mat'), 'results', 'summary', '-v7');

disp(summary);
if ~all(summaryOK)
    error('main:ValidationFailed', 'At least one Scenario failed Phase 1 validation.');
end
end

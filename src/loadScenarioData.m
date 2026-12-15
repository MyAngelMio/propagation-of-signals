function raw = loadScenarioData(filePath)
%LOADSCENARIODATA Load the MPC variables used by the Group 5 analysis.

arguments
    filePath (1,1) string
end

if ~isfile(filePath)
    error('loadScenarioData:FileNotFound', ...
        'MAT file not found: %s', filePath);
end

loaded = load(filePath, 'clusteringAnalysisResults');
if ~isfield(loaded, 'clusteringAnalysisResults')
    error('loadScenarioData:MissingResults', ...
        'Missing clusteringAnalysisResults in: %s', filePath);
end

source = loaded.clusteringAnalysisResults;
requiredFields = {'N', 'dvecm', 'tsm', 'asm', 'tausm', 'vsm'};
for k = 1:numel(requiredFields)
    fieldName = requiredFields{k};
    if ~isfield(source, fieldName)
        error('loadScenarioData:MissingField', ...
            'Missing field clusteringAnalysisResults.%s in: %s', ...
            fieldName, filePath);
    end
end

N = source.N;
if ~isnumeric(N) || ~isscalar(N) || ~isfinite(N) || N < 1 || N ~= floor(N)
    error('loadScenarioData:InvalidN', ...
        'N must be a positive integer in: %s', filePath);
end

raw = struct();
raw.sourceFile = filePath;
raw.N = double(N);
raw.dvecm = validateVector(source.dvecm, 'dvecm', filePath);
raw.tsm = validateVector(source.tsm, 'tsm', filePath);
raw.asm = validateVector(source.asm, 'asm', filePath);
raw.tausm = validateVector(source.tausm, 'tausm', filePath);
raw.vsm = validateVector(source.vsm, 'vsm', filePath);

raw.filestr = getOptionalField(source, 'filestr', "");
raw.rootpath = getOptionalField(source, 'rootpath', "");
raw.useSageEstimates = getOptionalField(source, 'useSageEstimates', missing);
raw.goAndReturn = getOptionalField(source, 'goAndReturn', missing);
raw.ff = getOptionalField(source, 'ff', missing);
end

function value = validateVector(value, fieldName, filePath)
if ~isnumeric(value) || ~isvector(value) || isempty(value)
    error('loadScenarioData:InvalidVector', ...
        '%s must be a nonempty numeric vector in: %s', fieldName, filePath);
end
value = value(:);
end

function value = getOptionalField(source, fieldName, defaultValue)
if isfield(source, fieldName)
    value = source.(fieldName);
else
    value = defaultValue;
end
end

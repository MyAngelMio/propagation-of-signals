function validation = validateLargeScaleModel(resultTable, model)
%VALIDATELARGESCALEMODEL Validate Phase 3 model inputs and reconstruction.

required = {'Distance_m', 'TotalMultipathPower_dB', ...
    'EffectivePathLoss_dB', 'FittedEffectivePathLoss_dB', ...
    'ShadowFadingProxyResidual_dB', 'IncludedInCleanDataset', ...
    'PotentialOutlier', 'Phase3ModelIncluded'};
missing = required(~ismember(required, resultTable.Properties.VariableNames));
if ~isempty(missing)
    error('validateLargeScaleModel:MissingVariable', ...
        'Missing required variables: %s', strjoin(missing, ', '));
end

measured = double(resultTable.EffectivePathLoss_dB);
expectedMeasured = -double(resultTable.TotalMultipathPower_dB);
residual = double(resultTable.ShadowFadingProxyResidual_dB);
reconstructedResidual = measured - double(resultTable.FittedEffectivePathLoss_dB);

validation = struct();
validation.numRows = height(resultTable);
validation.allRowsIncluded = all(logical(resultTable.IncludedInCleanDataset));
validation.noPotentialOutliers = ~any(logical(resultTable.PotentialOutlier));
validation.allModelIncluded = all(logical(resultTable.Phase3ModelIncluded));
validation.allFinite = all(isfinite(measured)) && all(isfinite(residual)) && ...
    all(isfinite(double(resultTable.Distance_m)));
validation.maxPowerTransformError_dB = max(abs(measured - expectedMeasured));
validation.maxResidualReconstructionError_dB = max(abs(residual - reconstructedResidual));
validation.meanResidual_dB = mean(residual);
validation.modelR2Finite = isfinite(model.rSquared);
validation.pathLossExponentFinite = isfinite(model.pathLossExponent_n);
validation.ok = validation.allRowsIncluded && validation.noPotentialOutliers && ...
    validation.allModelIncluded && validation.allFinite && ...
    validation.maxPowerTransformError_dB < 1e-12 && ...
    validation.maxResidualReconstructionError_dB < 1e-12 && ...
    validation.modelR2Finite && validation.pathLossExponentFinite;

validation.errors = strings(0, 1);
if ~validation.allRowsIncluded
    validation.errors(end + 1) = "A non-clean row is present.";
end
if ~validation.noPotentialOutliers
    validation.errors(end + 1) = "A potential outlier is present.";
end
if ~validation.allModelIncluded
    validation.errors(end + 1) = "A row is not marked as included in the Phase 3 model.";
end
if ~validation.allFinite
    validation.errors(end + 1) = "Non-finite distance, power, or residual detected.";
end
if validation.maxPowerTransformError_dB >= 1e-12
    validation.errors(end + 1) = "Effective path-loss transform does not equal negative power dB.";
end
if validation.maxResidualReconstructionError_dB >= 1e-12
    validation.errors(end + 1) = "Residual reconstruction check failed.";
end
if ~validation.modelR2Finite || ~validation.pathLossExponentFinite
    validation.errors(end + 1) = "Model parameter validation failed.";
end
end

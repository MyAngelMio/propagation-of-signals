function [model, resultTable] = fitLogDistanceModel(featureTable, referenceDistance_m)
%FITLOGDISTANCEMODEL Fit an uncalibrated relative log-distance model.
%
% The input power is the Phase 2 total multipath power. Because the
% measurement files do not contain transmit-power, antenna-gain, or system
% calibration information, the fitted quantity is an effective/relative
% path-loss-like quantity, not absolute path loss:
%
%   L_eff(d) = -P_dB(d)
%   L_eff(d) = A_eff + 10*n*log10(d/d_ref) + X(d)
%
% No rows are silently removed by this function. Invalid inputs are errors.

if nargin < 2 || isempty(referenceDistance_m)
    referenceDistance_m = 1;
end

required = {'Scenario', 'FlightHeight_m', 'Distance_m', ...
    'TotalMultipathPower_dB', 'IncludedInCleanDataset', 'PotentialOutlier'};
missing = required(~ismember(required, featureTable.Properties.VariableNames));
if ~isempty(missing)
    error('fitLogDistanceModel:MissingVariable', ...
        'Missing required variables: %s', strjoin(missing, ', '));
end
if ~isscalar(referenceDistance_m) || ~isfinite(referenceDistance_m) || referenceDistance_m <= 0
    error('fitLogDistanceModel:InvalidReferenceDistance', ...
        'Reference distance must be a positive finite scalar.');
end
if height(featureTable) < 3
    error('fitLogDistanceModel:TooFewRows', 'At least three clean snapshots are required.');
end

d = double(featureTable.Distance_m);
pdb = double(featureTable.TotalMultipathPower_dB);
included = logical(featureTable.IncludedInCleanDataset);
outlier = logical(featureTable.PotentialOutlier);

if any(~included) || any(outlier)
    error('fitLogDistanceModel:NonCleanInput', ...
        'Phase 3 input contains a row not approved for the clean dataset.');
end
if any(~isfinite(d)) || any(d <= 0)
    error('fitLogDistanceModel:InvalidDistance', ...
        'All distances must be finite and positive.');
end
if any(~isfinite(pdb))
    error('fitLogDistanceModel:InvalidPower', ...
        'All total-power dB values must be finite.');
end

x = log10(d ./ referenceDistance_m);
effectivePathLoss_dB = -pdb;
design = [ones(height(featureTable), 1), x];
coefficients = design \ effectivePathLoss_dB;
fittedEffectivePathLoss_dB = design * coefficients;
residual_dB = effectivePathLoss_dB - fittedEffectivePathLoss_dB;

totalSS = sum((effectivePathLoss_dB - mean(effectivePathLoss_dB)).^2);
residualSS = sum(residual_dB.^2);
if totalSS > 0
    rSquared = 1 - residualSS / totalSS;
else
    rSquared = NaN;
end

scenario = string(featureTable.Scenario(1));
height_m = double(featureTable.FlightHeight_m(1));
model = struct();
model.Scenario = scenario;
model.FlightHeight_m = height_m;
model.referenceDistance_m = referenceDistance_m;
model.numSnapshots = height(featureTable);
model.distanceRange_m = [min(d), max(d)];
model.interceptEffectiveLoss_dB = coefficients(1);
model.slope_dB_per_decade = coefficients(2);
model.pathLossExponent_n = coefficients(2) / 10;
model.rmse_dB = sqrt(mean(residual_dB.^2));
model.mae_dB = mean(abs(residual_dB));
model.shadowFadingProxyStd_dB = std(residual_dB, 0);
model.meanResidual_dB = mean(residual_dB);
model.maxAbsResidual_dB = max(abs(residual_dB));
model.rSquared = rSquared;
model.calibrationStatus = "uncalibrated_relative_channel_power";
model.modelFormula = "L_eff(d) = A_eff + 10*n*log10(d/d_ref) + residual";

resultTable = featureTable;
resultTable.EffectivePathLoss_dB = effectivePathLoss_dB;
resultTable.LogDistanceTerm_decades = x;
resultTable.FittedEffectivePathLoss_dB = fittedEffectivePathLoss_dB;
resultTable.ShadowFadingProxyResidual_dB = residual_dB;
resultTable.Phase3ModelIncluded = true(height(featureTable), 1);
end

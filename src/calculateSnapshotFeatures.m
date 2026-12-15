function features = calculateSnapshotFeatures(data, scenarioName, flightHeight_m)
%CALCULATESNAPSHOTFEATURES Compute per-Snapshot channel characterization.
%
% The MPC correspondence is preserved: alpha(i,l) and delay_us(i,l) are
% always selected with the same logical index. No sorting or power
% thresholding is performed.

arguments
    data (1,1) struct
    scenarioName (1,1) string
    flightHeight_m (1,1) double
end

requiredFields = ["distance_m", "time_s", "alpha", "delay_us", ...
    "numSnapshots", "numMPC"];
for fieldName = requiredFields
    if ~isfield(data, fieldName)
        error("calculateSnapshotFeatures:MissingField", ...
            "Input data is missing field '%s'.", fieldName);
    end
end

I = data.numSnapshots;
N = data.numMPC;
if ~isequal(size(data.alpha), [I, N]) || ...
        ~isequal(size(data.delay_us), [I, N])
    error("calculateSnapshotFeatures:SizeMismatch", ...
        "alpha and delay_us must both have size [numSnapshots, numMPC].");
end

% Count only finite source MPC values. This is a validity count, not a
% power threshold: no finite path is removed because it is weak.
validMPCMask = ~(isnan(data.alpha) | isinf(data.alpha)) & ...
    ~(isnan(data.delay_us) | isinf(data.delay_us));
numValidMPCs = sum(validMPCMask, 2);

pathPower_linear = abs(data.alpha).^2;
totalPower_linear = nan(I, 1);
totalPower_dB = nan(I, 1);
meanDelay_us = nan(I, 1);
rmsDelaySpread_us = nan(I, 1);

for i = 1:I
    valid = validMPCMask(i, :);
    if ~any(valid)
        continue;
    end

    p = pathPower_linear(i, valid);
    tau = data.delay_us(i, valid);

    if any(isnan(p) | isinf(p) | isnan(tau) | isinf(tau))
        continue;
    end

    P = sum(p);
    totalPower_linear(i) = P;
    totalPower_dB(i) = 10 * log10(P);
    meanDelay_us(i) = sum(p .* tau) / P;
    rmsDelaySpread_us(i) = sqrt(sum(p .* (tau - meanDelay_us(i)).^2) / P);
end

features = struct();
features.scenario = repmat(scenarioName, I, 1);
features.flightHeight_m = repmat(flightHeight_m, I, 1);
features.snapshotIndex = (1:I).';
features.distance_m = data.distance_m(:, 1);
features.time_s = data.time_s(:, 1);
features.numValidMPCs = numValidMPCs;
features.totalPower_linear = totalPower_linear;
features.totalPower_dB = totalPower_dB;
features.meanDelay_us = meanDelay_us;
features.rmsDelaySpread_us = rmsDelaySpread_us;
features.validMPCMask = validMPCMask;
features.pathPower_linear = pathPower_linear;
features.sourceUnits = struct( ...
    'power', "natural linear power from |alpha|^2", ...
    'delay', "microseconds", ...
    'distance', "metres", ...
    'time', "seconds");
features.method = "No MPC sorting and no weak-path thresholding; finite MPC validity only.";
end

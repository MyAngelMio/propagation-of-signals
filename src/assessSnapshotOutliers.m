function assessment = assessSnapshotOutliers(features)
%ASSESSSNAPSHOTOUTLIERS Flag isolated Snapshot-level power dropouts.
%
% This is a review flag only. It does not remove a Snapshot or an MPC.
% The comparison uses adjacent Snapshot indices in the original sequence,
% not a separately sorted alpha/tau vector.

arguments
    features (1,1) struct
end

I = numel(features.snapshotIndex);
reviewThreshold_dB = 20;
sensitivityThresholds_dB = [15, 20, 25];

neighborMeanPower_dB = nan(I, 1);
isolatedPowerDrop_dB = nan(I, 1);
meanDelayDeviation_us = nan(I, 1);
rmsDeviation_us = nan(I, 1);

for i = 2:(I - 1)
    neighborMeanPower_dB(i) = mean([ ...
        features.totalPower_dB(i - 1), features.totalPower_dB(i + 1)]);
    isolatedPowerDrop_dB(i) = neighborMeanPower_dB(i) - features.totalPower_dB(i);
    meanDelayDeviation_us(i) = abs(features.meanDelay_us(i) - mean([ ...
        features.meanDelay_us(i - 1), features.meanDelay_us(i + 1)]));
    rmsDeviation_us(i) = abs(features.rmsDelaySpread_us(i) - mean([ ...
        features.rmsDelaySpread_us(i - 1), features.rmsDelaySpread_us(i + 1)]));
end

flagPotentialOutlier = isolatedPowerDrop_dB > reviewThreshold_dB;
reason = strings(I, 1);
for i = find(flagPotentialOutlier).'
    reason(i) = sprintf([ ...
        'isolated total-power drop %.3f dB relative to adjacent Snapshots; ' ...
        'review derived delay metrics'], isolatedPowerDrop_dB(i));
end

sensitivityCount = zeros(numel(sensitivityThresholds_dB), 1);
for k = 1:numel(sensitivityThresholds_dB)
    sensitivityCount(k) = sum(isolatedPowerDrop_dB > sensitivityThresholds_dB(k));
end
sensitivity = table(sensitivityThresholds_dB.', sensitivityCount, ...
    'VariableNames', {'PowerDropThreshold_dB', 'FlaggedSnapshots'});

assessment = struct();
assessment.flagPotentialOutlier = flagPotentialOutlier;
assessment.reason = reason;
assessment.neighborMeanPower_dB = neighborMeanPower_dB;
assessment.isolatedPowerDrop_dB = isolatedPowerDrop_dB;
assessment.meanDelayDeviation_us = meanDelayDeviation_us;
assessment.rmsDeviation_us = rmsDeviation_us;
assessment.reviewThreshold_dB = reviewThreshold_dB;
assessment.sensitivity = sensitivity;
assessment.method = "Review flag for isolated total-power drop relative to adjacent original Snapshot indices; no deletion applied.";
end

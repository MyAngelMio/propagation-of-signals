function report = validateSnapshotFeatures(data, features, phase1Report)
%VALIDATESNAPSHOTFEATURES Validate formulas and physical ranges independently.

arguments
    data (1,1) struct
    features (1,1) struct
    phase1Report (1,1) struct
end

I = data.numSnapshots;
N = data.numMPC;
errors = strings(0, 1);
warnings = strings(0, 1);

if ~phase1Report.ok
    errors(end + 1) = "Phase 1 validation did not pass."; %#ok<AGROW>
end

featureFields = ["distance_m", "time_s", "numValidMPCs", ...
    "totalPower_linear", "totalPower_dB", "meanDelay_us", ...
    "rmsDelaySpread_us"];
for fieldName = featureFields
    if ~isfield(features, fieldName) || numel(features.(fieldName)) ~= I
        errors(end + 1) = "Feature field has an unexpected size: " + fieldName; %#ok<AGROW>
    end
end

if size(features.validMPCMask, 1) ~= I || size(features.validMPCMask, 2) ~= N
    errors(end + 1) = "validMPCMask does not match the Snapshot × MPC dimensions."; %#ok<AGROW>
end

if any(features.numValidMPCs ~= N)
    warnings(end + 1) = "At least one Snapshot has fewer than all source MPCs valid."; %#ok<AGROW>
end

if any(~isfinite(features.totalPower_linear)) || ...
        any(~isfinite(features.totalPower_dB)) || ...
        any(~isfinite(features.meanDelay_us)) || ...
        any(~isfinite(features.rmsDelaySpread_us))
    errors(end + 1) = "At least one derived feature is non-finite."; %#ok<AGROW>
end

if any(features.totalPower_linear < 0)
    errors(end + 1) = "Total linear multipath power contains a negative value."; %#ok<AGROW>
end
if any(features.rmsDelaySpread_us < 0)
    errors(end + 1) = "RMS delay spread contains a negative value."; %#ok<AGROW>
end

% Check the weighted mean against the per-Snapshot source delay interval.
meanDelayInRange = true(I, 1);
for i = 1:I
    tau = data.delay_us(i, features.validMPCMask(i, :));
    if isempty(tau)
        meanDelayInRange(i) = false;
        continue;
    end
    tolerance = 1e-10 * max(1, max(abs(tau)));
    meanDelayInRange(i) = features.meanDelay_us(i) >= min(tau) - tolerance && ...
        features.meanDelay_us(i) <= max(tau) + tolerance;
end
if any(~meanDelayInRange)
    errors(end + 1) = "Weighted mean delay falls outside a source delay interval."; %#ok<AGROW>
end

% Independent scalar-loop recomputation of every formula.
independentPower = nan(I, 1);
independentMeanDelay = nan(I, 1);
independentRMS = nan(I, 1);
for i = 1:I
    valid = features.validMPCMask(i, :);
    p = abs(data.alpha(i, valid)).^2;
    tau = data.delay_us(i, valid);
    if isempty(p) || any(~isfinite(p)) || any(~isfinite(tau))
        continue;
    end
    independentPower(i) = sum(p);
    independentMeanDelay(i) = sum(p .* tau) / independentPower(i);
    independentRMS(i) = sqrt(sum(p .* (tau - independentMeanDelay(i)).^2) / independentPower(i));
end

powerError = max(abs(features.totalPower_linear - independentPower), [], 'omitnan');
meanError = max(abs(features.meanDelay_us - independentMeanDelay), [], 'omitnan');
rmsError = max(abs(features.rmsDelaySpread_us - independentRMS), [], 'omitnan');
report.formulaErrors = struct('totalPowerLinear', powerError, ...
    'meanDelay_us', meanError, 'rmsDelaySpread_us', rmsError);

formulaTolerance = 1e-10;
if powerError > formulaTolerance * max(1, max(abs(independentPower)))
    errors(end + 1) = "Total power differs from the independent formula check."; %#ok<AGROW>
end
if meanError > formulaTolerance * max(1, max(abs(independentMeanDelay)))
    errors(end + 1) = "Mean delay differs from the independent formula check."; %#ok<AGROW>
end
if rmsError > formulaTolerance * max(1, max(abs(independentRMS)))
    errors(end + 1) = "RMS delay spread differs from the independent formula check."; %#ok<AGROW>
end

% Basic anomaly screening without deleting or thresholding any Snapshot.
report.ranges = struct( ...
    'distance_m', [min(features.distance_m), max(features.distance_m)], ...
    'totalPower_linear', [min(features.totalPower_linear), max(features.totalPower_linear)], ...
    'totalPower_dB', [min(features.totalPower_dB), max(features.totalPower_dB)], ...
    'meanDelay_us', [min(features.meanDelay_us), max(features.meanDelay_us)], ...
    'rmsDelaySpread_us', [min(features.rmsDelaySpread_us), max(features.rmsDelaySpread_us)]);
report.meanDelayInSourceRange = all(meanDelayInRange);
report.numSnapshots = I;
report.numMPC = N;
report.numSnapshotsWithAllMPCsValid = sum(features.numValidMPCs == N);
if isfield(features, 'outlierAssessment')
    report.numPotentialOutliers = sum(features.outlierAssessment.flagPotentialOutlier);
    if report.numPotentialOutliers > 0
        warnings(end + 1) = sprintf([ ...
            '%d potential isolated low-power Snapshot(s) flagged for review; ' ...
            'none was deleted.'], report.numPotentialOutliers); %#ok<AGROW>
    end
else
    report.numPotentialOutliers = 0;
end
report.noMPCPowerThresholdApplied = true;
report.reviewFlagOnly = true;
report.thresholdNote = "No weak-path MPC threshold or MPC deletion was applied; isolated Snapshot power-drop flags are review-only.";
report.errors = errors;
report.warnings = warnings;
report.ok = isempty(errors);
end

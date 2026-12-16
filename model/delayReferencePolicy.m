function policy = delayReferencePolicy()
% Applies to the original Group 5 tausm values, including resampled rows.
policy.reference = "source_snapshot_tausm";
policy.absoluteCalibrationConfirmed = false;
policy.geometricRangingSupported = false;
policy.offsetCorrectionApplied = false;
policy.frequencyPhaseReference = "source Snapshot; no cross-Snapshot alignment";
end

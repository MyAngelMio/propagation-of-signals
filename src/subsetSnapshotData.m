function subset = subsetSnapshotData(data, includeMask)
%SUBSETSNAPSHOTDATA Keep or exclude complete Snapshot rows from Phase 1 data.
%
% MPC columns and alpha/tau/nu correspondence are preserved. This function
% only removes complete Snapshot rows selected by includeMask; it never
% removes individual MPCs or interpolates values.

arguments
    data (1,1) struct
    includeMask (:,1) logical
end

if numel(includeMask) ~= data.numSnapshots
    error('subsetSnapshotData:MaskSizeMismatch', ...
        'includeMask must have one value per source Snapshot.');
end

subset = data;
matrixFields = ["distance_m", "time_s", "alpha", "delay_us", "doppler_Hz"];
for fieldName = matrixFields
    if ~isfield(data, fieldName)
        error('subsetSnapshotData:MissingField', ...
            'Input data is missing field %s.', fieldName);
    end
    subset.(fieldName) = data.(fieldName)(includeMask, :);
end

subset.numSnapshots = sum(includeMask);
subset.snapshotDistance_m = subset.distance_m(:, 1);
subset.snapshotTime_s = subset.time_s(:, 1);
subset.originalSnapshotIndex = find(includeMask);
end

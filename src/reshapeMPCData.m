function data = reshapeMPCData(raw)
%RESHAPEMPCDATA Reshape source vectors into Snapshot-by-MPC matrices.

arguments
    raw (1,1) struct
end

requiredFields = {'N', 'dvecm', 'tsm', 'asm', 'tausm', 'vsm'};
for k = 1:numel(requiredFields)
    if ~isfield(raw, requiredFields{k})
        error('reshapeMPCData:MissingField', ...
            'Input is missing field: %s', requiredFields{k});
    end
end

N = raw.N;
lengths = [numel(raw.dvecm), numel(raw.tsm), numel(raw.asm), ...
    numel(raw.tausm), numel(raw.vsm)];
if any(lengths ~= lengths(1))
    error('reshapeMPCData:LengthMismatch', ...
        'The five MPC vectors must have the same length.');
end
if mod(lengths(1), N) ~= 0
    error('reshapeMPCData:IncompleteSnapshot', ...
        'Total vector length must be divisible by N=%d.', N);
end

I = lengths(1) / N;
data = struct();
data.sourceFile = getFieldOrDefault(raw, 'sourceFile', "");
data.numSnapshots = I;
data.numMPC = N;
data.distance_m = reshape(raw.dvecm, I, N);
data.time_s = reshape(raw.tsm, I, N);
data.alpha = reshape(raw.asm, I, N);
data.delay_us = reshape(raw.tausm, I, N);
data.doppler_Hz = reshape(raw.vsm, I, N);
data.snapshotDistance_m = data.distance_m(:, 1);
data.snapshotTime_s = data.time_s(:, 1);
end

function value = getFieldOrDefault(source, fieldName, defaultValue)
if isfield(source, fieldName)
    value = source.(fieldName);
else
    value = defaultValue;
end
end

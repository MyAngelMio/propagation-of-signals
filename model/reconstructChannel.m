function [channel, diagnostics] = reconstructChannel( ...
    scenarioData, cleanSnapshotRow, localTime_s, frequencyOffset_Hz, options)
%RECONSTRUCTCHANNEL Measurement-driven deterministic channel reconstruction.
%
% The input is one clean Snapshot. Its 15 MPC remain paired across alpha,
% tau, and nu. The output is a discrete multipath representation plus the
% complex response H(u,f) on the requested local-time/frequency grid.
%
% No Phase 3 large-scale gain, normalization, phase compensation, or random
% phase is applied in this measurement-driven function.

arguments
    scenarioData (1,1) struct
    cleanSnapshotRow (1,1) double {mustBeInteger, mustBePositive}
    localTime_s double
    frequencyOffset_Hz double
    options struct = struct()
end

requiredFields = {'scenarioId', 'numSnapshots', 'numMPC', 'snapshotIndex', ...
    'distance_m', 'time_s', 'alpha', 'tau_s', 'nu_Hz'};
for k = 1:numel(requiredFields)
    if ~isfield(scenarioData, requiredFields{k})
        error('reconstructChannel:MissingField', ...
            'scenarioData is missing field %s.', requiredFields{k});
    end
end

if scenarioData.numMPC ~= 15
    error('reconstructChannel:UnexpectedMPCCount', ...
        'A measured Snapshot must contain 15 MPC; received %d.', scenarioData.numMPC);
end
if cleanSnapshotRow > scenarioData.numSnapshots
    error('reconstructChannel:SnapshotOutOfRange', ...
        'cleanSnapshotRow=%d exceeds the clean Snapshot count %d.', ...
        cleanSnapshotRow, scenarioData.numSnapshots);
end
if isempty(localTime_s) || isempty(frequencyOffset_Hz)
    error('reconstructChannel:EmptyGrid', 'Local time and frequency grids must be nonempty.');
end
if ~isreal(localTime_s) || any(~isfinite(localTime_s), 'all')
    error('reconstructChannel:InvalidLocalTime', 'localTime_s must contain finite real seconds.');
end
if ~isreal(frequencyOffset_Hz) || any(~isfinite(frequencyOffset_Hz), 'all')
    error('reconstructChannel:InvalidFrequencyOffset', ...
        'frequencyOffset_Hz must contain finite real hertz values.');
end

% These options are deliberately restrictive in Phase 5.2. They make it
% impossible to accidentally turn measurement-driven reconstruction into a
% second large-scale normalization step.
applyLargeScaleGain = getOption(options, 'applyLargeScaleGain', false);
normalizeAlpha = getOption(options, 'normalizeAlpha', false);
addRandomPhase = getOption(options, 'addRandomPhase', false);
if applyLargeScaleGain
    error('reconstructChannel:LargeScaleGainForbidden', ...
        'Measurement-driven reconstruction must not apply Phase 3 sqrt(G_LS).');
end
if normalizeAlpha
    error('reconstructChannel:NormalizationForbidden', ...
        'Measurement-driven reconstruction must not normalize alpha.');
end
if addRandomPhase
    error('reconstructChannel:RandomPhaseForbidden', ...
        'Measurement-driven reconstruction must not add random phase.');
end

timeGrid_s = double(localTime_s(:));
frequencyGrid_Hz = double(frequencyOffset_Hz(:).');

% Select one complete Snapshot. Non-conjugating transpose (.') is used so
% the original complex alpha phase is preserved.
alpha = scenarioData.alpha(cleanSnapshotRow, :).';
tau_s = scenarioData.tau_s(cleanSnapshotRow, :).';
nu_Hz = scenarioData.nu_Hz(cleanSnapshotRow, :).';

if any(~isfinite(real(alpha))) || any(~isfinite(imag(alpha))) || ...
        any(~isfinite(tau_s)) || any(~isfinite(nu_Hz)) || any(tau_s < 0)
    error('reconstructChannel:InvalidMPC', ...
        'Selected Snapshot contains invalid alpha, tau, or nu values.');
end

% a_l(u) = alpha_l exp(+j 2 pi nu_l u), dimensions time x path.
pathGains = exp(1i * 2 * pi * (timeGrid_s * nu_Hz.')) .* alpha.';

% exp(-j 2 pi f tau_l), dimensions path x frequency.
frequencyPhase = exp(-1i * 2 * pi * (tau_s * frequencyGrid_Hz));
frequencyResponse = pathGains * frequencyPhase;

channel = struct();
channel.schemaVersion = "phase5.2";
channel.delayReference = delayReferencePolicy();
channel.scenarioId = string(scenarioData.scenarioId);
channel.cleanSnapshotRow = double(cleanSnapshotRow);
channel.originalSnapshotIndex = double(scenarioData.snapshotIndex(cleanSnapshotRow));
channel.distance_m = double(scenarioData.distance_m(cleanSnapshotRow, 1));
channel.measurementTime_s = double(scenarioData.time_s(cleanSnapshotRow, 1));
channel.localTime_s = timeGrid_s;
channel.frequencyOffset_Hz = frequencyGrid_Hz;
channel.mpcCount = double(scenarioData.numMPC);
channel.pathDelay_s = tau_s.';
channel.pathDelay_us = tau_s.' .* 1e6;
channel.doppler_Hz = nu_Hz.';
channel.alpha = alpha.';
channel.pathGains = pathGains;
channel.pathPower_linear = abs(pathGains).^2;
channel.frequencyResponse = frequencyResponse;
channel.envelope = abs(frequencyResponse);
channel.power_linear = abs(frequencyResponse).^2;
channel.impulseResponse = struct( ...
    'representation', "discrete MPC path gains and delays; no sampled Dirac-delta array", ...
    'localTime_s', timeGrid_s, ...
    'pathDelay_s', tau_s.', ...
    'pathGains', pathGains, ...
    'pathPower_linear', abs(pathGains).^2);

diagnostics = struct();
diagnostics.dataOrigin = "clean measured MPC data";
diagnostics.reconstructionType = "measurement_driven_deterministic";
diagnostics.scenarioId = channel.scenarioId;
diagnostics.cleanSnapshotRow = channel.cleanSnapshotRow;
diagnostics.originalSnapshotIndex = channel.originalSnapshotIndex;
diagnostics.mpcCount = channel.mpcCount;
diagnostics.appliedLargeScaleGain = false;
diagnostics.normalizationApplied = false;
diagnostics.randomPhaseAdded = false;
diagnostics.carrierPhaseCompensationApplied = false;
diagnostics.snapshotPhaseContinuityAssumed = false;
diagnostics.localTimeUnit = "s";
diagnostics.frequencyOffsetUnit = "Hz";
diagnostics.delayUnit = "s";
diagnostics.delayReference = channel.delayReference;
diagnostics.formula = "H(u,f)=sum_l alpha_l*exp(+j*2*pi*nu_l*u)*exp(-j*2*pi*f*tau_l)";
diagnostics.timeConvention = "positive Doppler phase exp(+j*2*pi*nu*u), reused from Phase 4.3";
diagnostics.frequencyConvention = "baseband frequency offset relative to the reference carrier";
diagnostics.assumptions = [ ...
    "15 MPC remain one atomic Snapshot group.", ...
    "No continuous absolute phase relation is assumed across Snapshots.", ...
    "Raw measured alpha already carries its measured distance-dependent scale.", ...
    "The impulse response is represented by discrete paths, not a sampled Dirac delta."]; 

end

function value = getOption(options, fieldName, defaultValue)
if isfield(options, fieldName)
    value = options.(fieldName);
else
    value = defaultValue;
end
if ~isscalar(value) || ~(islogical(value) || isnumeric(value))
    error('reconstructChannel:InvalidOption', 'Option %s must be a scalar logical value.', fieldName);
end
value = logical(value);
end

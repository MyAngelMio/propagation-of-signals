# Phase 5.3 Statistical Channel Generator — Model Design

## 1. Purpose and scope

Phase 5.3 implements the first statistical generator for the project. It is an empirical complete-Snapshot bootstrap model, not a generator based on independently fitted distributions for individual MPCs. A realization is produced by selecting one clean Snapshot from the requested scenario with replacement and retaining its complete 15-path tuple:

\[
\{\alpha_l,\tau_l,\nu_l\}_{l=1}^{15}.
\]

The model therefore preserves the measured joint pairing between complex path gain, delay, and Doppler within each Snapshot. It does not claim to generate arbitrary unseen propagation environments.

## 2. Model equations

For a measured source Snapshot at distance \(d_i\), the Phase 3 effective large-scale gain is

\[
G_{\mathrm{LS}}(d)=10^{-L_{\mathrm{eff}}(d)/10},
\qquad
L_{\mathrm{eff}}(d)=L_0+s\log_{10}(d/d_{\mathrm{ref}}).
\]

To move the complete measured Snapshot to a requested target distance \(d\), the generator applies one common amplitude factor to all 15 paths:

\[
\widetilde{\alpha}_{i,l}=
\frac{\alpha_{i,l}}{\sqrt{G_{\mathrm{LS}}(d_i)}},
\qquad
\alpha'_{i,l}=
\widetilde{\alpha}_{i,l}\sqrt{G_{\mathrm{LS}}(d)}.
\]

The generated response is then

\[
H(u,f;d)=\sum_{l=1}^{15}\alpha'_{i,l}
e^{+j2\pi\nu_{i,l}u}
e^{-j2\pi f\tau_{i,l}}.
\]

The positive Doppler phase convention and delay phase convention are the same as in Phase 5.2 and Phase 4.3. No additional carrier phase, random phase, shadow-fading term, LOS path, or unit-power normalization is introduced.

The Phase 3 gain is a relative/effective power model. It is not an absolute calibrated path loss, so generated power is also reported as effective model power rather than absolute received power.

## 3. MATLAB interface

### `model/generateStatisticalChannel.m`

```matlab
[channel, generationInfo] = generateStatisticalChannel( ...
    parameters, scenarioId, request)
```

Required `request` fields:

- `targetDistance_m`: scalar horizontal distance, restricted to the measured range of the selected scenario;
- `numRealizations`: positive integer;
- `localTime_s`: local time grid in seconds;
- `frequencyOffset_Hz`: baseband frequency-offset grid in Hz;
- `randomSeed`: integer seed for reproducible complete-Snapshot sampling.

The function loads the clean data through the Phase 5.1 interface. It does not mix scenarios and restores the caller's MATLAB RNG state after sampling.

## 4. Output contract

The `channel` structure contains, for every realization:

- scenario ID, realization ID, clean Snapshot row, and original Snapshot ID;
- source distance, target distance, and measurement timestamp;
- original and distance-scaled complex `alpha`;
- `tau_s` and audit copy `tau_us`;
- `nu_Hz` / `doppler_Hz`;
- source and target effective gains and amplitude/power scale factors;
- path gains with dimensions `realization × local-time × MPC`;
- frequency response, envelope, and power with dimensions `realization × local-time × frequency`;
- a discrete impulse-response representation containing path gains, delays, and path powers.

The channel is represented as discrete MPC groups. No sampled Dirac-delta array is constructed.

`generationInfo` records data origin, units, distance range, seed, scaling rule, and explicit flags confirming that independent MPC sampling, random phase, and shadow fading were not used.

## 5. Sampling and usage boundaries

1. Sampling is uniform over the clean Snapshot rows with replacement.
2. The complete Snapshot is the atomic empirical sample; the 15 MPCs are never sampled independently or re-paired across Snapshots.
3. Scenario I and Scenario II retain separate parameter sets.
4. Target distances outside the measured range are rejected rather than extrapolated.
5. The model describes local-time evolution of a selected Snapshot. It does not establish continuous phase continuity between different measured Snapshots.
6. Phase 4.2 Rician K-factor is not used to force or adjust generated amplitudes; it remains an effective statistical reference for the normalized narrowband envelope.
7. No independence between \(\alpha\), \(\tau\), and \(\nu\) is assumed beyond the empirical complete-Snapshot resampling.

## 6. Demonstration configuration

`model/phase5_3_main.m` generates 1000 realizations per scenario at the median clean-Snapshot distance, using local time \(u=0\) and frequency offset \(f=0\) for distribution comparisons. It additionally creates a separate four-realization local-time demonstration over \([-20,20]\) ms at \(f=0\). The distribution results are therefore bootstrap comparisons, not new Phase 4 fits.


function phase4_5_main()
%PHASE4_5_MAIN Integrate the completed Phase 4 small-scale results.
%
% This program intentionally performs aggregation and consistency checks only.
% It does not re-implement the PDP, Doppler, envelope-fit, ACF, or frequency
% correlation calculations from Phases 4.1-4.4.
projectRoot = fileparts(fileparts(mfilename('fullpath')));
review = readtable(fullfile(projectRoot,'src','envelope_review.csv'),'TextType','string');
band = readtable(fullfile(projectRoot,'results','tables','phase4_4_snapshot_coherence_bandwidth.csv'),'TextType','string');
outputRoot = fullfile(projectRoot, 'phase4_5');
tableRoot = fullfile(outputRoot, 'tables');
figureRoot = fullfile(outputRoot, 'figures');
if ~isfolder(tableRoot), mkdir(tableRoot); end
if ~isfolder(figureRoot), mkdir(figureRoot); end

phase41File = fullfile(projectRoot, 'results', 'tables', ...
    'phase4_1_snapshot_pdp_doppler_features.csv');
phase42File = fullfile(projectRoot, 'results', 'tables', ...
    'phase4_2_distribution_fit_summary.csv');
phase43File = fullfile(projectRoot, 'results', 'tables', ...
    'phase4_3_doppler_summary.csv');
phase44File = fullfile(projectRoot, 'results', 'tables', ...
    'phase4_4_coherence_bandwidth_summary.csv');
requiredFiles = {phase41File, phase42File, phase43File, phase44File};
for k = 1:numel(requiredFiles)
    assert(isfile(requiredFiles{k}), 'Missing Phase 4 input: %s', requiredFiles{k});
end

opts = detectImportOptions(phase41File, 'TextType', 'string');
phase41 = readtable(phase41File, opts);
opts = detectImportOptions(phase42File, 'TextType', 'string');
phase42 = readtable(phase42File, opts);
opts = detectImportOptions(phase43File, 'TextType', 'string');
phase43 = readtable(phase43File, opts);
opts = detectImportOptions(phase44File, 'TextType', 'string');
phase44 = readtable(phase44File, opts);

scenarios = ["Scenario I", "Scenario II"]';
heights = [25; 90];
expectedSnapshots = [83; 57];
assert(height(phase41) == sum(expectedSnapshots), ...
    'Phase 4.1 Snapshot count mismatch.');
assert(all(phase41.NumValidMPCs == 15), 'A Snapshot does not contain 15 MPCs.');
assert(all(height(phase41(phase41.Scenario == scenarios(1), :)) == expectedSnapshots(1)) && ...
       all(height(phase41(phase41.Scenario == scenarios(2), :)) == expectedSnapshots(2)), ...
       'Scenario Snapshot counts do not match the clean dataset.');

scene = repmat(struct(), 2, 1);
for s = 1:2
    scenario = scenarios(s);
    rows41 = phase41(phase41.Scenario == scenario, :);
    rows42 = phase42(phase42.Scenario == scenario, :);
    row43 = phase43(phase43.Scenario == scenario, :);
    row44 = phase44(phase44.Scenario == scenario, :);
    rician = rows42(rows42.Distribution == "Rician", :);
    rayleigh = rows42(rows42.Distribution == "Rayleigh", :);
    nakagami = rows42(rows42.Distribution == "Nakagami-m", :);
    assert(height(rician) == 1 && height(row43) == 1 && height(row44) == 1, ...
        'Missing unique summary row for %s.', scenario);

    [meanDelayQ1, meanDelayMedian, meanDelayQ3] = localStats(rows41.MeanDelay_us);
    [dopplerMeanQ1, dopplerMeanMedian, dopplerMeanQ3] = ...
        localStats(rows41.PowerWeightedMeanDoppler_Hz);
    [dopplerSpreadQ1, dopplerSpreadMedian, dopplerSpreadQ3] = ...
        localStats(rows41.PowerWeightedDopplerSpread_Hz);

    scene(s).Scenario = scenario;
    scene(s).FlightHeight_m = heights(s);
    scene(s).CleanSnapshots = expectedSnapshots(s);
    scene(s).MPCPerSnapshot = 15;
    scene(s).BestEnvelopeDistribution = reviewedEnvelopeChoice(rows42,review,scenario);
    b = band(band.Scenario==scenario,:);
    assert(isequal(b.SnapshotIndex,rows41.SnapshotIndex),'Misaligned Phase 4.4 rows.');
    scene(s).MeanDelayMean_us = mean(rows41.MeanDelay_us);
    scene(s).MeanDelayIQR_us = meanDelayQ3-meanDelayQ1;
    scene(s).RMSDelaySpreadMean_us = mean(rows41.RMSDelaySpread_us);
    scene(s).RMSDelaySpreadIQR_us = row44.RMSDelaySpread_Q3_us-row44.RMSDelaySpread_Q1_us;
    scene(s).EqualSnapshotDopplerMeanIQR_Hz = dopplerMeanQ3-dopplerMeanQ1;
    scene(s).EqualSnapshotDopplerSpreadIQR_Hz = dopplerSpreadQ3-dopplerSpreadQ1;
    scene(s).ApproxBcMean_MHz = mean(b.RuleOfThumbBc50_MHz);
    scene(s).ApproxBcIQR_MHz = row44.RuleOfThumbBc50_Q3_MHz-row44.RuleOfThumbBc50_Q1_MHz;
    scene(s).StrictBc50Mean_MHz = mean(b.CorrelationBc50_MHz,'omitnan');
    scene(s).StrictBc50IQR_MHz = row44.CorrelationBc50_Q3_MHz-row44.CorrelationBc50_Q1_MHz;
    scene(s).RicianK = rician.RicianK;
    scene(s).RicianK_dB = 10*log10(rician.RicianK);
    scene(s).RicianSigma = rician.RicianSigma;
    scene(s).RicianS = rician.RicianS;
    scene(s).RicianAIC = rician.AIC;
    scene(s).RicianBIC = rician.BIC;
    scene(s).RicianKS = rician.KSStatistic;
    scene(s).RicianBootstrapKSP = rician.KSParametricBootstrapPValue;
    scene(s).RayleighAIC = rayleigh.AIC;
    scene(s).NakagamiAIC = nakagami.AIC;
    scene(s).MeanDelayQ1_us = meanDelayQ1;
    scene(s).MeanDelayMedian_us = meanDelayMedian;
    scene(s).MeanDelayQ3_us = meanDelayQ3;
    scene(s).RMSDelaySpreadQ1_us = row44.RMSDelaySpread_Q1_us;
    scene(s).RMSDelaySpreadMedian_us = row44.RMSDelaySpread_Median_us;
    scene(s).RMSDelaySpreadQ3_us = row44.RMSDelaySpread_Q3_us;
    scene(s).EqualSnapshotMeanDoppler_Hz = row43.EqualSnapshotMeanDoppler_Hz;
    scene(s).EqualSnapshotMedianDoppler_Hz = row43.EqualSnapshotMedianDoppler_Hz;
    scene(s).EqualSnapshotDopplerMeanQ1_Hz = dopplerMeanQ1;
    scene(s).EqualSnapshotDopplerMeanMedian_Hz = dopplerMeanMedian;
    scene(s).EqualSnapshotDopplerMeanQ3_Hz = dopplerMeanQ3;
    scene(s).EqualSnapshotMeanDopplerSpread_Hz = row43.EqualSnapshotMeanDopplerSpread_Hz;
    scene(s).EqualSnapshotMedianDopplerSpread_Hz = row43.EqualSnapshotMedianDopplerSpread_Hz;
    scene(s).EqualSnapshotDopplerSpreadQ1_Hz = dopplerSpreadQ1;
    scene(s).EqualSnapshotDopplerSpreadMedian_Hz = dopplerSpreadMedian;
    scene(s).EqualSnapshotDopplerSpreadQ3_Hz = dopplerSpreadQ3;
    scene(s).GlobalPowerWeightedMeanDoppler_Hz = row43.GlobalPowerWeightedMeanDoppler_Hz;
    scene(s).GlobalPowerWeightedDopplerSpread_Hz = row43.GlobalPowerWeightedDopplerSpread_Hz;
    scene(s).EqualSnapshotEnergy5Percent_Hz = row43.EqualSnapshotEnergy5Percent_Hz;
    scene(s).EqualSnapshotEnergy95Percent_Hz = row43.EqualSnapshotEnergy95Percent_Hz;
    scene(s).GlobalEnergy5Percent_Hz = row43.GlobalEnergy5Percent_Hz;
    scene(s).GlobalEnergy95Percent_Hz = row43.GlobalEnergy95Percent_Hz;
    scene(s).ACFMagnitudeAt5ms = row43.EqualSnapshotACFMagnitudeAt5ms;
    scene(s).ACFMagnitudeAt10ms = row43.EqualSnapshotACFMagnitudeAt10ms;
    scene(s).ACFMagnitudeAt20ms = row43.EqualSnapshotACFMagnitudeAt20ms;
    scene(s).ApproxBcQ1_MHz = row44.RuleOfThumbBc50_Q1_MHz;
    scene(s).ApproxBcMedian_MHz = row44.RuleOfThumbBc50_Median_MHz;
    scene(s).ApproxBcQ3_MHz = row44.RuleOfThumbBc50_Q3_MHz;
    scene(s).StrictBc50ResolvedCount = row44.Bc50ThresholdReachedCount;
    scene(s).StrictBc50UnresolvedCount = row44.Bc50UnresolvedCount;
    scene(s).StrictBc50Median_MHz = row44.CorrelationBc50_Median_MHz;
    scene(s).StrictBc50Q1_MHz = row44.CorrelationBc50_Q1_MHz;
    scene(s).StrictBc50Q3_MHz = row44.CorrelationBc50_Q3_MHz;
    scene(s).DataOrigin = "clean dataset; Phase 4 results integrated";
end

comparison = struct2table(scene);
writetable(comparison, fullfile(tableRoot, ...
    'phase4_5_scenario_comparison.csv'), 'Encoding', 'UTF-8');

% Unified parameter table. Values are presentation strings so categorical
% entries such as the selected distribution and conditional classification
% can share the same table as numeric parameters.
parameterRows = cell(0, 13);
parameterRows(end+1,:) = {'Clean Snapshot count','Number of retained normal-state snapshots', ...
    localFmt(scene(1).CleanSnapshots), localFmt(scene(2).CleanSnapshots), 'count', ...
    'complete clean dataset count', 'Phase 2 clean dataset', 'measured_MPC_derived', NaN,NaN,NaN,NaN, ...
    'Scenario I: 83; Scenario II: 57.'};
parameterRows(end+1,:) = {'MPC per Snapshot','Number of MPC paths used to characterize one Snapshot', ...
    '15','15','count', 'fixed per Snapshot', 'Phase 1-4 input structure', 'measured_MPC_derived', NaN,NaN,NaN,NaN, ...
    'The 15 MPC are not 15 independent fading samples.'};
parameterRows(end+1,:) = {'Best envelope distribution','Distribution with the strongest combined fit evidence', ...
    char(scene(1).BestEnvelopeDistribution),char(scene(2).BestEnvelopeDistribution), ...
    'categorical','Review checked against AIC/BIC/KS/bootstrap','Phase 4.2','model_estimate_from_alpha',NaN,NaN,NaN,NaN, ...
    'An envelope fit does not establish geometric LOS.'};
parameterRows(end+1,:) = {'Rician K-factor','Deterministic-to-diffuse power ratio in the fitted Rician model', ...
    localFmt(scene(1).RicianK), localFmt(scene(2).RicianK), 'linear ratio', 'MLE fit to normalized coherent envelope', 'Phase 4.2', 'model_estimate_from_alpha', NaN,NaN,NaN,NaN, 'Do not interpret as direct LOS proof.'};
parameterRows(end+1,:) = {'Rician K-factor','Same fitted ratio on a logarithmic scale', ...
    localFmt(scene(1).RicianK_dB), localFmt(scene(2).RicianK_dB), 'dB', '10 log10(K)', 'Phase 4.2', 'model_estimate_from_alpha', NaN,NaN,NaN,NaN, 'Scenario I has the larger fitted deterministic component ratio.'};
parameterRows(end+1,:) = {'Rician fit AIC','AIC of the Rician fit; lower is better', ...
    localFmt(scene(1).RicianAIC), localFmt(scene(2).RicianAIC), 'dimensionless', 'MLE model comparison', 'Phase 4.2', 'model_estimate_from_alpha', NaN,NaN,NaN,NaN, 'AIC is compared with Rayleigh and Nakagami-m in the Phase 4.2 table.'};
parameterRows(end+1,:) = {'Rician fit BIC','BIC of the Rician fit; lower is better', ...
    localFmt(scene(1).RicianBIC), localFmt(scene(2).RicianBIC), 'dimensionless', 'MLE model comparison', 'Phase 4.2', 'model_estimate_from_alpha', NaN,NaN,NaN,NaN, 'Parameter count is penalized.'};
parameterRows(end+1,:) = {'Rician KS statistic','KS distance for the Rician fit; lower is better', ...
    localFmt(scene(1).RicianKS), localFmt(scene(2).RicianKS), 'dimensionless', 'parameter-bootstrap KS comparison', 'Phase 4.2', 'model_estimate_from_alpha', NaN,NaN,NaN,NaN, 'Bootstrap p-values are also retained in the comparison CSV.'};
parameterRows(end+1,:) = {'Mean Delay','Power-weighted mean MPC delay within one Snapshot', ...
    localFmt(scene(1).MeanDelayMedian_us), localFmt(scene(2).MeanDelayMedian_us), 'us', 'Snapshot median [Q1, Q3]', 'Phase 4.1', 'measured_MPC_derived', scene(1).MeanDelayQ1_us,scene(1).MeanDelayQ3_us,scene(2).MeanDelayQ1_us,scene(2).MeanDelayQ3_us, 'Q1-Q3 are shown in dedicated columns.'};
parameterRows(end+1,:) = {'RMS Delay Spread','Power-weighted temporal dispersion of the MPC delays', ...
    localFmt(scene(1).RMSDelaySpreadMedian_us), localFmt(scene(2).RMSDelaySpreadMedian_us), 'us', 'Snapshot median [Q1, Q3]', 'Phase 4.1 / 4.4', 'measured_MPC_derived', scene(1).RMSDelaySpreadQ1_us,scene(1).RMSDelaySpreadQ3_us,scene(2).RMSDelaySpreadQ1_us,scene(2).RMSDelaySpreadQ3_us, 'Smaller spread implies a broader approximate coherence bandwidth.'};
parameterRows(end+1,:) = {'Snapshot-mean Doppler','Mean of per-Snapshot power-weighted Doppler means', ...
    localFmt(scene(1).EqualSnapshotMeanDoppler_Hz), localFmt(scene(2).EqualSnapshotMeanDoppler_Hz), 'Hz', 'equal-Snapshot mean; separate median, Q1, Q3 and IQR', 'Phase 4.1 / 4.3', 'measured_MPC_derived', scene(1).EqualSnapshotDopplerMeanQ1_Hz,scene(1).EqualSnapshotDopplerMeanQ3_Hz,scene(2).EqualSnapshotDopplerMeanQ1_Hz,scene(2).EqualSnapshotDopplerMeanQ3_Hz, 'Scenario signs differ; geometry and flight direction may contribute.'};
parameterRows(end+1,:) = {'Snapshot-internal Doppler Spread','Mean of per-Snapshot power-weighted RMS Doppler spreads', ...
    localFmt(scene(1).EqualSnapshotMeanDopplerSpread_Hz), localFmt(scene(2).EqualSnapshotMeanDopplerSpread_Hz), 'Hz', 'equal-Snapshot mean; separate median, Q1, Q3 and IQR', 'Phase 4.1 / 4.3', 'measured_MPC_derived', scene(1).EqualSnapshotDopplerSpreadQ1_Hz,scene(1).EqualSnapshotDopplerSpreadQ3_Hz,scene(2).EqualSnapshotDopplerSpreadQ1_Hz,scene(2).EqualSnapshotDopplerSpreadQ3_Hz, 'This is not the same as the global all-MPC power-weighted spread.'};
parameterRows(end+1,:) = {'Global Doppler Mean','Mean Doppler after combining all clean MPC with power weights', ...
    localFmt(scene(1).GlobalPowerWeightedMeanDoppler_Hz), localFmt(scene(2).GlobalPowerWeightedMeanDoppler_Hz), 'Hz', 'all-MPC power-weighted scene statistic', 'Phase 4.3', 'measured_MPC_derived', NaN,NaN,NaN,NaN, 'High-power Snapshots receive more weight.'};
parameterRows(end+1,:) = {'Global Doppler Spread','RMS Doppler spread after combining all clean MPC with power weights', ...
    localFmt(scene(1).GlobalPowerWeightedDopplerSpread_Hz), localFmt(scene(2).GlobalPowerWeightedDopplerSpread_Hz), 'Hz', 'all-MPC power-weighted scene statistic', 'Phase 4.3', 'measured_MPC_derived', NaN,NaN,NaN,NaN, 'Scenario II is larger globally, but this does not imply larger local Snapshot spread.'};
parameterRows(end+1,:) = {'Model ACF magnitude at 5 ms','Magnitude of equal-Snapshot average model ACF', ...
    localFmt(scene(1).ACFMagnitudeAt5ms), localFmt(scene(2).ACFMagnitudeAt5ms), 'dimensionless', 'model ACF at local time lag 5 ms', 'Phase 4.3', 'model_derived_from_MPC_Doppler', NaN,NaN,NaN,NaN, 'Not an empirical continuous-time ACF.'};
parameterRows(end+1,:) = {'Model ACF magnitude at 10 ms','Magnitude of equal-Snapshot average model ACF', ...
    localFmt(scene(1).ACFMagnitudeAt10ms), localFmt(scene(2).ACFMagnitudeAt10ms), 'dimensionless', 'model ACF at local time lag 10 ms', 'Phase 4.3', 'model_derived_from_MPC_Doppler', NaN,NaN,NaN,NaN, 'Not an empirical continuous-time ACF.'};
parameterRows(end+1,:) = {'Model ACF magnitude at 20 ms','Magnitude of equal-Snapshot average model ACF', ...
    localFmt(scene(1).ACFMagnitudeAt20ms), localFmt(scene(2).ACFMagnitudeAt20ms), 'dimensionless', 'model ACF at local time lag 20 ms', 'Phase 4.3', 'model_derived_from_MPC_Doppler', NaN,NaN,NaN,NaN, 'Not an empirical continuous-time ACF.'};
parameterRows(end+1,:) = {'Approximate Coherence Bandwidth','RMS-delay-based reference bandwidth', ...
    localFmt(scene(1).ApproxBcMedian_MHz), localFmt(scene(2).ApproxBcMedian_MHz), 'MHz', 'median [Q1, Q3], Bc = 0.2/sigma_tau', 'Phase 4.4', 'theory_approximation', scene(1).ApproxBcQ1_MHz,scene(1).ApproxBcQ3_MHz,scene(2).ApproxBcQ1_MHz,scene(2).ApproxBcQ3_MHz, 'Do not mix with strict |rho|<=0.5 bandwidth.'};
parameterRows(end+1,:) = {'Strict Bc50 resolved count','Snapshots with first |rho|<=0.5 crossing in 0-50 MHz', ...
    localFmt(scene(1).StrictBc50ResolvedCount), localFmt(scene(2).StrictBc50ResolvedCount), 'count', 'out of clean Snapshot count', 'Phase 4.4', 'model_derived_from_MPC_PDP', NaN,NaN,NaN,NaN, 'Scenario I: 2/83; Scenario II: 0/57.'};
parameterRows(end+1,:) = {'Strict Bc50 median','Median of resolved first-crossing bandwidths only', ...
    localFmt(scene(1).StrictBc50Median_MHz), 'not resolved', 'MHz', 'resolved Snapshot subset only', 'Phase 4.4', 'model_derived_from_MPC_PDP', scene(1).StrictBc50Q1_MHz,scene(1).StrictBc50Q3_MHz,NaN,NaN, 'Too sparse for a stable scene-wide estimate; no extrapolation.'};
parameterRows(end+1,:) = {'Coherence Time','Range of local time lags over which ACF is approximately nonzero', ...
    'not estimated','not estimated','s', 'No unique operational ACF threshold was specified', 'Course theory / Phase 4.3', 'undetermined', NaN,NaN,NaN,NaN, 'Phase 4.3 ACF is model-derived; current data do not justify a unique Tc.'};
parameterRows(end+1,:) = {'Flat/Frequency-selective condition','Comparison between actual signal bandwidth B and Bc', ...
    'B << Bc: flat; B >> Bc: selective','B << Bc: flat; B >> Bc: selective','conditional', 'conditional theory statement', 'Course theory / Phase 4.4', 'theory_condition', NaN,NaN,NaN,NaN, 'No actual communication bandwidth was supplied.'};

parameterTable = cell2table(parameterRows, 'VariableNames', ...
    {'ParameterName','PhysicalMeaning','ScenarioIValue','ScenarioIIValue','Unit', ...
     'StatisticDefinition','SourcePhase','ParameterNature','ScenarioI_Q1','ScenarioI_Q3', ...
     'ScenarioII_Q1','ScenarioII_Q3','Notes'});
% Numeric statistics are separate from the human-readable display value.
keys = ["Mean Delay","RMS Delay Spread","Snapshot-mean Doppler", ...
    "Snapshot-internal Doppler Spread","Approximate Coherence Bandwidth","Strict Bc50 median"];
[found,idx] = ismember(keys,string(parameterTable.ParameterName));
assert(all(found));
for s = 1:2
    c = scene(s);
    prefix = erase(c.Scenario," ")+"_";
    avg = nan(height(parameterTable),1);
    med = avg;
    avg(idx) = [c.MeanDelayMean_us c.RMSDelaySpreadMean_us c.EqualSnapshotMeanDoppler_Hz ...
        c.EqualSnapshotMeanDopplerSpread_Hz c.ApproxBcMean_MHz c.StrictBc50Mean_MHz];
    med(idx) = [c.MeanDelayMedian_us c.RMSDelaySpreadMedian_us c.EqualSnapshotDopplerMeanMedian_Hz ...
        c.EqualSnapshotDopplerSpreadMedian_Hz c.ApproxBcMedian_MHz c.StrictBc50Median_MHz];
    parameterTable.(prefix+"Mean") = avg;
    parameterTable.(prefix+"Median") = med;
    parameterTable.(prefix+"IQR") = parameterTable.(prefix+"Q3")-parameterTable.(prefix+"Q1");
end
parameterTable.QuantileMethod = repmat("linear: 1+(N-1)p",height(parameterTable),1);
writetable(parameterTable, fullfile(tableRoot, ...
    'phase4_5_small_scale_parameter_summary.csv'), 'Encoding', 'UTF-8');

% One compact figure with raw units kept in separate panels.
fig = figure('Visible','off','Color','w','Position',[100 100 1200 780]);
tiledlayout(2,2,'TileSpacing','compact','Padding','compact');
colors = [0.0000 0.4470 0.7410; 0.8500 0.3250 0.0980];
labels = {'Scenario I','Scenario II'};
localBar([scene.RicianK_dB], 'Rician K-factor (dB)', 'K-factor (dB)');
localBar([scene.RMSDelaySpreadMedian_us], 'RMS delay spread median', '\sigma_\tau (\mus)');
localBar([scene.GlobalPowerWeightedDopplerSpread_Hz], 'Global power-weighted Doppler spread', '\sigma_\nu (Hz)');
localBar([scene.ApproxBcMedian_MHz], 'Approximate coherence bandwidth', 'B_c approx. (MHz)');
sgtitle('Phase 4.5: core small-scale parameter comparison');
savefig(fig, fullfile(figureRoot, 'phase4_5_core_parameter_comparison.fig'));
exportgraphics(fig, fullfile(figureRoot, 'phase4_5_core_parameter_comparison.png'), 'Resolution', 180);
close(fig);

% Machine-readable MAT snapshot of the integration, without altering prior MAT files.
save(fullfile(outputRoot, 'phase4_5_integrated_results.mat'), 'comparison', 'parameterTable');

fprintf('Phase 4.5 complete. Outputs: %s\n', outputRoot);
fprintf('Scenario I: K=%.4f (%.2f dB), RMS delay median=%.6g us, approx Bc=%.6g MHz.\n', ...
    scene(1).RicianK, scene(1).RicianK_dB, scene(1).RMSDelaySpreadMedian_us, scene(1).ApproxBcMedian_MHz);
fprintf('Scenario II: K=%.4f (%.2f dB), RMS delay median=%.6g us, approx Bc=%.6g MHz.\n', ...
    scene(2).RicianK, scene(2).RicianK_dB, scene(2).RMSDelaySpreadMedian_us, scene(2).ApproxBcMedian_MHz);
fprintf('Strict Bc50 resolved: Scenario I %d/%d; Scenario II %d/%d.\n', ...
    scene(1).StrictBc50ResolvedCount, scene(1).CleanSnapshots, ...
    scene(2).StrictBc50ResolvedCount, scene(2).CleanSnapshots);

    function localBar(values, titleText, yLabelText)
        nexttile;
        b = bar(values, 0.55, 'FaceColor','flat');
        b.CData = colors;
        grid on; box on;
        set(gca,'XTick',1:2,'XTickLabel',labels,'FontSize',10);
        title(titleText,'FontWeight','normal');
        ylabel(yLabelText);
    end
end

function [q1,med,q3] = localStats(values)
assert(all(isfinite(values)) && ~isempty(values),'Invalid sample.');
q = sampleQuantile(values,[.25 .5 .75]);
q1 = q(1); med = q(2); q3 = q(3);
end

function textValue = localFmt(value)
if isempty(value) || ~isfinite(double(value))
    textValue = 'not resolved';
else
    textValue = sprintf('%.10g', double(value));
end
end

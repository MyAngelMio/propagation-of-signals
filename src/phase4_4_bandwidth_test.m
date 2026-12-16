function phase4_4_bandwidth_test()
% Read back the Phase 4.4 exports for Group 5. No fitting or file writes.
root = fileparts(fileparts(mfilename('fullpath')));
data = fullfile(root,'data','processed');
figs = fullfile(root,'results','figures','phase4_4');
csv = readtable(fullfile(root,'results','tables','phase4_4_snapshot_coherence_bandwidth.csv'));
combined = load(fullfile(data,'phase4_4_frequency_correlation_coherence_bandwidth.mat'), ...
    'allSnapshotTable','scenarioResults','allSummary');
T = combined.allSnapshotTable;
assert(height(T)==140 && all(combined.allSummary.RuleOfThumb_k==0.2));
assert(isequal(string(csv.Scenario),T.Scenario) && isequal(csv.SnapshotIndex,T.SnapshotIndex));
for field = ["RMSDelaySpread_s","RuleOfThumb_k","RuleOfThumbBc50_Hz", ...
        "RuleOfThumbBc50_MHz","CorrelationBc50_Hz","CorrelationBc50_MHz","CorrelationThresholdReached"]
    x = T.(field);
    y = csv.(field);
    assert(all((isnan(x)&isnan(y)) | abs(double(x)-double(y))<=1e-13*abs(double(x))));
end
assert(all(T.RuleOfThumb_k==0.2));
err = max(abs(T.RuleOfThumbBc50_Hz.*T.RMSDelaySpread_s-T.RuleOfThumb_k));
assert(err<1e-14 && isequal(T.RuleOfThumbBc50_Hz/1e6,T.RuleOfThumbBc50_MHz));
hit = T.CorrelationThresholdReached;
assert(isequal(hit,isfinite(T.CorrelationBc50_MHz)) && ...
    isequaln(T.CorrelationBc50_Hz/1e6,T.CorrelationBc50_MHz));
assert(all(isnan(T.CorrelationBc50_Hz(~hit))) && all(T.Scenario(hit)=="Scenario I"));
[ids,order] = sort(T.SnapshotIndex(hit));
bc = T.CorrelationBc50_MHz(hit);
assert(isequal(ids,[56;82]) && all(abs(bc(order)-[38.745654825;3.186733715])<1e-8));
fprintf('140 rows, max k error %.3g, unresolved %d\n',err,nnz(~hit));
stems = ["scenario_i__25_m","scenario_ii__90_m"];
counts = [83 57];
for k = 1:2
    a = load(fullfile(data,"phase4_4_"+stems(k)+".mat"),'result');
    r = a.result;
    rows = T(T.Scenario==string(r.scenario),:);
    assert(height(rows)==counts(k) && isequaln(rows,r.snapshotTable,combined.scenarioResults{k}.snapshotTable));
    [~,i] = min(abs(rows.RMSDelaySpread_us-median(rows.RMSDelaySpread_us)));
    assert(rows.SnapshotIndex(i)==r.representativeSnapshotIndex);
    fig = openfig(fullfile(figs,stems(k)+"_frequency_correlation.fig"),'invisible');
    guard = onCleanup(@() close(fig));
    line = findobj(fig,'Tag','Representative');
    assert(isscalar(line) && isequal(line.YData(:),abs(r.snapshotCorrelation(i,:).')));
    fprintf('%s representative #%d\n',r.scenario,rows.SnapshotIndex(i));
    clear guard
end
fig = openfig(fullfile(figs,'coherence_bandwidth_distribution.fig'),'invisible');
guard = onCleanup(@() close(fig));
points = findobj(fig,'Tag','ResolvedBc50');
assert(isscalar(points) && isequal(sort(points.XData(:)),sort(bc)) && all(points.YData==1));
disp('Bandwidth tables and saved figures passed.');
end

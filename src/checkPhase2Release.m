function checkPhase2Release(results,root)
% Group 5 release gate: both complete partitions must agree with raw MPCs.
ids = ["Scenario I","Scenario II"];
files = ["Omnidir_ScnI_freq2500_height25m_pindv0.mat", ...
    "Omnidir_ScnII_freq2500_height90m_pindv0.mat"];
approved = {17,[16;22;45]};
counts = [84 60];
assert(numel(results)==2,'phase2:Population','Expected both scenarios.');
for k = 1:2
    s = results{k};
    assert(isequal(s.validation.ok,true),'phase2:Validation','Validation failed for %s.',ids(k));
    t = s.featureTable;
    n = counts(k);
    reject = ~t.IncludedInCleanDataset;
    assert(all(string(t.Scenario)==ids(k)) && isequal(t.SnapshotIndex,(1:n)') && ...
        all(t.NumValidMPCs==15) && isequal(t.SnapshotIndex(reject),approved{k}) && ...
        isequaln(s.cleanTable,t(~reject,:)) && isequaln(s.excludedTable,t(reject,:)), ...
        'phase2:Partition','Invalid original IDs or approved partition.');
    assert(isequal(logical(t.PotentialOutlier),reject),'phase2:ReviewRequired', ...
        'Candidates differ from the approved list. Review before publishing.');
    raw = loadScenarioData(fullfile(root,'data','raw',replace(ids(k)," ","_"),files(k)));
    [keys,~,group] = unique([raw.dvecm(:),raw.tsm(:)],'rows','stable');
    assert(isequal(keys,[t.Distance_m,t.Time_s]) && all(accumarray(group,1)==15), ...
        'phase2:Grouping','Raw distance/time groups do not match the original rows.');
    idx = cell2mat(arrayfun(@(i)find(group==i)',(1:n)','UniformOutput',false));
    for mask = [~reject,reject]
        if any(mask & reject), d=s.excludedMPCData; else, d=s.cleanMPCData; end
        % A single excluded row must stay 1-by-15 even with column-vector sources.
        take = @(v) reshape(v(idx(mask,:)),nnz(mask),15);
        assert(isequal(d.originalSnapshotIndex,find(mask)) && d.numMPC==15 && ...
            d.numSnapshots==nnz(mask) && isequal(d.distance_m,take(raw.dvecm)) && ...
            isequal(d.time_s,take(raw.tsm)) && isequal(d.alpha,take(raw.asm)) && ...
            isequal(d.delay_us,take(raw.tausm)) && isequal(d.doppler_Hz,take(raw.vsm)) && ...
            all(isfinite(d.doppler_Hz),'all'),'phase2:Pairing','Raw MPC tuple mismatch.');
    end
end
end

function checks = review_exports_13_15()
% Read back public exports and exercise rejection paths without writing.
root = fileparts(fileparts(mfilename('fullpath')));
tables = fullfile(root,'results','tables');
processed = fullfile(root,'data','processed');
out = fullfile(root,'phase5_3');
[T,pool] = loadPhase2CleanDataset(root);
ids = ["Scenario I","Scenario II"];
stems = ["scenario_i__25_m","scenario_ii__90_m"];
summary = readtable(fullfile(out,'results','phase5_3_summary_statistics.csv'),'TextType','string');
P = readtable(fullfile(root,'phase4_5','tables','phase4_5_small_scale_parameter_summary.csv'),'TextType','string');
fit = readtable(fullfile(tables,'phase4_2_distribution_fit_summary.csv'),'TextType','string');
review = readtable(fullfile(root,'src','envelope_review.csv'),'TextType','string');
assert(isequal(sampleQuantile([1 3 5 7],[.25 .5 .75]),[2.5 4 5.5]));
for k=1:2
    id = ids(k);
    s = load(fullfile(processed,"phase2_features_"+stems(k)+".mat"));
    assert(isstruct(s.cleanMPCData) && isstruct(s.excludedMPCData) && ...
        all(s.featureTable.Scenario==id) && s.cleanMPCData.scenarioId==id && s.excludedMPCData.scenarioId==id);
    a = matchScenarioMPC(flip(pool),T,id);
    assert(isequal(a.alpha,s.cleanMPCData.alpha));
    matchScenarioMPC({s.excludedMPCData},s.excludedTable,id);
    for name = ["distance_m","time_s","originalSnapshotIndex"]
        bad = a;
        bad.(name)(1) = bad.(name)(1)+1;
        mustFail(@()matchScenarioMPC({bad},T,id),'group5:Identity','MPC match');
    end
    R = summary(summary.Scenario==id,:);
    for pair = ["RMS delay spread","Snapshot-internal Doppler Spread","Snapshot-mean Doppler"; ...
                "RMS delay spread","Doppler spread","Mean Doppler"]
        p = find(strcmpi(P.ParameterName,pair(1)));
        row = R(R.Metric==pair(2),:);
        assert(isscalar(p) && height(row)==1);
        for field = ["Mean","Median","Q1","Q3","IQR"]
            value = P.(erase(id," ")+"_"+field)(p);
            assert(abs(value-row.("Original"+field))<1e-10,'Summary mismatch: %s %s',pair(1),field);
        end
    end
    F = fit(fit.Scenario==id,:);
    label = reviewedEnvelopeChoice(F,review,id);
    F.AIC(F.Distribution==label) = max(F.AIC)+1;
    mustFail(@()reviewedEnvelopeChoice(F,review,id),'group5:ReviewRequired','Recheck');
end
v = readtable(fullfile(tables,'phase4_1_validation_summary.csv'),'TextType','string');
v = v(1,:);
v.MaxNormalizedPDPsumError = 1;
v.ValidationPassed = false;
mustFail(@()requirePDPValidation(v),'phase4_1_main:ValidationFailed','MaxNormalizedPDPsumError');
checks.counts = cellfun(@(d)d.numSnapshots,pool);
checks.cdfTail = zeros(1,2);
for stem = ["normalized_envelope_cdf","rms_delay_spread_distribution", ...
        "doppler_spread_distribution","random_realization_local_time_envelopes"]
    g = openfig(fullfile(out,'figures',"phase5_3_"+stem+".fig"),'invisible');
    guard = onCleanup(@()close(g));
    ax = findobj(g,'Type','axes');
    assert(numel(ax)==2 && isequal(ax(1).XLim,ax(2).XLim) && isequal(ax(1).YLim,ax(2).YLim) ...
        && isequal(ax(1).XTick,ax(2).XTick) && isequal(ax(1).YTick,ax(2).YTick));
    if stem=="normalized_envelope_cdf"
        for a = ax(:).'
            k = 1+contains(a.Title.String,'Scenario II');
            stairsObjects = findobj(a,'Type','stair');
            assert(numel(stairsObjects)==2);
            for h = stairsObjects(:).'
                assert(all(diff(h.XData)>0) && h.YData(1)==0 && h.YData(end)==1 && all(diff(h.YData)>=0));
            end
            line = findobj(a,'Type','line');
            r = fit(fit.Scenario==ids(k) & fit.Distribution=="Rician",:);
            sig = r.RicianSigma; s = r.RicianS;
            density = @(x)x/sig^2.*exp(-.5*((x-s)/sig).^2).*besseli(0,x*s/sig^2,1);
            tail = integral(density,line.XData(end),Inf,'AbsTol',1e-12);
            assert(tail>0 && abs(1-line.YData(end)-tail)<1e-7);
            checks.cdfTail(k) = tail;
        end
    elseif endsWith(stem,"distribution")
        hist = findobj(g,'Type','histogram');
        assert(numel(hist)==4 && all(arrayfun(@(h)isequal(h.BinEdges,hist(1).BinEdges) ...
            && abs(sum(h.Values)-1)<1e-12,hist)));
    else
        lines = findobj(g,'Type','line');
        assert(numel(lines)==8 && all(arrayfun(@(h)contains(h.DisplayName,'source #'),lines)));
    end
    clear guard
end
assert(all(checks.cdfTail>0));
fprintf('13-15 passed. Rician right tails %.10g / %.10g\n',checks.cdfTail);
end

function mustFail(call,id,detail)
try
    call();
catch e
    if strcmp(e.identifier,id) && contains(e.message,detail), return; end
    rethrow(e);
end
error('Expected failure %s',id);
end

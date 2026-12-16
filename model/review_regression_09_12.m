function review_regression_09_12()
% In-memory regression suite. Run with src and model on the path.
root = fileparts(fileparts(mfilename('fullpath')));
s = phase2_main(true);
bad = s;
bad{2}.validation.ok = false;
reject(@()checkPhase2Release(bad,root),'phase2:Validation');
bad = s;
bad{1}.cleanMPCData.delay_us(1,[1 2]) = bad{1}.cleanMPCData.delay_us(1,[2 1]);
reject(@()checkPhase2Release(bad,root),'phase2:Pairing');
bad = s;
bad{2}.cleanMPCData.alpha(:,15) = [];
reject(@()checkPhase2Release(bad,root),'phase2:Pairing');
bad = s;
bad{2}.featureTable.SnapshotIndex(1) = 2;
reject(@()checkPhase2Release(bad,root),'phase2:Partition');
bad = s;
features = s{1}.features;
features.outlierAssessment.flagPotentialOutlier(1) = true;
t = makeSnapshotFeatureTable(features);
assert(t.IncludedInCleanDataset(1) && ~t.IncludedInCleanDataset(17));
bad{1}.featureTable = t;
bad{1}.cleanTable = t(t.IncludedInCleanDataset,:);
reject(@()checkPhase2Release(bad,root),'phase2:ReviewRequired');
phase5_1_validation_test(root);
out = phase5_3_main(root,true);
p = out.parameters;
ref = load(fullfile(root,'data','processed','phase4_1_pdp_doppler.mat'),'allSnapshotTable');
saved = load(fullfile(root,'phase5_3','results','phase5_3_1000_realizations.mat'),'statsData');
for k = 1:2
    id = p.scenarioIds(k);
    d = loadCleanMPCData(id,root);
    T = ref.allSnapshotTable(string(ref.allSnapshotTable.Scenario)==id,:);
    old = saved.statsData{k}.generated;
    baseline = struct('targetDistance_m',median(d.snapshotDistance_m), ...
        'numRealizations',1000,'localTime_s',0,'frequencyOffset_Hz',0);
    checkGeneratedMPC(old,d,p.scenarios(k).largeScale,baseline,T);
    assert(isequal(old.frequencyResponse,out.statsData{k}.generated.frequencyResponse), ...
        'Historical response changed.');
    q = struct('targetDistance_m',250,'numRealizations',6,'randomSeed',0, ...
        'localTime_s',[-.001 .003],'frequencyOffset_Hz',[-2e6 0 1e6]);
    cases = {'targetDistance_m',250+2i; 'targetDistance_m','2'; 'randomSeed',"1"; ...
        'numRealizations',2i; 'localTime_s',ones(2); 'frequencyOffset_Hz',[NaN 0]};
    for j = 1:size(cases,1)
        bad = q;
        bad.(cases{j,1}) = cases{j,2};
        reject(@()generateStatisticalChannel(p,id,bad),'generateStatisticalChannel:InvalidNumericInput');
    end
    for seed = [-1 1.25 2^32]
        bad = q;
        bad.randomSeed = seed;
        reject(@()generateStatisticalChannel(p,id,bad),'generateStatisticalChannel:InvalidRandomSeed');
    end
    badP = p;
    badP.scenarios(k).largeScale.interceptEffectiveLoss_dB = 5000;
    reject(@()generateStatisticalChannel(badP,id,q),'generateStatisticalChannel:InvalidGain');
    check = @(g)checkGeneratedMPC(g,d,p.scenarios(k).largeScale,q,T);
    g = generateStatisticalChannel(p,id,q);
    check(g);
    for field = ["nu_Hz","tau_s","alpha"]
        bad = g;
        bad.(field) = circshift(g.(field),1,2);
        reject(@()check(bad),'checkGenerated:Pairing');
    end
    bad = g;
    bad.frequencyResponse = permute(g.frequencyResponse,[1 3 2]);
    reject(@()check(bad),'checkGenerated:Shape');
    bad = g;
    bad.frequencyResponse(1,2,3) = -bad.frequencyResponse(1,2,3);
    reject(@()check(bad),'checkGenerated:Response');
    badT = T;
    badT.PowerWeightedMeanDoppler_Hz = T.PowerWeightedMeanDoppler_Hz+1;
    reject(@()checkGeneratedMPC(g,d,p.scenarios(k).largeScale,q,badT),'checkGenerated:Statistics');
    q.randomSeed = 2^32-1;
    q.samplingMode = "nearest";
    q.neighborCount = 8;
    g = generateStatisticalChannel(p,id,q);
    checkGeneratedMPC(g,d,p.scenarios(k).largeScale,q,T);
    disp(out.validation.independentChecks(k));
end
disp('Review 09-12 passed.');
end

function reject(call,id)
try
    call();
catch e
    if strcmp(e.identifier,id), return; end
    rethrow(e);
end
error('review:Accepted','Expected %s',id);
end

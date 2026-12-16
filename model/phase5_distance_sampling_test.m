function phase5_distance_sampling_test()
% Audit 02. Read-only generator regression and blocked distance validation.
root = fileparts(fileparts(mfilename('fullpath')));
p = channelModelParameters(root);
for id = p.scenarioIds.'
    d = loadCleanMPCData(id,root);
    x = d.snapshotDistance_m;
    limits = [min(x) max(x)];
    fprintf('Clean endpoints %.17g %.17g; Phase 3 %.17g %.17g\n',limits, ...
        p.scenarios(p.scenarioIds==id).distanceRange_m);
    req = struct('targetDistance_m',median(x),'numRealizations',1000, ...
        'randomSeed',42,'localTime_s',[0 .002],'frequencyOffset_Hz',[0 1e6]);
    state = rng;
    [base,meta] = generateStatisticalChannel(p,id,req);
    assert(isequal(state,rng) && ~meta.distanceConditionsSampling);
    stream = RandStream('mt19937ar','Seed',42);
    assert(isequal(base.cleanSnapshotRow,randi(stream,numel(x),1000,1)));
    req.samplingMode = "nearest";
    req.neighborCount = 8;
    for outside = limits+[-1e-6 1e-6]
        req.targetDistance_m = outside;
        try
            generateStatisticalChannel(p,id,req);
            error('Unexpected extrapolation');
        catch e
            assert(strcmp(e.identifier,'generateStatisticalChannel:DistanceExtrapolation'));
        end
    end
    for target = [min(x),median(x),max(x)]
        req.targetDistance_m = target;
        [g,info] = generateStatisticalChannel(p,id,req);
        again = generateStatisticalChannel(p,id,req);
        assert(isequal(g,again) && info.distanceConditionsSampling);
        r = g.cleanSnapshotRow;
        gap = sort(abs(x-target));
        assert(numel(unique(r))==8 && all(abs(g.sourceMinusTarget_m)<=gap(8)));
        assert(isequal(g.tau_s,d.tau_s(r,:)) && isequal(g.nu_Hz,d.nu_Hz(r,:)));
        assert(isequal(g.alpha_original,d.alpha(r,:)) && isequal(g.measurementTime_s,d.snapshotTime_s(r)));
        assert(isequal(g.originalSnapshotIndex,d.snapshotIndex(r)) && all(isfinite(g.frequencyResponse),'all'));
        for row = unique(r).'
            j = find(r==row,1);
            a = reconstructChannel(d,row,req.localTime_s,req.frequencyOffset_Hz);
            b = squeeze(g.frequencyResponse(j,:,:));
            assert(norm(b-a.frequencyResponse*g.amplitudeScaleFactor(j))<1e-12*norm(b));
        end
        fprintf('%s target %.3f m: max pool gap %.3f m\n',id,target,info.maxCandidateGap_m);
    end
    req.neighborCount = 1;
    exact = generateStatisticalChannel(p,id,req);
    assert(all(exact.sourceMinusTarget_m==0) && all(exact.powerScaleFactor==1));
    for bad = [0 1.5 numel(x)+1 NaN]
        rejected = false;
        try
            nearestSnapshotRows(x,median(x),bad);
        catch
            rejected = true;
        end
        assert(rejected);
    end

    % Score the exact discrete sampling distributions, without Monte Carlo noise.
    w = abs(d.alpha).^2;
    w = w./sum(w,2);
    mu = sum(w.*d.nu_Hz,2);
    spread = sqrt(sum(w.*(d.nu_Hz-mu).^2,2));
    y = [d.featureRows.MeanDelay_us d.featureRows.RMSDelaySpread_us mu spread];
    [~,order] = sort(x);
    fold = zeros(size(x));
    fold(order) = ceil((1:numel(x))*7/numel(x));
    fprintf('%s CRPS: mean delay(us), RMS(us), mean Doppler(Hz), spread(Hz)\n',id);
    for k = [Inf 4 8 12]
        scores = [];
        for block = 2:6
            train = find(fold~=block);
            for i = find(fold==block).'
                rows = train;
                if isfinite(k)
                    rows = train(nearestSnapshotRows(x(train),x(i),k));
                end
                assert(~any(fold(rows)==block));
                z = y(rows,:);
                pairDiff = abs(reshape(z,[],1,4)-reshape(z,1,[],4));
                scores(end+1,:) = mean(abs(z-y(i,:)),1) - ...
                    0.5*reshape(mean(pairDiff,[1 2]),1,4); %#ok<AGROW>
            end
        end
        fprintf('n=%d k=%g %.6f %.6f %.6f %.6f\n',size(scores,1),k,mean(scores,1));
    end
end
disp('Distance sampling checks passed.');
end

function phase5_delay_reference_test()
% Read-only regression check for audit item 01. Run from the model path.
root = fileparts(fileparts(mfilename('fullpath')));
baseline = phase5_1_validation_test(root);
assert(baseline.ok);
p = channelModelParameters(root);
ref = p.delayReference;
assert(~ref.absoluteCalibrationConfirmed && ~ref.geometricRangingSupported ...
    && ~ref.offsetCorrectionApplied);
ids = ["Scenario I","Scenario II"];
expected = {setdiff(1:84,17),setdiff(1:60,[16 22 45])};
for k = 1:2
    d = loadCleanMPCData(ids(k),root);
    assert(isequal(ref,d.delayReference) && isequal(d.snapshotIndex,expected{k}'));
    [~,name,ext] = fileparts(d.source.rawMATFile);
    raw = load(fullfile(root,'data','raw',replace(ids(k)," ","_"),name+ext), ...
        'clusteringAnalysisResults');
    y = raw.clusteringAnalysisResults;
    [pairs,~,group] = unique([y.dvecm(:),y.tsm(:)],'rows','stable');
    assert(y.N == 15 && all(accumarray(group,1)==15));
    idx = cell2mat(arrayfun(@(i)find(group==i)',d.snapshotIndex,'UniformOutput',false));
    assert(isequal(pairs(d.snapshotIndex,:),[d.snapshotDistance_m,d.snapshotTime_s]));
    tau = double(y.tausm(idx))*1e-6;
    assert(isequal(tau,d.tau_s) && isequal(y.asm(idx),d.alpha) && isequal(y.vsm(idx),d.nu_Hz));
    w = abs(d.alpha).^2;
    [~,peak] = max(w,[],2);
    w = w./sum(w,2);
    mu = sum(w.*tau,2);
    rms0 = sqrt(sum(w.*(tau-mu).^2,2));
    assert(max(abs(mu*1e6-d.featureRows.MeanDelay_us))<1e-10);
    assert(max(abs(rms0*1e6-d.featureRows.RMSDelaySpread_us))<1e-10);
    bound = d.snapshotDistance_m/299792458;
    strong = tau(sub2ind(size(tau),(1:d.numSnapshots)',peak));
    diff_us = (mu-bound)*1e6;
    fprintf('%s N=%d below mean/peak/path=%d/%d/%d min/median/max(us)=%.8f %.8f %.8f\n', ...
        ids(k),d.numSnapshots,nnz(mu<bound),nnz(strong<bound),nnz(tau<bound), ...
        min(diff_us),median(diff_us),max(diff_us));

    % Artificial common shift in a private copy only, not a calibration.
    delta = 1e-7;
    shifted = d;
    shifted.tau_s = tau + delta;
    shifted.tau_us = shifted.tau_s*1e6;
    mu1 = sum(w.*shifted.tau_s,2);
    rms1 = sqrt(sum(w.*(shifted.tau_s-mu1).^2,2));
    err = [max(abs(mu1-mu-delta)),max(abs(rms1-rms0)),0,0];
    f = 0:1e4:50e6;
    rotation = exp(-2i*pi*delta*f);
    for i = 1:d.numSnapshots
        [a,info] = reconstructChannel(d,i,0,f);
        assert(isequal(info.delayReference,ref) && isequal(a.delayReference,ref));
        b = reconstructChannel(shifted,i,0,f);
        err(3) = max(err(3),max(abs(b.frequencyResponse-a.frequencyResponse.*rotation)) ...
            /sum(abs(d.alpha(i,:))));
        rho = w(i,:)*exp(-2i*pi*tau(i,:).'*f);
        rho1 = w(i,:)*exp(-2i*pi*shifted.tau_s(i,:).'*f);
        err(4) = max(err(4),max(abs(abs(rho1)-abs(rho))));
        assert(isequal(find(abs(rho)<=0.5,1),find(abs(rho1)<=0.5,1)));
    end
    fprintf('max errors mean(s)/RMS(s)/H scaled/|rho|: %.3g %.3g %.3g %.3g\n',err);
    assert(all(err < [1e-18 1e-18 1e-10 1e-10]));
    req = struct('targetDistance_m',median(d.snapshotDistance_m),'numRealizations',10, ...
        'localTime_s',0,'frequencyOffset_Hz',[0 1e6],'randomSeed',42);
    [g,info] = generateStatisticalChannel(p,ids(k),req);
    assert(isequal(g.delayReference,ref) && isequal(info.delayReference,ref));
    assert(~info.targetDistanceAdjustsDelay && isequal(g.tau_s,tau(g.cleanSnapshotRow,:)));
end
disp('Delay reference checks passed.');
end

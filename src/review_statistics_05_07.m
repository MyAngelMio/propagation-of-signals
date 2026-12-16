function review_statistics_05_07()
% Independent, read-only checks. Never change the approved population.
root = fileparts(fileparts(mfilename('fullpath')));
tab = fullfile(root,'results','tables');
allRows = readtable(fullfile(tab,'phase2_snapshot_features.csv'));
env = readtable(fullfile(tab,'phase4_2_snapshot_channel_envelopes.csv'));
fits = readtable(fullfile(tab,'phase4_2_distribution_fit_summary.csv'));
raw = load(fullfile(root,'data','processed','phase2_clean_mpc_data.mat'));
for k = 1:2
    names = ["Scenario I","Scenario II"];
    id = names(k);
    E = env(string(env.Scenario)==id,:);
    X = E.NormalizedEnvelope_r;
    [r,i] = min(X);
    X(i) = [];
    F = fits(string(fits.Scenario)==id,:);
    S = fitEnvelopeDistributions(X,id,100,42);
    fprintf('%s hold out #%d r=%.6f\n',id,E.SnapshotIndex(i),r);
    for sample = {F,S}
        t = sample{1};
        ric = string(t.Distribution)=="Rician";
        nak = string(t.Distribution)=="Nakagami-m";
        fprintf('n=%d K=%.6f deltaAIC=%.6f\n',t.NumSamples(ric),t.RicianK(ric),t.AIC(nak)-t.AIC(ric));
    end
    d = raw.cleanMPCData{k};
    assert(isequal(d.originalSnapshotIndex,E.SnapshotIndex));
    P = abs(d.alpha).^2;
    w = P./sum(P,2);
    mu = sum(w.*d.doppler_Hz,2);
    v = sum(w.*(d.doppler_Hz-mu).^2,2);
    rho = sum(w.*exp(2i*pi*.020*d.doppler_Hz),2);
    fprintf('mean row RMS=%.6f\n',mean(sqrt(v)));
    for weights = {ones(size(mu))/numel(mu),sum(P,2)/sum(P,'all')}
        q = weights{1};
        within = sum(q.*v);
        between = sum(q.*(mu-sum(q.*mu)).^2);
        mixed = sum(q.*w.*(d.doppler_Hz-sum(q.*mu)).^2,'all');
        assert(abs(mixed-within-between)<1e-10);
        fprintf('mix=%.6f between=%.4f%% absMean=%.6f meanAbs=%.6f\n', ...
            sqrt(mixed),100*between/mixed,abs(sum(q.*rho)),sum(q.*abs(rho)));
    end
    T = allRows(string(allRows.Scenario)==id,:);
    for subset = {T,T(logical(T.IncludedInCleanDataset),:)}
        t = subset{1};
        A = [ones(height(t),1),log10(t.Distance_m)];
        b = A\(-t.TotalMultipathPower_dB);
        fprintf('nRows=%d median=%.6f %.6f %.6f n=%.6f L0=%.6f std=%.6f\n', ...
            height(t),median(t.TotalMultipathPower_dB),median(t.MeanDelay_us), ...
            median(t.RMSDelaySpread_us),b(2)/10,b(1),std(-t.TotalMultipathPower_dB-A*b));
    end
end
end

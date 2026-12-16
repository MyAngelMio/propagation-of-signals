function rows = nearestSnapshotRows(distance_m, target_m, k)
% Candidate indices in the supplied pool. Break exact ties by input row.
validateattributes(k,{'numeric'},{'real','scalar','finite','integer','positive','<=',numel(distance_m)});
[~,idx] = sort(abs(distance_m(:)-target_m),'ascend');
rows = idx(1:k);
end

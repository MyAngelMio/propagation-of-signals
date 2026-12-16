function d = matchScenarioMPC(pool,T,id)
% Match complete records, including legacy MAT files without scenarioId.
id = string(id);
names = ["Scenario I","Scenario II"];
heights = [25 90];
k = find(names==id);
t = T(string(T.Scenario)==id,:);
assert(isscalar(k) && ~isempty(t) && all(t.FlightHeight_m==heights(k)) && ...
    numel(unique(t.SnapshotIndex))==height(t),'group5:InvalidRows','Invalid rows for %s.',id);
matches = [];
for j = 1:numel(pool)
    a = pool{j};
    if ~isstruct(a) || ~isscalar(a) || ~isfield(a,'originalSnapshotIndex') || ...
            ~isequal(a.originalSnapshotIndex(:),t.SnapshotIndex), continue; end
    if isfield(a,'scenarioId') && string(a.scenarioId)~=id, continue; end
    if isfield(a,'flightHeight_m') && a.flightHeight_m~=heights(k), continue; end
    if a.numSnapshots==height(t) && a.numMPC==15 && ...
            isequal(size(a.distance_m),size(a.time_s),[height(t) 15]) && ...
            all(abs(a.distance_m-t.Distance_m)<1e-9,'all') && ...
            all(abs(a.time_s-t.Time_s)<1e-9,'all') && ...
            all(abs(a.snapshotDistance_m(:)-t.Distance_m)<1e-9) && ...
            all(abs(a.snapshotTime_s(:)-t.Time_s)<1e-9)
        matches(end+1) = j; %#ok<AGROW>
    end
end
assert(isscalar(matches),'group5:Identity','Expected one MPC match for %s by ID, distance and time.',id);
d = pool{matches};
end

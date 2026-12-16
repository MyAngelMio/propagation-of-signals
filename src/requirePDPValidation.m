function requirePDPValidation(v)
% Report actual failed columns instead of referencing a nonexistent Errors field.
flags = ["AllRowsClean","NoPotentialOutliers","AllSnapshotsHave15MPC", ...
    "WeightedMeanDopplerInMPCRange","DopplerSpreadNonnegative","AllFinite","ValidationPassed"];
failed = flags(~arrayfun(@(name)isequal(v.(name),true),flags));
for name = ["MaxPowerFormulaError","MaxNormalizedPDPsumError"]
    if ~isfinite(v.(name)) || v.(name)>=1e-12
        failed(end+1) = name+"="+string(v.(name));
    end
end
if ~isempty(failed)
    error('phase4_1_main:ValidationFailed','%s validation failed: %s', ...
        string(v.Scenario),strjoin(failed,' | '));
end
end

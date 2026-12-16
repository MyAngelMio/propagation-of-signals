function receipt = reproduce_group5()
% Run in a fresh MATLAB session in a separate checkout. Existing outputs
% are deliberately refused: no saved analysis can satisfy a missing stage.
root = fileparts(mfilename('fullpath'));
oldDir = pwd;
oldPath = path;
restore = onCleanup(@()restoreSession(oldDir,oldPath)); %#ok<NASGU>
cd(root);
addpath(fullfile(root,'src'),fullfile(root,'model'));
assert(strcmp(which('main'),fullfile(root,'src','main.m')),'Unexpected Phase 1 entry point.');
assert(~isfolder(fullfile(root,'data','processed')) && ~isfolder(fullfile(root,'results')), ...
    'group5:ExistingOutputs','Run in an empty copy containing only src, model, data/raw and this entry point.');
receipt = struct('version',version,'started',datetime('now'));
main();
phase2_main();
phase3_main();
phase4_1_main();
phase4_2_main();
phase4_3_main();
phase4_4_main();
phase4_4_coherence_bandwidth_diagnosis_main();
phase4_4_bandwidth_test();
phase4_5_main();
report = phase5_1_validation_test(root);
assert(report.ok);
save(fullfile(root,'model','phase5_1_validation_run.mat'),'report');
phase5_2_main(root);
v = phase5_3_main(root);
assert(v.validation.ok);
receipt.checks = review_exports_13_15();
review_regression_09_12();
phase5_delay_reference_test();
phase5_distance_sampling_test();
receipt.completed = datetime('now');
receipt.ok = true;
save(fullfile(root,'results','reproduction_receipt.mat'),'receipt');
disp(receipt);
end

function restoreSession(d,p)
cd(d);
path(p);
end

function [comparison,report] = openCourseComparison(folder)
% Reopen the saved calculations and their matching presentation together.
saved=load(fullfile(folder,'comparison.mat'),'comparison');
assert(isfield(saved,'comparison') && saved.comparison.Version==1,'This folder is not a supported saved comparison.');
comparison=saved.comparison;
report=jsondecode(fileread(fullfile(folder,'presentation-data.json')));
assert(ismember(report.schemaVersion,[1 2]) && numel(report.models)==3,'The saved presentation is incomplete.');
assert(isequal(string(report.sample.dates),string(comparison.Dates,'yyyy-MM-dd')), ...
    'The saved report and calculations have different observation dates.');
for k=1:3
    fit=comparison.Models(k).Fit;
    assert(abs(report.models(k).yieldRMSE-fit.YieldRMSE)<1e-10 && ...
        isequal(size(report.models(k).modelYields),size(fit.ModelYields)) && ...
        max(abs(report.models(k).modelYields-fit.ModelYields),[],'all')<1e-14, ...
        'The saved report does not match its model calculations.');
end
assert(isequal(string({report.inputs.SHA256})',comparison.InputFiles.SHA256), ...
    'The saved report and calculations have different input fingerprints.');
end

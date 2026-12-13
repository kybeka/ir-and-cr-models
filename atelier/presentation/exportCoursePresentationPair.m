function files = exportCoursePresentationPair(dataDir,outputDir,overrides)
% Export matching offline views of the baseline and the full handout pricing.
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
if nargin<1 || isempty(dataDir), dataDir=fullfile(root,'data','raw'); end
if nargin<2 || isempty(outputDir), outputDir=fullfile(root,'presentation'); end
if nargin<3, overrides=struct(); end
settings=courseComparisonSettings(overrides); settings.RiskPriceModel='Constant';
baseline=buildCourseComparison(dataDir,settings);
settings.RiskPriceModel='State dependent'; handout=buildCourseComparison(dataDir,settings);
assert(isequal(baseline.Dates,handout.Dates) && isequal(baseline.Maturities,handout.Maturities));
assert(isequal(baseline.InputFiles.SHA256,handout.InputFiles.SHA256),'The input files changed between the two comparisons.');
baselineReport=coursePresentationData(baseline,dataDir); baselineReport.offlinePair=true;
handoutReport=coursePresentationData(handout,dataDir); handoutReport.offlinePair=true;
files=struct('Baseline',fullfile(outputDir,'index.html'),'Handout',fullfile(outputDir,'state-dependent','index.html'));
writeCoursePresentation(baselineReport,files.Baseline);
writeCoursePresentation(handoutReport,files.Handout);
fprintf('Constant-price baseline:\n'); disp(baseline.Summary);
fprintf('State-dependent handout model:\n'); disp(handout.Summary);
end

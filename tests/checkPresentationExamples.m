function checkPresentationExamples
% Check the theory, model comparison and forecast bands in the exported report.
root=fileparts(fileparts(mfilename('fullpath'))); addpath(genpath(fullfile(root,'atelier')));
c=vasicekTheoryCurve([0 1e-9 10 2000],[.03 .07]);
assert(max(abs(c.Yields(:,1)-[.03;.07]))<eps);
assert(max(abs(c.Yields(:,2)-[.03;.07]))<1e-8);
assert(abs(c.RiskNeutralMean-.06225)<1e-12 && abs(c.LongYield-.051)<1e-12);
assert(max(abs(c.Yields(:,end)-c.LongYield))<1e-4);
p=c.Parameters; B=@(t) -expm1(-p.Kappa*t)/p.Kappa;
integrated=integral(@(t) .5*p.Sigma^2*B(t).^2-p.Kappa*c.RiskNeutralMean*B(t),0,10);
assert(abs(integrated-c.A(3))<1e-10,'The closed-form bond intercept differs from its independent integral.');
comparison=buildCourseComparison(fullfile(root,'data','raw'));
report=coursePresentationData(comparison,fullfile(root,'data','raw'));
assert(numel(report.sample.dates)==numel(report.sample.sourceDates));
assert(report.rate.sigma==comparison.Rate.sigma && numel(report.models)==3);
json=jsonencode(report);
assert(~contains(json,{'/Users/','api_key','FRED_API_KEY'}),'The public report contains private configuration.');
scratch=tempname; mkdir(scratch); cleanup=onCleanup(@() rmdir(scratch,'s'));
file=writeCoursePresentation(report,fullfile(scratch,'index.html'));
html=fileread(file);
assert(contains(html,'CoursePresentation') && contains(html,'data:font/ttf;base64,'));
assert(~contains(html,'{{DATA}}') && ~contains(html,'fonts.googleapis.com'));
saved=jsondecode(fileread(fullfile(scratch,'presentation-data.json')));
assert(isequal(saved.models(3).modelYields,report.models(3).modelYields));
assert(isfield(saved,'forecast') && saved.forecast.available && isfield(saved,'facts') && ~isfield(saved,'events'));
assert(numel(saved.pca.spreads.correlation)==3);
allPrices=buildCourseComparison([],struct('RiskSelection','All shocks'));
for k=2:3
    assert(abs(saved.models(k).allShocksRMSE-allPrices.Models(k).Fit.YieldRMSE)<1e-9);
end
% Compare the latest three-state forecast with simulated weekly rate paths.
v=comparison.Models(3); d=v.Dynamics; f=v.Fit;
stream=RandStream('mt19937ar','Seed',7);
count=20000; X=repmat(comparison.Data.States(end,1:3)',1,count);
for step=1:saved.forecast.horizonWeeks
    X=d.A+d.B*X+f.Sigma*randn(stream,3,count);
end
Y=-(f.BondA'+f.BondB'*X)./comparison.Maturities(:);
forecast=saved.forecast.models(3);
sd=forecast.latestSD(:);
assert(all(abs(mean(Y,2)-forecast.latestExpected(:))<5*sd/sqrt(count)));
assert(all(abs(std(Y,0,2)./sd-1)<.03),'The latest forecast band differs from simulated VAR paths.');
assert(max(abs(saved.facts.models(1).changeCorrelation-1),[],'all')<1e-10);
fprintf('PASS: theory, pricing restrictions, forecast simulation, spreads and model checks in the saved report\n');
end

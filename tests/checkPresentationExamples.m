function checkPresentationExamples
% Theory limits, independent bond formula and event reconstruction on one PCA.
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
for months=[0 1 3 6]
    events=coursePCAEvents(comparison,fullfile(root,'data','raw'),months);
    assert(all([events.Available]),'The baseline should cover both chosen events.');
    for k=1:numel(events)
        e=events(k).Result;
        assert(isequal(e.Weights,comparison.PCA.Loadings(:,1:3)));
        assert(max(abs(sum(e.ContributionBP,2)+e.OtherBP-e.ChangeBP'))<1e-10);
        assert(max(abs(e.FactorChangeBP-e.ChangeBP*e.Weights))<1e-10);
        assert(e.BeforeDate<e.RequestedFirst && e.AfterDate<=e.RequestedLast+calmonths(months));
        assert(strcmp(e.PCAFrequency,'Daily') && e.PCAUseChanges);
    end
end
short=buildCourseComparison(fullfile(root,'data','raw'),struct('EndDate',datetime(2010,1,1)));
unavailable=coursePCAEvents(short,fullfile(root,'data','raw'));
assert(~any([unavailable.Available]),'Events outside the selected sample must not silently use other dates.');
fprintf('PASS: continuous-time theory, slide values, independent integral, shared PCA event basis, reconstruction and unavailable windows\n');
end

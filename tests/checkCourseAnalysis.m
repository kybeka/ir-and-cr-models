function checkCourseAnalysis
% Past-only curve predictions and matching volatility definitions.
root=fileparts(fileparts(mfilename('fullpath'))); addpath(genpath(fullfile(root,'atelier')));
c=buildCourseComparison; fc=courseCurveForecast(c,13); assert(fc.Available);
assert(fc.TrainingTo==datetime(2021,10,15) && all(fc.Dates(fc.Targets)>fc.TrainingTo));
assert(all(days(fc.Dates(fc.Targets)-fc.Dates(fc.Origins))==91));
p=calculateYieldCurvePCA(c.Data.PCA.Levels(1:fc.TrainingCount,:),2,'Reference');
assert(max(abs(fc.TrainingPCALoadings-p.Loadings),[],'all')<1e-12);
m=fc.Models(1); d=m.TrainingDynamics; r=c.Data.ShortRate(fc.Origins(end)); h=13;
Er=d.b^h*r+d.a*(1-d.b^h)/(1-d.b); variance=d.sigma^2*(1-d.b^(2*h))/(1-d.b^2);
[a,b]=weeklyVasicekCoefficients(d.theta,d.rbar,d.sigma,m.TrainingLambda0,c.Data.Delta,520);
pick=round(c.Maturities/c.Data.Delta)+1;
expected=-(a(pick)+Er*b(pick))./c.Maturities;
assert(max(abs(expected-m.CompletedExpected))<1e-12);
assert(max(abs(abs(b(pick))*sqrt(variance)./c.Maturities-m.SD))<1e-12);
changed=c; first=fc.TrainingCount+1;
changed.Data.PCA.Levels(first:end,:)=changed.Data.PCA.Levels(first:end,:)+1;
changed.Data.ShortRate(first:end)=changed.Data.ShortRate(first:end)+.02;
for k=1:3, changed.Models(k).Fit.ObservedYields(first:end,:)=changed.Models(k).Fit.ObservedYields(first:end,:)+.01; end
again=courseCurveForecast(changed,13);
assert(isequal(fc.TrainingPCALoadings,again.TrainingPCALoadings));
for k=1:3
    assert(isequaln(fc.Models(k).TrainingDynamics,again.Models(k).TrainingDynamics));
    assert(max(abs(fc.Models(k).ExpectedPath(fc.Origins(1),:)-again.Models(k).ExpectedPath(again.Origins(1),:)))<1e-12, ...
        'Changing future observations changed an earlier curve prediction.');
end
short=c; short.Dates=c.Dates(1:30); short.Data.Dates=c.Data.Dates(1:30);
assert(~courseCurveForecast(short).Available);
unusable=c; unusable.Data.ShortRate(1:fc.TrainingCount)=.02+.01*(-.8).^(0:fc.TrainingCount-1)';
assert(~courseCurveForecast(unusable).Available,'An unusable training fit should leave the rest of the report available.');
sf=courseStylizedFacts(c);
for k=1:3
    f=c.Models(k).Fit; B=c.Models(k).Dynamics.B; S=sf.Models(k).StationaryCovariance;
    b=-f.BondB./c.Maturities;
    independent=b'*(2*S-B*S-S*B')*b;
    assert(max(abs(sf.Models(k).ChangeCovariance-independent),[],'all')<1e-12);
    assert(max(abs(sf.Models(k).InnovationVol_bp-c.Models(k).Volatility.YieldStdPerStep_bp'))<1e-9);
    assert(all(sf.Models(k).ChangeVol_bp>=sf.Models(k).InnovationVol_bp-1e-10));
end
sp=pcaSpreadComparison(c.PCA); legacy=c.PCA; legacy=rmfield(legacy,'LevelYields'); old=pcaSpreadComparison(legacy);
assert(max(abs(sp.Measures-old.Measures),[],'all')<1e-10);
assert(max(abs(sp.Scores-c.PCA.LevelScores(:,1:3)),[],'all')<1e-10);
rolling=buildCourseComparison([],struct('RollingLambda',true)); rf=courseCurveForecast(rolling);
f=rolling.Models(1).Fit; d=rolling.Models(1).Dynamics; x=rolling.Data.ShortRate(end);
er=d.b^13*x+d.a*(1-d.b^13)/(1-d.b);
assert(max(abs(rf.Models(1).LatestExpected+(f.AppliedBondA(end,:)+er*f.BondB)./rolling.Maturities))<1e-12);
fprintf('PASS: past-only PCA/dynamics/risk prices, future-data independence, forecast bands, matched dates, rolling intercept freeze, corrected change moments and PCA explanations\n');
end

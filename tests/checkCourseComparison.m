function checkCourseComparison
% Matching samples, independent recursions, premium attribution and saved runs.
root=fileparts(fileparts(mfilename('fullpath'))); addpath(genpath(fullfile(root,'atelier')));
dataDir=fullfile(root,'data','raw'); c=buildCourseComparison(dataDir);
assert(numel(c.Data.Dates)==1319 && c.Rate.N==1318);
assert(max(abs([c.Rate.rbar,c.Rate.theta,c.Rate.sigma]- ...
    [.0184279063752877,.00250164690472376,.00134668841993066]))<1e-10);
assert(isequal(c.Data.StateNames,{'ShortRate','PC1','PC2'}));
assert(all(c.Summary.EstimatedRiskPrices==1));
s=c.Settings; s.Maturities=c.Maturities; s.Objective='Yield errors';
e=estimateWeeklyVasicek(dataDir,s); p=priceWeeklyVasicek(dataDir,e,s);
assert(isequal(c.Dates,p.PricingDates));
assert(max(abs(c.Models(1).Fit.ModelYields-p.ModelYields),[],'all')<1e-12, ...
    'The common comparison changed the Vasicek bond recursion.');
for k=1:3
    m=c.Models(k); f=m.Fit;
    assert(isequal(f.Dates,c.Dates));
    assert(max(abs(f.ObservedYields-p.ObservedYields),[],'all')<1e-14);
    assert(max(abs(sum(m.PremiumByShock,3)-f.TermPremium),[],'all')<1e-12);
    assert(max(abs(m.AverageExpectedRate-m.Convexity+f.TermPremium-f.ModelYields),[],'all')<1e-12);
    assert(min(m.Convexity,[],'all')>=-1e-12);
    assert(abs(f.YieldRMSE-1e4*sqrt(mean((f.ModelYields-f.ObservedYields).^2,'all')))<1e-10);
    assert(all(m.Volatility.YieldStdPerStep_bp>0));
end
weight=(1-c.Rate.b.^(52*c.Maturities))./(52*c.Maturities*c.Rate.theta);
expected=c.Rate.rbar+(c.Data.ShortRate-c.Rate.rbar)*weight;
assert(max(abs(expected-c.Models(1).AverageExpectedRate),[],'all')<1e-12);
rolling=buildCourseComparison(dataDir,struct('RiskSelection','All shocks','RollingLambda',true));
assert(rolling.Models(1).Fit.Rows(1)==10 && numel(rolling.Dates)==1310);
assert(abs(rolling.Models(2).Fit.YieldRMSE-12.64601897)<1e-6);
assert(isequal(rolling.Models(3).Fit.Dates,rolling.Models(1).Fit.Dates));
anchored=buildCourseComparison(dataDir,struct('RateEstimator','Anchored OLS'));
assert(anchored.Rate.rbar==mean(anchored.Data.ShortRate));
assert(norm(anchored.Models(3).Dynamics.LongRunMean-mean(anchored.Data.States,1)')<1e-10);
scratch=tempname; mkdir(scratch); cleanup=onCleanup(@() rmdir(scratch,'s'));
folder=saveCourseComparison(rolling,scratch);
settings=readtable(fullfile(folder,'settings.csv'));
assert(settings.EvaluatedWeeks==1310 && settings.WindowWeeks==10);
saved=load(fullfile(folder,'comparison.mat'));
assert(isequaln(saved.comparison.Models(3).Fit,rolling.Models(3).Fit));
history=readtable(fullfile(folder,'three-factor_yields.csv'));
assert(height(history)==numel(rolling.Dates)*numel(rolling.Maturities));
fprintf('PASS: matched model comparison, original Vasicek recursion, premium attribution, rolling and anchored fits, saved results\n');
disp(c.Summary);
end

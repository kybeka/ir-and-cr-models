function checkReferenceCalculations
% Numerical targets come from the supplied dashboard on the same saved data.
root=fileparts(fileparts(mfilename('fullpath'))); addpath(genpath(fullfile(root,'atelier')));
dataDir=fullfile(root,'data','raw');
s=struct('Source','FRED daily','StartDate',datetime(2001,8,3),'EndDate',datetime(2026,11,6), ...
    'Sampling','Friday values','Frequency','Weekly Friday','RateEstimator','Plain OLS', ...
    'Components',1,'MaxMaturity',10,'IncludeShortRate',true, ...
    'ReferenceCalculation',true,'RootCap',.999,'RootThreshold',.999);
e=estimateWeeklyVasicek(dataDir,s);
assert(numel(e.Rates)==1319 && numel(e.Residual)==1318);
expected=[.0184279063752877,.00250164690472376,.00134668841993066];
assert(max(abs([e.rbar,e.theta,e.sigma]-expected))<1e-10);
assert(abs(e.StandardErrors.rbar-.01486414)<1e-8 && ~e.WasCapped);
s.RateEstimator='Anchored OLS'; anchored=estimateWeeklyVasicek(dataDir,s);
assert(anchored.rbar==anchored.SampleMean && abs(anchored.rbar-.0172661818297403)<1e-10);
assert(abs(anchored.theta-.00250179610959958)<1e-10);
s.RateEstimator='Plain OLS'; data=prepareNFactorData(dataDir,s);
assert(isequal(data.PCA.Maturities,[.25 .5 1 2 3 5 7 10]));
assert(max(abs(data.ShortRate-e.Rates))<1e-12);
assert(abs(data.PCA.Explained(1)-.928886876277459)<1e-10);
v=estimateVAR1(data.Dates,data.States,data.Delta,true,s);
assert(v.CovarianceDenominator==v.N-1);
assert(norm(v.Omega-v.Residual'*v.Residual/(v.N-1),'fro')<1e-14);
mask=[false;true];
fit=fitNFactorRiskPrices(v.A,v.B,v.Omega,data.States,data.PCA.Maturities,data.PCA.Levels/100,1/52,mask);
assert(abs(fit.Lambda(2)+.07313862)<1e-7 && abs(fit.YieldRMSE-38.5777522108)<1e-6);
both=fitNFactorRiskPrices(v.A,v.B,v.Omega,data.States,data.PCA.Maturities,data.PCA.Levels/100,1/52,true(2,1));
assert(max(abs(both.Lambda-[-.0606752;-.05558755]))<1e-7);
assert(abs(both.YieldRMSE-37.7786521323)<1e-6);
options=struct('RollingLambda',true,'WindowWeeks',10,'Dates',data.Dates);
rolling=fitNFactorRiskPrices(v.A,v.B,v.Omega,data.States,data.PCA.Maturities,data.PCA.Levels/100,1/52,true(2,1),[0;0],options);
assert(rolling.Rows(1)==10 && numel(rolling.Rows)==1310);
assert(abs(rolling.YieldRMSE-12.64601897)<1e-6);
changed=data.PCA.Levels/100; changed(501:end,:)=changed(501:end,:)+.01;
future=fitNFactorRiskPrices(v.A,v.B,v.Omega,data.States,data.PCA.Maturities,changed,1/52,true(2,1),[0;0],options);
before=rolling.Rows<=500;
assert(max(abs(future.AppliedLambda(before,:)-rolling.AppliedLambda(before,:)),[],'all')<1e-12, ...
    'A rolling calibration used observations after its endpoint.');
fixed=fitNFactorRiskPrices(v.A,v.B,v.Omega,data.States,data.PCA.Maturities,data.PCA.Levels/100,1/52,mask,[.02;0],options);
assert(all(fixed.AppliedLambda(:,1)==.02) && fixed.MeanLambda(1)==.02);
options.CalibrationMask=[true true false(1,6)];
restricted=fitNFactorRiskPrices(v.A,v.B,v.Omega,data.States,data.PCA.Maturities,data.PCA.Levels/100,1/52,mask,[0;0],options);
assert(sum(restricted.FitTable.Fitted)==2);
assert(abs(restricted.YieldRMSE-1e4*sqrt(mean((restricted.ModelYields(:,1:2)-restricted.ObservedYields(:,1:2)).^2,'all')))<1e-10);
bad=options; bad.WindowWeeks=9;
reject(@() fitNFactorRiskPrices(v.A,v.B,v.Omega,data.States,data.PCA.Maturities,data.PCA.Levels/100,1/52,mask,[0;0],bad));
% A missing calendar week must not turn ten observations into ten weeks.
keep=true(size(data.Dates)); keep(100)=false; gapOptions=options; gapOptions.Dates=data.Dates(keep);
gapped=fitNFactorRiskPrices(v.A,v.B,v.Omega,data.States(keep,:),data.PCA.Maturities,data.PCA.Levels(keep,:)/100,1/52,mask,[0;0],gapOptions);
assert(~any(ismember(gapped.Rows,100:108)));
referenceCap=capVAR1Eigenvalues(diag([.9995 .98]),.999,true,.999);
originalCap=capVAR1Eigenvalues(diag([.9995 .98]),.95,true);
assert(norm(referenceCap.B-diag([.999 .98]),'fro')<1e-12 && ~originalCap.WasAdjusted);
trend=s; trend.StartDate=datetime(2008,6,17); trend.EndDate=datetime(2022,10,18);
constrained=estimateWeeklyVasicek(dataDir,trend);
assert(constrained.RawPersistence>1 && constrained.WasCapped && constrained.b==.999);
assert(abs(constrained.rbar-.02914527)<1e-8);
example=weeklyVasicekCalculation(constrained,'Estimation',1,1,1);
assert(contains(example.Blocks(4).Formula{2},'N-1') && contains(example.Blocks(2).Note,'capped'));
p=s; p.StartDate=datetime(2000,1,3); p.EndDate=datetime(2026,12,7);
p.Frequency='Daily'; p.UseChanges=true; p.MaxMaturity=30; p.Components=3;
pca=fitYieldCurvePCA(dataDir,p);
assert(size(pca.Input,1)==6734 && pca.Dates(1)<datetime(2001,1,1));
assert(strcmp(pca.Frequency,'Daily') && pca.Explained(1)>.76 && pca.Explained(1)<.78);
assert(size(pca.LevelScores,1)==6735 && isequal(pca.LevelDates(2:end),pca.Dates));
p.Frequency='Monthly'; monthly=fitYieldCurvePCA(dataDir,p);
assert(size(monthly.Input,1)==322 && month(monthly.Dates(end))==11 && year(monthly.Dates(end))==2026);
assert(numel(monthly.LevelDates)==6735,'The history needs daily level projections even when weights use monthly changes.');
fprintf('PASS: reference scalar/PCA/VAR values, sample covariance, risk prices, rolling windows, fixed coefficients, maturity masks, future isolation, gaps and stability constraints\n');
end

function reject(action)
failed=false;
try
    action();
catch
    failed=true;
end
assert(failed,'An invalid comparison configuration was accepted.');
end

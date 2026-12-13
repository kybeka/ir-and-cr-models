function out = courseCurveForecast(comparison,horizonWeeks)
% A past-only historical test, plus a separate forecast from the latest fit.
if nargin<2, horizonWeeks=13; end
validateattributes(horizonWeeks,{'numeric'},{'scalar','integer','positive'});
c=comparison; h=horizonWeeks; data=c.Data; dates=c.Dates(:);
assert(abs(data.Delta-1/52)<1e-12,'The curve forecast uses weekly observations.');
trainCount=floor(.8*numel(data.Dates));
out=struct('Available',false,'Message','This sample is too short for a past-only curve test. Use at least 80 weeks.', ...
    'HorizonWeeks',h,'Models',struct([]));
if trainCount<52 || numel(dates)-h<trainCount+10, return; end
train=data; train.Dates=data.Dates(1:trainCount); train.ShortRate=data.ShortRate(1:trainCount);
signConvention='Original'; if strcmp(c.Settings.Source,'FRED daily'), signConvention='Reference'; end
% The PCA mean and weights must also be learned before any test outcomes.
pca=calculateYieldCurvePCA(data.PCA.Levels(1:trainCount,:),2,signConvention);
pca.Levels=data.PCA.Levels(1:trainCount,:); pca.Maturities=data.PCA.Maturities;
train.PCA=pca; train.States=[train.ShortRate,pca.Scores(:,1:2)/100];
settings=courseComparisonSettings(c.Settings); settings.RollingLambda=false;
try
    trainingModels=fitCourseSample(train,settings);
catch error
    if any(contains(error.message,{'stable persistence','independent variation','positive-definite','did not converge'}))
        out.Message=['The past-only training fit is unavailable: ',error.message]; return;
    end
    rethrow(error);
end
allStates=[data.ShortRate,(data.PCA.Levels-pca.Mean)*pca.Loadings(:,1:2)/100];
allStates=allStates(c.Models(1).Fit.Rows,:);
origin=(1:numel(dates)-h)'; target=origin+h;
keep=days(dates(target)-dates(origin))==7*h & dates(origin)>=train.Dates(end);
origin=origin(keep); target=target(keep);
if numel(origin)<10
    out.Message='There are fewer than ten complete test windows after training. Use a longer sample or one with fewer missing weeks.';
    return;
end
tau=c.Maturities(:)'; models=struct([]);
observed=c.Models(1).Fit.ObservedYields;
for k=1:3
    m=trainingModels(k); f=m.Fit; K=f.StateCount;
    A=m.Dynamics.A; B=m.Dynamics.B; X=allStates(:,1:K);
    [Bh,offset,V]=propagate(A,B,f.Omega,h);
    expected=-(f.BondA+(X*Bh'+offset')*f.BondB)./tau;
    fitted=-(f.BondA+X*f.BondB)./tau;
    sd=sqrt(max(0,sum(f.BondB.*(V*f.BondB),1)))./tau;
    errModel=observed(target,:)-expected(origin,:);
    errWalk=observed(target,:)-observed(origin,:);
    errState=fitted(target,:)-expected(origin,:);
    latest=c.Models(k); lf=latest.Fit; lx=data.States(lf.Rows(end),1:K);
    [latestBh,latestOffset,latestV]=propagate(latest.Dynamics.A,latest.Dynamics.B,lf.Omega,h);
    % A rolling intercept is frozen at the last known value for this forecast.
    latestA=lf.BondA;
    if isfield(lf,'AppliedBondA'), latestA=lf.AppliedBondA(end,:); end
    latestExpected=-(latestA+(lx*latestBh'+latestOffset')*lf.BondB)./tau;
    latestSD=sqrt(max(0,sum(lf.BondB.*(latestV*lf.BondB),1)))./tau;
    item=struct('Key',m.Key,'Name',m.Name,'SD',sd,'LatestSD',latestSD, ...
        'ExpectedPath',expected,'FittedYields',fitted, ...
        'RMSE_bp',1e4*sqrt(mean(errModel.^2,1)),'RandomWalkRMSE_bp',1e4*sqrt(mean(errWalk.^2,1)), ...
        'Bias_bp',1e4*mean(errModel,1),'CoverageModel',mean(abs(errState)<=sd,1), ...
        'CoverageObserved',mean(abs(errModel)<=sd,1),'LatestExpected',latestExpected, ...
        'CompletedExpected',expected(origin(end),:),'TrainingDynamics',m.Dynamics, ...
        'TrainingLambda0',f.Lambda0,'TrainingStatePrices',f.StatePriceMatrix);
    if k==1, models=item; else, models(k)=item; end
end
out=struct('Available',true,'Message','','HorizonWeeks',h,'Maturities',tau, ...
    'Dates',dates,'Origins',origin,'Targets',target,'Observed',observed,'Models',models, ...
    'LatestDate',dates(end),'LatestTarget',dates(end)+calweeks(h), ...
    'CompletedOrigin',dates(origin(end)),'CompletedTarget',dates(target(end)), ...
    'TrainingFrom',train.Dates(1),'TrainingTo',train.Dates(end),'TrainingCount',trainCount, ...
    'TrainingPCAMean',pca.Mean,'TrainingPCALoadings',pca.Loadings, ...
    'NominalCoverage',erf(1/sqrt(2)), ...
    'Meaning',"Historical test: all parameters and PCA weights fitted on the first 80% only, then frozen. Latest forecast: refitted using the full available past.");
end

function [Bh,offset,V]=propagate(A,B,Omega,h)
K=numel(A); Bh=eye(K); offset=zeros(K,1); V=zeros(K);
for j=1:h
    offset=offset+Bh*A; V=V+Bh*Omega*Bh'; Bh=B*Bh;
end
end

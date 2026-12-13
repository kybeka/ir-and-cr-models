function model = priceWeeklyVasicek(dataDir,estimate,settings)
% Step 2 keeps the step 1 estimates fixed and matches yields on the source days.
if ~isfield(settings,'Source'), settings.Source='GSW'; end
if ~isfield(settings,'RateEstimator'), settings.RateEstimator='Plain OLS'; end
assert(strcmp(estimate.Settings.Source,settings.Source) && strcmp(estimate.Settings.RateEstimator,settings.RateEstimator), ...
    'Estimate rates again after changing the data source or rate estimator.');
assert(estimate.Settings.StartDate==settings.StartDate && estimate.Settings.EndDate==settings.EndDate ...
    && strcmp(estimate.Settings.Sampling,settings.Sampling),'Estimate rates again after changing the dates or sampling rule.');
tau=sort(unique(settings.Maturities(:)'));
validateattributes(tau,{'double'},{'positive','<=',30,'nonempty'});
assert(all(abs(tau*52-round(tau*52))<1e-8),'Maturities must be whole numbers of weeks.');
assert(estimate.b>0 && estimate.b<1,'Pricing requires positive, stable weekly persistence. Step 1 remains available.');
assert(ismember(settings.Objective,{'Yield errors','Price errors'}),'Unknown pricing objective.');
if ~isfield(settings,'RollingLambda'), settings.RollingLambda=false; end
if ~isfield(settings,'WindowWeeks'), settings.WindowWeeks=260; end
if ~isfield(settings,'PricingEstimator'), settings.PricingEstimator='Plain LS'; end
settings.RateRMSEWindowWeeks=estimate.Settings.RateRMSEWindowWeeks;
settings.RateTrainingWeeks=estimate.Settings.RateTrainingWeeks;
settings.ForecastRMSEWindowWeeks=estimate.Settings.ForecastRMSEWindowWeeks;
settings.ReferenceCalculation=estimate.Settings.ReferenceCalculation; settings.MaxRoot=estimate.Settings.MaxRoot;
if strcmp(settings.Source,'FRED daily')
    selection=settings; selection.Frequency='Weekly Friday';
    reference=readReferenceTreasury(dataDir,selection);
    [found,rows]=ismember(estimate.SourceDates,reference.SourceDates);
    yData=nan(numel(estimate.Dates),numel(tau));
    assert(isequal(reference.Maturities,tau),'The selected Treasury maturities changed order.');
    yData(found,:)=reference.Yields(rows(found),:);
else
    file=fullfile(dataDir,'feds200628.csv');
    assert(isfile(file),'GSW data is missing. Step 1 is still available.');
    lines=splitlines(fileread(file)); h=find(startsWith(strtrim(lines),'Date,'),1);
    assert(~isempty(h),'Cannot find the GSW Date header.');
    G=readtable(file,'NumHeaderLines',h-1,'TreatAsMissing',{'NA',''}); G.Date=datetime(G.Date);
    assert(numel(unique(G.Date))==height(G),'The GSW file has duplicate dates.');
    names=cellstr(compose('SVENY%02d',tau));
    assert(all(ismember(names,G.Properties.VariableNames)),'Missing GSW maturities.');
    [found,gRows]=ismember(estimate.DailyData.Date,G.Date);
    yDaily=nan(height(estimate.DailyData),numel(tau));
    yDaily(found,:)=G{gRows(found),names}/100;
    yData=nan(numel(estimate.Dates),numel(tau));
    for k=1:numel(estimate.Dates)
        values=yDaily(estimate.SourceRows{k},:);
        if all(isfinite(values),'all'), yData(k,:)=mean(values,1); end
    end
end
complete=all(isfinite(yData),2); yData=yData(complete,:);
rPricing=estimate.Rates(complete);
assert(numel(rPricing)>10,'Not enough weeks with matching pricing yields. Step 1 is still available.');
theta=estimate.theta; rbar=estimate.rbar; sigma=estimate.sigma; Delta=estimate.Delta;
pData=exp(-yData.*tau); nWeeks=round(tau/Delta); pick=nWeeks+1;
[A0,B]=weeklyVasicekCoefficients(theta,rbar,sigma,0,Delta,max(nWeeks));
[A1,~]=weeklyVasicekCoefficients(theta,rbar,sigma,1,Delta,max(nWeeks));
base=A0(pick)+rPricing*B(pick); sensitivity=A1(pick)-A0(pick);
assert(any(abs(sensitivity)>eps),'The shock size is too small to estimate lambda.');
fit=fitWeeklyVasicekLambda(base,sensitivity,tau,yData,settings.Objective,true,settings.PricingEstimator);
lambda=fit.Lambda;
model=estimate; model.Settings=settings;
model.CalibrationDates=estimate.Dates(complete); model.CalibrationYields=yData;
model.LogPriceBase=base; model.LogPriceSensitivity=sensitivity;
model.FullSampleLambda=lambda; model.FullSampleYieldRMSE=fit.YieldRMSE;
model.EstimatorMethod=fit.Method; model.FullSampleMaturityWeights=fit.Weights;
applied=repmat(lambda,numel(rPricing),1); active=true(size(rPricing));
weights=repmat(fit.Weights,numel(rPricing),1);
if settings.RollingLambda
    model.Rolling=rollingWeeklyVasicekLambda(model.CalibrationDates,base,sensitivity,tau,yData,settings.Objective,settings.WindowWeeks,settings.PricingEstimator);
    applied=model.Rolling.Lambda; active=isfinite(applied);
    weights=model.Rolling.MaturityWeights;
end
% In rolling mode each endpoint has its own locally constant lambda for the
% whole bond recursion. This is not a forecast of future lambda values.
logPrice=base(active,:)+applied(active).*sensitivity;
yData=yData(active,:); pData=pData(active,:); rPricing=rPricing(active);
pHat=exp(logPrice); yHat=-logPrice./tau;
assert(all(isfinite(pHat),'all') && all(pHat>0,'all'),'Invalid model prices.');
errorBP=1e4*(yHat-yData);
model.PricingComplete=true; model.PricingMessage='Pricing fitted.';
model.lambda=lambda; model.AppliedLambda=applied(active);
model.AppliedPricingWeights=weights(active,:);
pricingMask=complete; pricingMask(complete)=active;
model.PricingDates=estimate.Dates(pricingMask);
model.PricingSourceDates=estimate.SourceDates(pricingMask); model.PricingRate=rPricing;
model.PricingMask=pricingMask; model.DroppedPricingWeeks=sum(~complete);
model.UnpricedWindowWeeks=sum(~active);
model.Maturities=tau; model.ObservedYields=yData; model.ModelYields=yHat;
model.ObservedPrices=pData; model.ModelPrices=pHat; model.YieldErrorsBP=errorBP;
pricedA=A0+applied(active).*(A1-A0);
model.ForwardRates=-(pricedA(:,pick)-pricedA(:,pick-1)+rPricing*(B(pick)-B(pick-1)))/Delta;
model.ForwardStartYears=tau-Delta;
model.LambdaGrid=fit.Grid; model.LossGrid=fit.LossGrid;
model.Loss=fit.Loss; model.LossAtZero=fit.LossAtZero;
model.YieldRMSE=sqrt(mean(errorBP.^2,'all'));
model.Parameters=[estimate.Parameters(1:3,:); table("lambda",lambda,lambda/sqrt(Delta),"Reporting scale only", ...
    'VariableNames',estimate.Parameters.Properties.VariableNames)];
if settings.RollingLambda
    model.Parameters.Parameter(4)="lambda_reference";
    model.Parameters.AnnualMeaning(4)="Full-sample reference; not the rolling series";
end
model.Fit=table(tau',100*mean(yData,1)',100*mean(yHat,1)', ...
    sqrt(mean(errorBP.^2,1))',mean(errorBP,1)', ...
    'VariableNames',{'Years','Reference_pct','Model_pct','RMSE_bp','Bias_bp'});
model.TermPremium=decomposeWeeklyVasicek(model);
end

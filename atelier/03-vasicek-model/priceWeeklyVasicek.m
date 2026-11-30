function model = priceWeeklyVasicek(dataDir,estimate,settings)
% Step 2 keeps the step 1 estimates fixed and matches yields on the source days.
assert(estimate.Settings.StartDate==settings.StartDate && estimate.Settings.EndDate==settings.EndDate ...
    && strcmp(estimate.Settings.Sampling,settings.Sampling),'Estimate rates again after changing the dates or sampling rule.');
tau=sort(unique(settings.Maturities(:)'));
validateattributes(tau,{'double'},{'integer','>=',1,'<=',30,'nonempty'});
assert(ismember(settings.Objective,{'Yield errors','Price errors'}),'Unknown pricing objective.');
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
complete=all(isfinite(yData),2); yData=yData(complete,:);
rPricing=estimate.Rates(complete);
assert(numel(rPricing)>10,'Not enough weeks with matching GSW yields. Step 1 is still available.');
theta=estimate.theta; rbar=estimate.rbar; sigma=estimate.sigma; Delta=estimate.Delta;
pData=exp(-yData.*tau); nWeeks=round(tau/Delta); pick=nWeeks+1;
[A0,B]=weeklyVasicekCoefficients(theta,rbar,sigma,0,Delta,max(nWeeks));
[A1,~]=weeklyVasicekCoefficients(theta,rbar,sigma,1,Delta,max(nWeeks));
base=A0(pick)+rPricing*B(pick); sensitivity=A1(pick)-A0(pick);
assert(any(abs(sensitivity)>eps),'The shock size is too small to estimate lambda.');
if strcmp(settings.Objective,'Yield errors')
    % With fixed step 1 parameters, the yield is linear in lambda.
    y0=-base./tau; dy=-sensitivity./tau;
    lambda=sum((yData-y0).*dy,'all')/(numel(rPricing)*sum(dy.^2));
    loss=@(candidate) mean((-((base+candidate*sensitivity)./tau)-yData).^2,'all');
else
    loss=@(candidate) priceLoss(candidate,base,sensitivity,pData);
    [lambda,~,flag]=fminsearch(loss,0,optimset('Display','off','TolX',1e-10,'TolFun',1e-14));
    assert(flag>0,'The lambda fit did not converge.');
end
[A,B]=weeklyVasicekCoefficients(theta,rbar,sigma,lambda,Delta,max(nWeeks));
logPrice=A(pick)+rPricing*B(pick); pHat=exp(logPrice); yHat=-logPrice./tau;
assert(all(isfinite(pHat),'all') && all(pHat>0,'all'),'Invalid model prices.');
errorBP=1e4*(yHat-yData);
width=max(0.05,2*abs(lambda));
lambdaGrid=sort(unique([linspace(lambda-width,lambda+width,101),lambda]));
model=estimate; model.Settings=settings; model.PricingComplete=true; model.PricingMessage='Pricing fitted.';
model.lambda=lambda; model.PricingDates=estimate.Dates(complete);
model.PricingSourceDates=estimate.SourceDates(complete); model.PricingRate=rPricing;
model.PricingMask=complete; model.DroppedPricingWeeks=sum(~complete);
model.Maturities=tau; model.ObservedYields=yData; model.ModelYields=yHat;
model.ObservedPrices=pData; model.ModelPrices=pHat; model.YieldErrorsBP=errorBP;
model.LambdaGrid=lambdaGrid; model.LossGrid=arrayfun(loss,lambdaGrid);
model.Loss=loss(lambda); model.LossAtZero=loss(0);
model.YieldRMSE=sqrt(mean(errorBP.^2,'all'));
model.Parameters=[estimate.Parameters(1:3,:); table("lambda",lambda,lambda/sqrt(Delta),"Reporting scale only", ...
    'VariableNames',estimate.Parameters.Properties.VariableNames)];
model.Fit=table(tau',100*mean(yData,1)',100*mean(yHat,1)', ...
    sqrt(mean(errorBP.^2,1))',mean(errorBP,1)', ...
    'VariableNames',{'Years','Reference_pct','Model_pct','RMSE_bp','Bias_bp'});
end

function value=priceLoss(lambda,base,sensitivity,target)
value=mean((exp(base+lambda*sensitivity)-target).^2,'all');
if ~isfinite(value), value=realmax; end
end

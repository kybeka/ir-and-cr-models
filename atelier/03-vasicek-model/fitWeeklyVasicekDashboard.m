function model = fitWeeklyVasicekDashboard(dataDir,settings)
% Fit the two stages for the dashboard. All rates below use annualized decimals.
% The date range and sampling rule apply to the regression as well as pricing.
assert(settings.StartDate<settings.EndDate,'From must be earlier than To.');
tau = sort(unique(settings.Maturities(:)'));
validateattributes(tau,{'double'},{'integer','>=',1,'<=',30,'nonempty'});
Delta = 1/52;
T = readtable(fullfile(dataDir,'DGS1MO.csv'),'TreatAsMissing',{'.','NA',''});
T.Properties.VariableNames{1} = 'Date'; T.Date = datetime(T.Date);
T = sortrows(rmmissing(T(:,{'Date','DGS1MO'})),'Date');
T = T(T.Date>=settings.StartDate & T.Date<=settings.EndDate,:);
assert(height(T)>20,'Choose a longer date range.');
dailyRate = T.DGS1MO/100;
labels = dateshift(T.Date,'start','week')+caldays(5);
weeks = unique(labels); weeks = weeks(weeks<=settings.EndDate);
weeklyRate = nan(size(weeks)); sourceDates = NaT(size(weeks));

% Keep the daily rows behind each weekly value. Weekly-average pricing uses
% GSW yields averaged over those same days, not a Friday yield paired with a mean rate.
sourceRows = cell(numel(weeks),1);
for k=1:numel(weeks)
    rows = find(labels==weeks(k));
    if isempty(rows), continue; end
    if strcmp(settings.Sampling,'Friday values'), rows=rows(end); end
    sourceRows{k}=rows;
    weeklyRate(k)=mean(dailyRate(rows)); sourceDates(k)=T.Date(rows(end));
end
valid = isfinite(weeklyRate);
weeks=weeks(valid); weeklyRate=weeklyRate(valid); sourceDates=sourceDates(valid); sourceRows=sourceRows(valid);
pair = days(diff(weeks))==7;
rt=weeklyRate(1:end-1); rt=rt(pair);
rNext=weeklyRate(2:end); rNext=rNext(pair);
pairDates=weeks(2:end); pairDates=pairDates(pair);
X=[ones(size(rt)),rt];
assert(numel(rt)>10 && rank(X)==2,'Not enough weekly data to estimate the model.');
coefficients=X\rNext; a=coefficients(1); b=coefficients(2);
fitted=X*coefficients; residual=rNext-fitted;
theta=1-b; sigma=sqrt(sum(residual.^2)/(numel(rt)-2));
assert(theta>0 && theta<1,'This window does not give positive, stable mean reversion. Try another range.');
rbar=a/theta;

%% Read the selected GSW maturities, then match the actual observation days
file=fullfile(dataDir,'feds200628.csv');
lines=splitlines(fileread(file)); h=find(startsWith(strtrim(lines),'Date,'),1);
assert(~isempty(h),'Cannot find the GSW Date header.');
G=readtable(file,'NumHeaderLines',h-1,'TreatAsMissing',{'NA',''});
G.Date=datetime(G.Date);
names=cellstr(compose('SVENY%02d',tau));
assert(all(ismember(names,G.Properties.VariableNames)),'Missing GSW maturities.');
[found,gRows]=ismember(T.Date,G.Date);
yDaily=nan(height(T),numel(tau)); yDaily(found,:)=G{gRows(found),names}/100;
yData=nan(numel(weeks),numel(tau));
for k=1:numel(weeks)
    values=yDaily(sourceRows{k},:);
    if all(isfinite(values),'all'), yData(k,:)=mean(values,1); end
end
complete=all(isfinite(yData),2);
yData=yData(complete,:); rPricing=weeklyRate(complete);
pricingDates=weeks(complete); pricingSourceDates=sourceDates(complete);
assert(numel(rPricing)>10,'Not enough weeks with matching GSW yields.');
pData=exp(-yData.*tau); nWeeks=round(tau/Delta); pick=nWeeks+1;
[A0,B]=weeklyVasicekCoefficients(theta,rbar,sigma,0,Delta,max(nWeeks));
[A1,~]=weeklyVasicekCoefficients(theta,rbar,sigma,1,Delta,max(nWeeks));
base=A0(pick)+rPricing*B(pick); sensitivity=A1(pick)-A0(pick);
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
lossGrid=arrayfun(loss,lambdaGrid);

%% Return the data behind every displayed chart, not just the fitted parameters
model=struct('Settings',settings,'Dates',weeks,'Rates',weeklyRate,'SourceDates',sourceDates, ...
    'PairDates',pairDates,'CurrentRate',rt,'NextRate',rNext,'Fitted',fitted,'Residual',residual, ...
    'a',a,'b',b,'theta',theta,'rbar',rbar,'sigma',sigma,'Delta',Delta,'lambda',lambda, ...
    'PricingDates',pricingDates,'PricingSourceDates',pricingSourceDates,'PricingRate',rPricing, ...
    'Maturities',tau,'ObservedYields',yData,'ModelYields',yHat,'ObservedPrices',pData,'ModelPrices',pHat, ...
    'LambdaGrid',lambdaGrid,'LossGrid',lossGrid,'Loss',loss(lambda), ...
    'YieldRMSE',sqrt(mean(errorBP.^2,'all')),'LossAtZero',loss(0));
model.Parameters=table(["rbar";"theta";"sigma";"lambda"], ...
    [rbar;theta;sigma;lambda],[rbar;theta/Delta;sigma/sqrt(Delta);lambda/sqrt(Delta)], ...
    ["Annual rate; unchanged";"Speed / year (approx.)";"Shock / sqrt(year)";"Reporting scale only"], ...
    'VariableNames',{'Parameter','WeeklyModel','AnnualEquivalent','AnnualMeaning'});
model.Fit=table(tau',100*mean(yData,1)',100*mean(yHat,1)', ...
    sqrt(mean(errorBP.^2,1))',mean(errorBP,1)', ...
    'VariableNames',{'Years','Reference_pct','Model_pct','RMSE_bp','Bias_bp'});
end

function value=priceLoss(lambda,base,sensitivity,target)
value=mean((exp(base+lambda*sensitivity)-target).^2,'all');
if ~isfinite(value), value=realmax; end
end

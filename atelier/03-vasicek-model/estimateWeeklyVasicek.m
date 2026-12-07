function model = estimateWeeklyVasicek(dataDir,settings)
% Step 1 needs only the short-rate file. No yield curve is read here.
assert(settings.StartDate<settings.EndDate,'From must be earlier than To.');
assert(ismember(settings.Sampling,{'Friday values','Weekly averages'}),'Unknown weekly sampling rule.');
if ~isfield(settings,'RateRMSEWindowWeeks'), settings.RateRMSEWindowWeeks=52; end
if ~isfield(settings,'RateTrainingWeeks'), settings.RateTrainingWeeks=260; end
if ~isfield(settings,'ForecastRMSEWindowWeeks'), settings.ForecastRMSEWindowWeeks=52; end
Delta=1/52;
T=readtable(fullfile(dataDir,'DGS1MO.csv'),'TreatAsMissing',{'.','NA',''});
T.Properties.VariableNames{1}='Date'; T.Date=datetime(T.Date);
T=sortrows(rmmissing(T(:,{'Date','DGS1MO'})),'Date');
assert(numel(unique(T.Date))==height(T),'The short-rate file has duplicate dates.');
availableFrom=T.Date(1); availableTo=T.Date(end);
% From/To select Friday-labelled weekly observations. Form each weekly value
% from its full set of available business days, even when From is a Friday.
% Filtering daily rows first would turn the first weekly mean into one day.
labels=dateshift(T.Date,'start','week')+caldays(5);
selected=labels>=settings.StartDate & labels<=settings.EndDate;
T=T(selected,:); labels=labels(selected);
assert(height(T)>20,'Choose a longer date range.');
weeks=unique(labels);
weeklyRate=nan(size(weeks)); sourceDates=NaT(size(weeks));
sourceStartDates=NaT(size(weeks)); sourceRows=cell(numel(weeks),1);
for k=1:numel(weeks)
    rows=find(labels==weeks(k));
    % FRED End of Period uses the last available rate within the week.
    if strcmp(settings.Sampling,'Friday values'), rows=rows(end); end
    sourceRows{k}=rows;
    weeklyRate(k)=mean(T.DGS1MO(rows))/100;
    sourceDates(k)=T.Date(rows(end)); sourceStartDates(k)=T.Date(rows(1));
end
pair=days(diff(weeks))==7;
rt=weeklyRate(1:end-1); rt=rt(pair);
rNext=weeklyRate(2:end); rNext=rNext(pair);
pairDates=weeks(2:end); pairDates=pairDates(pair);
pairStart=weeks(1:end-1); pairStart=pairStart(pair);
X=[ones(size(rt)),rt];
assert(numel(rt)>10 && rank(X)==2,'Not enough weekly data to estimate the model.');
coefficients=X\rNext; a=coefficients(1); b=coefficients(2);
fitted=X*coefficients; residual=rNext-fitted;
theta=1-b; sigma=sqrt(sum(residual.^2)/(numel(rt)-2));
assert(theta>0 && theta<1,'This window does not give positive, stable mean reversion. Try another range.');
rbar=a/theta;
model=struct('Settings',settings,'DataDir',dataDir,'Dates',weeks,'Rates',weeklyRate, ...
    'SourceDates',sourceDates,'SourceStartDates',sourceStartDates,'SourceRows',{sourceRows}, ...
    'DailyData',T,'PairDates',pairDates,'PairStart',pairStart,'CurrentRate',rt, ...
    'NextRate',rNext,'Fitted',fitted,'Residual',residual,'a',a,'b',b, ...
    'theta',theta,'rbar',rbar,'sigma',sigma,'Delta',Delta, ...
    'HalfLifeYears',log(0.5)/log(b)*Delta,'SkippedPairs',sum(~pair),'SampleMean',mean(weeklyRate), ...
    'PricingComplete',false,'PricingMessage','Step 1 is ready. Fit pricing when you want to continue.');
model.RateRMSE=1e4*sqrt(mean(residual.^2));
model.RateRMSEHistory=weeklyVasicekRMSE(pairDates,residual,settings.RateRMSEWindowWeeks);
model.RateForecast=rollingWeeklyVasicekRates(weeks,weeklyRate,settings.RateTrainingWeeks,settings.ForecastRMSEWindowWeeks);
model.Parameters=table(["rbar";"theta";"sigma"],[rbar;theta;sigma], ...
    [rbar;theta/Delta;sigma/sqrt(Delta)], ...
    ["Annual rate; unchanged";"Speed / year (approx.)";"Shock / sqrt(year)"], ...
    'VariableNames',{'Parameter','WeeklyModel','AnnualEquivalent','AnnualMeaning'});
model.SampleAudit=table("DGS1MO",1,Delta,string(settings.Sampling), ...
    settings.StartDate,settings.EndDate,availableFrom,availableTo,weeks(1),weeks(end), ...
    sourceStartDates(1),sourceDates(end),numel(weeks),numel(rt),sum(cellfun(@numel,sourceRows)), ...
    numel(sourceRows{1}),numel(sourceRows{end}),100*model.SampleMean,100*rbar,theta,sigma, ...
    'VariableNames',{'Series','MaturityMonths','Delta_years','Sampling','RequestedFromWeek','RequestedToWeek', ...
    'AvailableDailyFrom','AvailableDailyTo','FirstWeek','LastWeek','FirstSourceDate','LastSourceDate', ...
    'WeeklyObservations','RegressionPairs','SourceDaysUsed','FirstWeekSourceDays','LastWeekSourceDays', ...
    'SampleMean_pct','FittedRbar_pct','Theta_weekly','Sigma_weekly'});
model.SampleAudit.Frequency="Weekly, Ending Friday";
if strcmp(settings.Sampling,'Friday values')
    model.SampleAudit.Aggregation="End of Period";
else
    model.SampleAudit.Aggregation="Average";
end
end

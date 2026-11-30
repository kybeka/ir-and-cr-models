function model = estimateWeeklyVasicek(dataDir,settings)
% Step 1 needs only the short-rate file. No yield curve is read here.
assert(settings.StartDate<settings.EndDate,'From must be earlier than To.');
assert(ismember(settings.Sampling,{'Friday values','Weekly averages'}),'Unknown weekly sampling rule.');
Delta=1/52;
T=readtable(fullfile(dataDir,'DGS1MO.csv'),'TreatAsMissing',{'.','NA',''});
T.Properties.VariableNames{1}='Date'; T.Date=datetime(T.Date);
T=sortrows(rmmissing(T(:,{'Date','DGS1MO'})),'Date');
assert(numel(unique(T.Date))==height(T),'The short-rate file has duplicate dates.');
T=T(T.Date>=settings.StartDate & T.Date<=settings.EndDate,:);
assert(height(T)>20,'Choose a longer date range.');
labels=dateshift(T.Date,'start','week')+caldays(5);
weeks=unique(labels); weeks=weeks(weeks<=settings.EndDate);
weeklyRate=nan(size(weeks)); sourceDates=NaT(size(weeks));
sourceStartDates=NaT(size(weeks)); sourceRows=cell(numel(weeks),1);
for k=1:numel(weeks)
    rows=find(labels==weeks(k));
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
    'HalfLifeYears',log(0.5)/log(b)*Delta,'SkippedPairs',sum(~pair), ...
    'PricingComplete',false,'PricingMessage','Step 1 is ready. Fit pricing when you want to continue.');
model.Parameters=table(["rbar";"theta";"sigma"],[rbar;theta;sigma], ...
    [rbar;theta/Delta;sigma/sqrt(Delta)], ...
    ["Annual rate; unchanged";"Speed / year (approx.)";"Shock / sqrt(year)"], ...
    'VariableNames',{'Parameter','WeeklyModel','AnnualEquivalent','AnnualMeaning'});
end

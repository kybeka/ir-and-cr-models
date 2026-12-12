function data = readReferenceTreasury(dataDir,settings)
% Keep the supplied daily quotes unchanged and prepare the reference sample.
file=fullfile(dataDir,'us_treasury_yields.csv');
assert(isfile(file),'The shared daily Treasury file is missing.');
T=readtable(file,'TreatAsMissing',{'NA','.',''}); T.Date=datetime(T.Date);
T=sortrows(T,'Date');
assert(~any(isnat(T.Date)) && numel(unique(T.Date))==height(T),'Treasury dates must be valid and unique.');
maturities=[.25 .5 1 2 3 5 7 10 20 30];
names={'DGS3MO','DGS6MO','DGS1','DGS2','DGS3','DGS5','DGS7','DGS10','DGS20','DGS30'};
if isfield(settings,'Maturities')
    selected=ismember(maturities,settings.Maturities);
    assert(all(ismember(settings.Maturities,maturities)),'Choose maturities available in the daily Treasury file.');
else
    selected=maturities<=settings.MaxMaturity;
end
maturities=maturities(selected); names=names(selected);
assert(all(ismember([{'DGS1MO'},names],T.Properties.VariableNames)),'The Treasury file is missing a requested series.');
available=[T.Date(1),T.Date(end)];
nextDay=T.Date(find(T.Date>settings.EndDate,1));
if isempty(nextDay), nextDay=NaT; end
keep=T.Date>=settings.StartDate & T.Date<=settings.EndDate;
requireShort=true; if isfield(settings,'RequireShortRate'), requireShort=settings.RequireShortRate; end
if requireShort, keep=keep & isfinite(T.DGS1MO); end
T=T(keep,:);
assert(~isempty(T),'No one-month Treasury rates fall inside this period.');
frequency='Weekly Friday'; if isfield(settings,'Frequency'), frequency=settings.Frequency; end
switch frequency
    case 'Weekly Friday'
        groups=dateshift(T.Date,'start','week');
        last=[groups(2:end)~=groups(1:end-1);true];
        finished=weekday(T.Date(end))==6;
        if ~isnat(nextDay), finished=dateshift(nextDay,'start','week')>groups(end); end
        if ~finished, last(end)=false; end
        T=T(last,:); periods=groups(last)+caldays(5);
    case 'Monthly'
        groups=dateshift(T.Date,'start','month');
        [periods,last]=unique(groups,'last'); T=T(last,:);
    case 'Daily'
        periods=T.Date;
    otherwise
        error('Choose Daily, Weekly Friday or Monthly observations.');
end
quotes=T{:,names}/100;
data=struct('Dates',periods,'SourceDates',T.Date,'ShortRate',treasuryContinuousYield(T.DGS1MO/100,1/12), ...
    'Yields',treasuryContinuousYield(quotes,maturities),'QuotedYields',quotes,'Maturities',maturities, ...
    'Names',{names},'DailyData',T,'AvailableFrom',available(1),'AvailableTo',available(2), ...
    'NextStoredDate',nextDay, ...
    'Convention',"Reference convention: log(1 + quote*h)/h, h=min(maturity, 0.5); par yields used as a pricing proxy");
end

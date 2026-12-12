function data = prepareNFactorData(dataDir,settings)
% Form matched observations before estimating PCA; never interpolate factors.
assert(isscalar(settings.StartDate) && isscalar(settings.EndDate) && ...
    ~isnat(settings.StartDate) && ~isnat(settings.EndDate) && settings.StartDate<=settings.EndDate, ...
    'From must not be after To, and both dates must be valid.');
assert(ismember(settings.Frequency,{'Weekly Friday','Monthly'}),'Choose Weekly Friday or Monthly observations.');
assert(ismember(settings.Source,{'GSW','FRED','FRED daily'}),'Choose GSW, FRED monthly or the daily FRED comparison.');
addpath(fullfile(fileparts(fileparts(mfilename('fullpath'))),'common'));
validateattributes(settings.MaxMaturity,{'numeric'},{'scalar','integer','>=',3,'<=',30});
validateattributes(settings.Components,{'numeric'},{'scalar','integer','>=',1,'<=',3});
validateattributes(settings.IncludeShortRate,{'logical'},{'scalar'});
weekly=strcmp(settings.Frequency,'Weekly Friday');
assert(~weekly || ~strcmp(settings.Source,'FRED'), ...
    'The supplied FRED yield files are monthly. Choose GSW for weekly PCA; monthly scores cannot be interpolated into weekly factors.');
if strcmp(settings.Source,'FRED daily')
    reference=readReferenceTreasury(dataDir,settings);
    complete=all(isfinite(reference.Yields),2);
    periods=reference.Dates(complete); levels=100*reference.Yields(complete,:);
    shortRate=reference.ShortRate(complete); mats=reference.Maturities;
    labels=cellstr(compose('%gY',mats));
    sourceDates=reference.SourceDates(complete);
    audit=sourceAudit(periods,sourceDates,sourceDates,sourceDates,ones(size(periods)));
    sourceDates=audit;
    if ~settings.IncludeShortRate, shortRate=[]; end
    sampling="Reference FRED: last one-month observation of each completed week; matching curve on that source day";
    if ~weekly, sampling="Reference FRED: last one-month observation of each month; matching curve on that source day"; end
elseif strcmp(settings.Source,'GSW')
    [periods,levels,shortRate,sourceDates,mats,labels]=gswObservations(dataDir,settings,weekly);
    if weekly
        sampling="Friday end of period: last common complete business-day row within each week";
    else
        sampling="Month end: last common complete business-day row within each month";
    end
else
    [periods,levels,shortRate,sourceDates,mats,labels]=fredObservations(dataDir,settings.IncludeShortRate);
    sampling="Monthly averages: supplied FRED yields; daily 1-month rates averaged within each month";
    if ~settings.IncludeShortRate, sampling="Monthly averages from the supplied FRED yield series"; end
end
assert(~isempty(periods),'No complete observations overlap for the chosen yields and short rate.');
availableFrom=periods(1); availableTo=periods(end);
from=settings.StartDate; to=settings.EndDate;
if ~weekly, from=dateshift(from,'start','month'); to=dateshift(to,'start','month'); end
selected=periods>=from & periods<=to;
periods=periods(selected); levels=levels(selected,:); sourceDates=sourceDates(selected,:);
if settings.IncludeShortRate, shortRate=shortRate(selected); end
assert(numel(periods)>=4,'Choose at least four complete observations for PCA.');
signConvention='Original'; if strcmp(settings.Source,'FRED daily'), signConvention='Reference'; end
pca=calculateYieldCurvePCA(levels,settings.Components,signConvention);
pca.Dates=periods; pca.Levels=levels; pca.Input=levels; pca.Maturities=mats; pca.Labels=labels;
states=pca.Scores(:,1:settings.Components)/100;
stateNames=cellstr(compose('PC%d',1:settings.Components)); stateLabels=stateNames;
if settings.IncludeShortRate
    states=[shortRate,states]; stateNames=[{'ShortRate'},stateNames]; stateLabels=[{'1M short rate'},stateLabels];
end
Delta=1/12;
if weekly, Delta=1/52; end
audit=table(settings.StartDate,settings.EndDate,periods(1),periods(end),availableFrom,availableTo, ...
    numel(periods),string(settings.Source),string(settings.Frequency),sampling,settings.IncludeShortRate, ...
    settings.Components,size(states,2),'VariableNames', ...
    {'RequestedFrom','RequestedTo','ActualFrom','ActualTo','AvailableFrom','AvailableTo','Observations', ...
    'Source','Frequency','Sampling','IncludeShortRate','Components','StateCount'});
data=struct('Settings',settings,'Dates',periods,'States',states,'Labels',{stateLabels}, ...
    'StateNames',{stateNames},'Delta',Delta,'PCA',pca,'SourceDates',sourceDates,'Sampling',sampling, ...
    'ShortRate',shortRate,'SampleAudit',audit);
data.YieldConvention="GSW continuously compounded zero-coupon yields";
if strcmp(settings.Source,'FRED daily'), data.YieldConvention=reference.Convention; end
if strcmp(settings.Source,'FRED'), data.YieldConvention="Quoted monthly FRED yields; estimation only"; end
data.SampleAudit.YieldConvention=data.YieldConvention;
end

function [periods,levels,shortRate,audit,mats,labels]=gswObservations(dataDir,settings,weekly)
file=fullfile(dataDir,'feds200628.csv'); lines=splitlines(fileread(file));
header=find(startsWith(strtrim(lines),'Date,'),1);
assert(~isempty(header),'Cannot find the GSW Date header.');
T=readtable(file,'NumHeaderLines',header-1,'TreatAsMissing',{'NA','.', ''}); T.Date=datetime(T.Date);
mats=1:settings.MaxMaturity; ids=cellstr(compose('SVENY%02d',mats)); labels=cellstr(compose('%dY',mats));
assert(all(ismember(ids,T.Properties.VariableNames)),'The GSW file is missing a requested maturity.');
T=sortrows(T(:,[{'Date'},ids]),'Date'); checkDates(T.Date,'GSW');
T=T(all(isfinite(T{:,ids}),2) & weekday(T.Date)>=2 & weekday(T.Date)<=6,:);
if settings.IncludeShortRate
    short=readShortRate(dataDir); T=innerjoin(T,short,'Keys','Date');
end
periodLabel=dateshift(T.Date,'start','month');
if weekly, periodLabel=dateshift(T.Date,'start','week')+caldays(5); end
[periods,picks]=unique(periodLabel,'last'); T=T(picks,:);
levels=T{:,ids}; shortRate=[];
shortStart=NaT(height(T),1); shortEnd=shortStart; shortDays=zeros(height(T),1);
if settings.IncludeShortRate
    shortRate=T.DGS1MO/100; shortStart=T.Date; shortEnd=T.Date; shortDays(:)=1;
end
audit=sourceAudit(periods,T.Date,shortStart,shortEnd,shortDays);
end

function [periods,levels,shortRate,audit,mats,labels]=fredObservations(dataDir,includeShort)
ids={'TB3MS','GS2','GS5','GS10'}; mats=[.25 2 5 10]; labels={'3M','2Y','5Y','10Y'};
combined=[];
for k=1:numel(ids)
    T=readtable(fullfile(dataDir,[ids{k},'.csv']),'TreatAsMissing',{'.','NA',''});
    T.Properties.VariableNames{1}='Date'; T.Date=dateshift(datetime(T.Date),'start','month');
    assert(ismember(ids{k},T.Properties.VariableNames),'A FRED yield file is missing its series column.');
    T=sortrows(T(:,{'Date',ids{k}}),'Date'); checkDates(T.Date,ids{k});
    T=T(isfinite(T{:,ids{k}}),:);
    if k==1, combined=T; else, combined=innerjoin(combined,T,'Keys','Date'); end
end
if includeShort
    T=readShortRate(dataDir); months=dateshift(T.Date,'start','month'); periods=unique(months);
    monthlyRate=zeros(numel(periods),1); shortStart=NaT(numel(periods),1); shortEnd=shortStart;
    shortDays=zeros(numel(periods),1);
    for k=1:numel(periods)
        selected=months==periods(k); dates=T.Date(selected);
        monthlyRate(k)=mean(T.DGS1MO(selected)); shortStart(k)=dates(1); shortEnd(k)=dates(end);
        shortDays(k)=sum(selected);
    end
    short=table(periods,monthlyRate,shortStart,shortEnd,shortDays, ...
        'VariableNames',{'Date','DGS1MO','ShortStart','ShortEnd','ShortDays'});
    combined=innerjoin(combined,short,'Keys','Date');
end
combined=sortrows(combined,'Date'); periods=combined.Date; levels=combined{:,ids}; shortRate=[];
shortStart=NaT(height(combined),1); shortEnd=shortStart; shortDays=zeros(height(combined),1);
if includeShort
    shortRate=combined.DGS1MO/100; shortStart=combined.ShortStart;
    shortEnd=combined.ShortEnd; shortDays=combined.ShortDays;
end
audit=sourceAudit(periods,periods,shortStart,shortEnd,shortDays);
end

function T=readShortRate(dataDir)
T=readtable(fullfile(dataDir,'DGS1MO.csv'),'TreatAsMissing',{'.','NA',''});
T.Properties.VariableNames{1}='Date'; T.Date=datetime(T.Date);
assert(ismember('DGS1MO',T.Properties.VariableNames),'The short-rate file must contain DGS1MO.');
T=sortrows(T(:,{'Date','DGS1MO'}),'Date'); checkDates(T.Date,'DGS1MO');
T=T(isfinite(T.DGS1MO) & weekday(T.Date)>=2 & weekday(T.Date)<=6,:);
end

function checkDates(dates,series)
assert(~any(isnat(dates)),'The %s file has a missing date.',series);
assert(numel(unique(dates))==numel(dates),'The %s file has duplicate dates.',series);
end

function audit=sourceAudit(periods,yieldDates,shortStart,shortEnd,shortDays)
audit=table(periods,yieldDates,shortStart,shortEnd,shortDays,'VariableNames', ...
    {'Period','YieldSourceDate','ShortRateSourceStart','ShortRateSourceEnd','ShortRateSourceDays'});
end

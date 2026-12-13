function model = fitYieldCurvePCA(dataDir,settings)
% Prepare the selected yield sample before fitting covariance PCA.
assert(settings.StartDate<=settings.EndDate,'From must not be after To.');
assert(ismember(settings.Source,{'GSW','FRED','FRED daily'}),'Choose GSW, FRED monthly or the daily FRED comparison.');
frequency='Monthly'; signConvention='Original';
if strcmp(settings.Source,'FRED daily')
    addpath(fullfile(fileparts(fileparts(mfilename('fullpath'))),'common'));
    if ~isfield(settings,'Frequency'), settings.Frequency='Daily'; end
    assert(ismember(settings.Frequency,{'Daily','Monthly'}),'PCA comparison supports daily or monthly observations.');
    selection=settings; selection.RequireShortRate=false; selection.Frequency='Daily';
    reference=readReferenceTreasury(dataDir,selection);
    complete=all(isfinite(reference.QuotedYields),2);
    dates=reference.Dates(complete); levels=100*reference.QuotedYields(complete,:);
    ids=reference.Names; mats=reference.Maturities; labels=cellstr(compose('%gY',mats));
    availableTo=reference.AvailableTo; frequency=settings.Frequency; signConvention='Reference';
    levelDates=dates; fullLevels=levels;
    if strcmp(frequency,'Monthly')
        monthID=12*year(dates)+month(dates); picks=find([diff(monthID)~=0;true]);
        finished=false;
        if ~isnat(reference.NextStoredDate)
            finished=12*year(reference.NextStoredDate)+month(reference.NextStoredDate)>monthID(end);
        else
            lastWeekday=dateshift(dates(end),'end','month');
            while ismember(weekday(lastWeekday),[1 7]), lastWeekday=lastWeekday-caldays(1); end
            finished=dates(end)>=lastWeekday;
        end
        if ~finished, picks(end)=[]; end
        dates=dates(picks); levels=levels(picks,:);
    end
elseif strcmp(settings.Source,'GSW')
    validateattributes(settings.MaxMaturity,{'numeric'},{'scalar','integer','>=',3,'<=',30});
    file=fullfile(dataDir,'feds200628.csv');
    lines=splitlines(fileread(file)); h=find(startsWith(strtrim(lines),'Date,'),1);
    assert(~isempty(h),'Cannot find the GSW Date header.');
    G=readtable(file,'NumHeaderLines',h-1,'TreatAsMissing',{'NA',''}); G.Date=datetime(G.Date);
    mats=1:settings.MaxMaturity; ids=cellstr(compose('SVENY%02d',mats));
    labels=cellstr(compose('%dY',mats));
    availableTo=max(G.Date);
    daily=sortrows(table2timetable(G(:,[{'Date'},ids])));
    monthly=retime(daily,'monthly','lastvalue');
else
    ids={'TB3MS','GS2','GS5','GS10'}; mats=[.25 2 5 10]; labels={'3M','2Y','5Y','10Y'};
    monthly=[]; availableTo=NaT;
    for k=1:numel(ids)
        T=readtable(fullfile(dataDir,[ids{k},'.csv']),'TreatAsMissing',{'.','NA',''});
        T.Properties.VariableNames{1}='Date'; T.Date=datetime(T.Date);
        availableTo=max([availableTo;T.Date],[],'omitmissing');
        series=table2timetable(T(:,{'Date',ids{k}}));
        if isempty(monthly), monthly=series; else, monthly=synchronize(monthly,series,'union'); end
    end
end
if ~strcmp(settings.Source,'FRED daily')
from=dateshift(settings.StartDate,'start','month'); to=dateshift(settings.EndDate,'start','month');
C=monthly(:,ids); C=C(C.Properties.RowTimes>=from & C.Properties.RowTimes<=to,:); C=rmmissing(C);
dates=C.Properties.RowTimes; levels=C{:,:};
end
Y=levels;
assert(size(Y,1)>=4+logical(settings.UseChanges),'Choose at least four usable observations after differencing.');
if settings.UseChanges
    pair=true(numel(dates)-1,1);
    if strcmp(settings.Source,'FRED daily')
        if strcmp(frequency,'Monthly'), pair=diff(12*year(dates)+month(dates))==1;
        else, pair=days(diff(dates))<=7; end
    end
    Y=diff(Y); Y=Y(pair,:); dates=dates(2:end); dates=dates(pair);
    levels=levels(2:end,:); levels=levels(pair,:);
end
assert(size(Y,1)>=4,'Choose at least four usable observations.');
core=calculateYieldCurvePCA(Y,settings.Components,signConvention);
model=struct('Settings',settings,'Dates',dates,'Maturities',mats,'Labels',{labels}, ...
    'AvailableTo',availableTo,'Frequency',frequency,'Input',Y,'Levels',levels(end-size(Y,1)+1:end,:), ...
    'Mean',core.Mean,'Covariance',core.Covariance,'Loadings',core.Loadings,'Eigenvalues',core.Eigenvalues, ...
    'Explained',core.Explained,'Cumulative',core.Cumulative,'Scores',core.Scores, ...
    'Reconstructed',core.Reconstructed,'RMSE_bp',core.RMSE_bp);
if strcmp(settings.Source,'FRED daily')
    model.LevelDates=levelDates; model.LevelYields=fullLevels; model.LevelMean=mean(fullLevels,1);
    model.LevelScores=(fullLevels-model.LevelMean)*core.Loadings;
end
end

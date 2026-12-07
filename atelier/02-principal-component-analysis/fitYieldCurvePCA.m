function model = fitYieldCurvePCA(dataDir,settings)
% The same monthly covariance PCA as YieldCurvePCA.m, without opening figures.
assert(settings.StartDate<=settings.EndDate,'From month must not be after To month.');
assert(ismember(settings.Source,{'GSW','FRED'}),'Choose GSW or FRED data.');
if strcmp(settings.Source,'GSW')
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
from=dateshift(settings.StartDate,'start','month'); to=dateshift(settings.EndDate,'start','month');
C=monthly(:,ids); C=C(C.Properties.RowTimes>=from & C.Properties.RowTimes<=to,:); C=rmmissing(C);
dates=C.Properties.RowTimes; levels=C{:,:}; Y=levels;
if settings.UseChanges, Y=diff(Y); dates=dates(2:end); end
assert(size(Y,1)>=4,'Choose at least four usable monthly observations.');
core=calculateYieldCurvePCA(Y,settings.Components);
model=struct('Settings',settings,'Dates',dates,'Maturities',mats,'Labels',{labels}, ...
    'AvailableTo',availableTo,'Input',Y,'Levels',levels(end-size(Y,1)+1:end,:), ...
    'Mean',core.Mean,'Covariance',core.Covariance,'Loadings',core.Loadings,'Eigenvalues',core.Eigenvalues, ...
    'Explained',core.Explained,'Cumulative',core.Cumulative,'Scores',core.Scores, ...
    'Reconstructed',core.Reconstructed,'RMSE_bp',core.RMSE_bp);
end

function checkNFactorData
% Known files test matching before PCA, aggregation, units and missing periods.
root=fileparts(fileparts(mfilename('fullpath'))); initialPath=path;
addpath(fullfile(root,'atelier','02-principal-component-analysis'),fullfile(root,'atelier','04-n-factor-model'));
restorePath=onCleanup(@() path(initialPath));
scratch=tempname; mkdir(scratch); removeScratch=onCleanup(@() rmdir(scratch,'s'));
centered=[2 0 0;-2 0 0;0 1 0;0 -1 0;0 0 .5;0 0 -.5];
Y=centered+[3 4 5]; known=calculateYieldCurvePCA(Y,2);
assert(norm(known.Mean-[3 4 5])<1e-12 && norm(known.Covariance-diag([8 2 .5]/5),'fro')<1e-12);
assert(norm(known.Loadings-eye(3),'fro')<1e-12 && norm(known.Scores-centered,'fro')<1e-12);
assert(norm(known.Explained-[8;2;.5]/10.5)<1e-12);
assert(norm(known.RMSE_bp-[0 0 100*sqrt(.5/6)])<1e-12);
allPC=calculateYieldCurvePCA(Y,3); assert(norm(allPC.Reconstructed-Y,'fro')<1e-12);

weeklyDir=fullfile(scratch,'weekly'); mkdir(weeklyDir);
weeks=(datetime(2020,1,3):calweeks(1):datetime(2020,2,21))';
dates=reshape([weeks-caldays(1),weeks]',[],1); t=(1:numel(dates))';
yields=[2+sin(.3*t),2.4+.1*t+cos(.2*t),3+.02*t.^2]; yields(4,2)=NaN;
rates=1+.03*t+.1*sin(t); rates([2 5 6])=NaN;
writeGSW(weeklyDir,dates,yields); writeRates(weeklyDir,dates,rates);
settings=struct('Frequency','Weekly Friday','Source','GSW','StartDate',weeks(1),'EndDate',weeks(end), ...
    'MaxMaturity',3,'Components',1,'IncludeShortRate',true);
data=prepareNFactorData(weeklyDir,settings); picks=[1;3;8;10;12;14;16];
assert(isequal(data.Dates,weeks([1 2 4 5 6 7 8])) && data.Delta==1/52);
assert(isequal(data.SourceDates.Period,data.Dates));
assert(isequal(data.SourceDates.YieldSourceDate,dates(picks)));
assert(isequal(data.SourceDates.ShortRateSourceStart,dates(picks)) && all(data.SourceDates.ShortRateSourceDays==1));
assert(max(abs(data.States(:,1)-rates(picks)/100))<1e-12);
assert(norm(data.PCA.Input-yields(picks,:),'fro')<1e-12 && norm(data.PCA.Mean-mean(yields(picks,:),1))<1e-12);
assert(norm(data.States(:,2)-data.PCA.Scores(:,1)/100)<1e-12);
assert(isequal(data.StateNames,{'ShortRate','PC1'}) && isequal(data.Labels,{'1M short rate','PC1'}));
assert(data.SampleAudit.Observations==7 && data.SampleAudit.ActualFrom==weeks(1));
assert(data.SourceDates.YieldSourceDate(1)<settings.StartDate, ...
    'A Friday From label must retain the earlier source days from that week.');
settings.Components=3; expanded=prepareNFactorData(weeklyDir,settings);
assert(size(expanded.States,2)==4 && norm(expanded.States(:,2)-data.States(:,2))<1e-12);
assert(norm(expanded.States(:,2:4)-expanded.PCA.Scores(:,1:3)/100,'fro')<1e-12);
assert(abs(sum(expanded.PCA.Explained)-1)<1e-12 && max(abs(mean(expanded.States(:,2:4),1)))<1e-12);
settings.StartDate=weeks(2); shorter=prepareNFactorData(weeklyDir,settings);
assert(shorter.Dates(1)==weeks(2) && norm(shorter.PCA.Mean-mean(yields(picks(2:end),:),1))<1e-12);
delete(fullfile(weeklyDir,'DGS1MO.csv')); settings.StartDate=weeks(1); settings.IncludeShortRate=false;
pcOnly=prepareNFactorData(weeklyDir,settings);
assert(numel(pcOnly.Dates)==8 && isempty(pcOnly.ShortRate) && size(pcOnly.States,2)==3);
assert(isequal(pcOnly.StateNames,{'PC1','PC2','PC3'}) && all(isnat(pcOnly.SourceDates.ShortRateSourceEnd)));
assert(pcOnly.SourceDates.YieldSourceDate(1)==weeks(1), ...
    'Without the short rate, use the last complete GSW row itself.');
bad=settings; bad.Source='FRED'; expectReject(@() prepareNFactorData(weeklyDir,bad),'monthly');
bad=settings; bad.StartDate=weeks(end); expectReject(@() prepareNFactorData(weeklyDir,bad),'four');

monthlyDir=fullfile(scratch,'monthly-gsw'); mkdir(monthlyDir);
months=(datetime(2020,1,1):calmonths(1):datetime(2020,6,1))';
days=NaT(2*numel(months),1);
for k=1:numel(months)
    candidates=(months(k):caldays(1):months(k)+caldays(20))';
    business=candidates(weekday(candidates)>=2 & weekday(candidates)<=6);
    days(2*k-1:2*k)=business([2 5]);
end
t=(1:numel(days))'; monthYields=[1+.1*t,2+sin(.4*t),3+.03*t.^2]; monthRates=2+.05*t;
monthRates(2)=NaN; writeGSW(monthlyDir,days,monthYields); writeRates(monthlyDir,days,monthRates);
monthly=settings; monthly.Frequency='Monthly'; monthly.IncludeShortRate=true;
monthly.StartDate=months(1)+caldays(17); monthly.EndDate=months(end);
data=prepareNFactorData(monthlyDir,monthly); picks=[1;4;6;8;10;12];
assert(data.Delta==1/12 && isequal(data.Dates,months));
assert(isequal(data.SourceDates.YieldSourceDate,days(picks)) && norm(data.PCA.Levels-monthYields(picks,:),'fro')<1e-12);
assert(norm(data.ShortRate-monthRates(picks)/100)<1e-12);

fredDir=fullfile(scratch,'monthly-fred'); mkdir(fredDir);
ids={'TB3MS','GS2','GS5','GS10'}; t=(1:numel(months))';
fredYields=[1+.1*t,2+sin(.4*t),3+.03*t.^2,4+cos(.2*t)]; fredYields(3,2)=NaN;
for k=1:numel(ids)
    T=table(months,fredYields(:,k),'VariableNames',{'observation_date',ids{k}});
    writetable(T,fullfile(fredDir,[ids{k},'.csv']));
end
dailyDates=NaT(0,1); dailyRates=zeros(0,1); average=zeros(numel(months),1);
firstSource=NaT(numel(months),1); lastSource=firstSource; counts=zeros(numel(months),1);
for k=1:numel(months)
    candidates=(months(k):caldays(1):months(k)+caldays(9))';
    candidates=candidates(weekday(candidates)>=2 & weekday(candidates)<=6);
    rates=k+(1:numel(candidates))'/10;
    dailyDates=[dailyDates;candidates]; dailyRates=[dailyRates;rates]; %#ok<AGROW>
    average(k)=mean(rates); firstSource(k)=candidates(1); lastSource(k)=candidates(end); counts(k)=numel(candidates);
end
writeRates(fredDir,dailyDates,dailyRates);
monthly.Source='FRED'; data=prepareNFactorData(fredDir,monthly); keep=[1;2;4;5;6];
assert(isequal(data.Dates,months(keep)) && norm(data.PCA.Input-fredYields(keep,:),'fro')<1e-12);
assert(max(abs(data.ShortRate-average(keep)/100))<1e-12);
assert(isequal(data.SourceDates.ShortRateSourceStart,firstSource(keep)));
assert(isequal(data.SourceDates.ShortRateSourceEnd,lastSource(keep)) && isequal(data.SourceDates.ShortRateSourceDays,counts(keep)));
assert(contains(data.Sampling,'Monthly averages') && data.SampleAudit.StateCount==4);
wrapper=struct('Source','FRED','StartDate',monthly.StartDate,'EndDate',monthly.EndDate, ...
    'UseChanges',false,'MaxMaturity',3,'Components',3);
legacy=fitYieldCurvePCA(fredDir,wrapper);
assert(isequal(legacy.Dates,data.Dates) && isequal(legacy.Input,data.PCA.Input));
assert(norm(legacy.Loadings-data.PCA.Loadings,'fro')<1e-12 && norm(legacy.Scores-data.PCA.Scores,'fro')<1e-12);
wrapper.UseChanges=true; changes=fitYieldCurvePCA(fredDir,wrapper);
expected=calculateYieldCurvePCA(diff(legacy.Input),3);
assert(isequal(changes.Dates,legacy.Dates(2:end)) && norm(changes.Scores-expected.Scores,'fro')<1e-12);
delete(fullfile(fredDir,'DGS1MO.csv')); monthly.IncludeShortRate=false;
withoutShort=prepareNFactorData(fredDir,monthly);
assert(isequal(withoutShort.Dates,data.Dates) && isempty(withoutShort.ShortRate));
constantDir=fullfile(scratch,'constant'); mkdir(constantDir);
writeGSW(constantDir,days,ones(numel(days),3)); monthly.Source='GSW';
expectReject(@() prepareNFactorData(constantDir,monthly),'variation');
fprintf('PASS: PCA covariance/signs/units, matched Friday and month-end rows, missing periods, monthly FRED averages, optional short rate, shared-core parity and invalid samples\n');
end

function writeGSW(folder,dates,yields)
T=table(dates,yields(:,1),yields(:,2),yields(:,3),'VariableNames',{'Date','SVENY01','SVENY02','SVENY03'});
writetable(T,fullfile(folder,'feds200628.csv'));
end

function writeRates(folder,dates,rates)
T=table(dates,rates,'VariableNames',{'observation_date','DGS1MO'});
writetable(T,fullfile(folder,'DGS1MO.csv'));
end

function expectReject(action,fragment)
rejected=false;
try
    action();
catch err
    rejected=contains(err.message,fragment);
end
assert(rejected,'The invalid sample did not produce the expected error.');
end

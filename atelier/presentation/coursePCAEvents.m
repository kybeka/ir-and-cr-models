function events = coursePCAEvents(comparison,dataDir,offsetMonths)
% The event view uses the main PCA basis rather than a second hidden PCA fit.
if nargin<3, offsetMonths=0; end
pca=comparison.PCA; settings=pca.Settings;
if strcmp(settings.Source,'FRED daily')
    selection=settings; selection.Maturities=pca.Maturities;
    selection.RequireShortRate=false; selection.Frequency='Daily';
    source=readReferenceTreasury(dataDir,selection);
    complete=all(isfinite(source.QuotedYields),2);
    dates=source.Dates(complete); levels=100*source.QuotedYields(complete,:);
else
    file=fullfile(dataDir,'feds200628.csv'); lines=splitlines(fileread(file));
    header=find(startsWith(strtrim(lines),'Date,'),1);
    assert(~isempty(header),'Cannot find the GSW Date header.');
    ids=cellstr(compose('SVENY%02d',pca.Maturities));
    opts=detectImportOptions(file,'NumHeaderLines',header-1);
    opts.SelectedVariableNames=[{'Date'},ids]; opts=setvartype(opts,ids,'double');
    opts=setvaropts(opts,ids,'TreatAsMissing',{'NA',''});
    T=sortrows(readtable(file,opts),'Date'); T.Date=datetime(T.Date);
    keep=all(isfinite(T{:,ids}),2) & T.Date>=settings.StartDate & T.Date<=settings.EndDate;
    dates=T.Date(keep); levels=T{keep,ids};
end
definitions={
    'covid','COVID-19 stress','2020-02-24','2020-03-23', ...
    'A period of market stress and emergency monetary easing. The Fed announced expanded asset purchases on 23 March.', ...
    'https://www.federalreserve.gov/newsevents/pressreleases/monetary20200323a.htm';
    'tightening','2022 rate increases','2022-03-16','2022-12-14', ...
    'From the March to the December 2022 FOMC decisions. Compare the short and long ends of the curve over this window.', ...
    'https://www.federalreserve.gov/newsevents/pressreleases/monetary20221214a.htm'};
events=struct([]);
for k=1:size(definitions,1)
    item=struct('Key',definitions{k,1},'Name',definitions{k,2}, ...
        'Note',definitions{k,5},'SourceURL',definitions{k,6},'Available',false,'Message','','Result',[]);
    try
        item.Result=projectPCAEvent(dates,levels,pca,datetime(definitions{k,3}),datetime(definitions{k,4}),offsetMonths);
        item.Available=true;
    catch err
        item.Message=err.message;
    end
    if k==1, events=item; else, events(k)=item; end
end
end

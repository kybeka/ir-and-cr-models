function folder = refreshCourseFREDData(dataDir,options)
% Download an immutable local snapshot; the class dataset stays reproducible.
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
if nargin<1, dataDir=fullfile(root,'data','raw'); end
if nargin<2, options=struct(); end
if ~isfield(options,'StartDate'), options.StartDate=datetime(2000,1,1); end
if ~isfield(options,'EndDate'), options.EndDate=datetime('today'); end
if ~isfield(options,'ApiKey'), options.ApiKey=localKey(root); end
if ~isfield(options,'CacheRoot'), options.CacheRoot=fullfile(fileparts(dataDir),'private','fred-snapshots'); end
if ~isfield(options,'FetchFcn'), options.FetchFcn=@fetchSeries; end
assert(options.StartDate<options.EndDate,'The FRED start date must precede the end date.');
key=char(options.ApiKey);
assert(~isempty(regexp(key,'^[a-zA-Z0-9]{32}$','once')), ...
    'Set FRED_API_KEY in your environment or the ignored .env.local file. It must contain the 32-character key from your FRED account.');
series={'DGS1MO','DGS3MO','DGS6MO','DGS1','DGS2','DGS3','DGS5','DGS7','DGS10','DGS20','DGS30'};
combined=[];
for k=1:numel(series)
    try
        response=options.FetchFcn(series{k},options.StartDate,options.EndDate,key);
        assert(isstruct(response) && isfield(response,'observations'),'Missing observations.');
        observations=response.observations;
        assert(isstruct(observations) && ~isempty(observations),'No observations returned.');
        dates=datetime(string({observations.date})','InputFormat','yyyy-MM-dd');
        text=string({observations.value})'; values=str2double(text);
        assert(all(isfinite(values) | ismember(text,[".",""])), 'An observation is neither a number nor a missing value.');
        assert(~any(isnat(dates)) && numel(unique(dates))==numel(dates),'Invalid or repeated dates.');
        assert(all(dates>=options.StartDate & dates<=options.EndDate),'An observation falls outside the requested range.');
        if isfield(response,'count'), assert(response.count==numel(dates),'The API response is incomplete.'); end
        T=table(dates,values,'VariableNames',{'Date',series{k}});
        assert(any(isfinite(values)),'The series contains no numeric observations.');
    catch
        % Request errors may contain their full URL, including the key.
        error('ircr:FREDRequestFailed','Could not retrieve a complete %s series. Check your key and connection; existing snapshots are still available.',series{k});
    end
    if isempty(combined), combined=T; else, combined=outerjoin(combined,T,'Keys','Date','MergeKeys',true); end
end
combined=sortrows(combined,'Date');
combined=combined(any(isfinite(combined{:,series}),2),:);
assert(height(combined)>20,'FRED returned too few trading-day observations.');
if ~isfolder(options.CacheRoot), mkdir(options.CacheRoot); end
staging=tempname(options.CacheRoot); mkdir(staging);
cleanup=onCleanup(@() removeStaging(staging));
writetable(combined,fullfile(staging,'us_treasury_yields.csv'));
metadata=struct('DownloadedAt',char(datetime('now','Format','yyyy-MM-dd HH:mm:ss')), ...
    'Endpoint','https://api.stlouisfed.org/fred/series/observations', ...
    'Series',{series},'RequestedFrom',char(string(options.StartDate,'yyyy-MM-dd')), ...
    'RequestedTo',char(string(options.EndDate,'yyyy-MM-dd')),'Rows',height(combined), ...
    'Frequency','Daily','Units','Percent per annum; original FRED quotes');
handle=fopen(fullfile(staging,'provenance.json'),'w'); assert(handle>=0,'Cannot save the FRED provenance.');
fprintf(handle,'%s',jsonencode(metadata)); fclose(handle);
[~,suffix]=fileparts(staging);
suffix=suffix(max(1,end-7):end);
folder=fullfile(options.CacheRoot,char(datetime('now','Format','yyyyMMdd-HHmmss'))+"-"+string(suffix));
[ok,message]=movefile(staging,folder); assert(ok,message);
end

function response=fetchSeries(series,first,last,key)
response=webread('https://api.stlouisfed.org/fred/series/observations', ...
    'series_id',series,'api_key',key,'file_type','json','frequency','d','units','lin', ...
    'observation_start',char(string(first,'yyyy-MM-dd')), ...
    'observation_end',char(string(last,'yyyy-MM-dd')),'limit',100000, ...
    weboptions('ContentType','json','Timeout',35));
end

function key=localKey(root)
key=getenv('FRED_API_KEY');
file=fullfile(root,'.env.local');
if isempty(key) && isfile(file)
    lines=splitlines(fileread(file));
    match=regexp(lines,'^\s*FRED_API_KEY\s*=\s*["'']?([A-Za-z0-9]{32})["'']?\s*$','tokens','once');
    found=find(~cellfun(@isempty,match),1);
    if ~isempty(found), key=match{found}{1}; end
end
end

function removeStaging(folder)
if isfolder(folder), rmdir(folder,'s'); end
end

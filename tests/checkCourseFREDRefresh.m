function checkCourseFREDRefresh
% Exercise the API contract and atomic snapshots without a real key or network.
root=fileparts(fileparts(mfilename('fullpath'))); addpath(genpath(fullfile(root,'atelier')));
scratch=tempname; mkdir(scratch); cleanup=onCleanup(@() rmdir(scratch,'s'));
options=struct('StartDate',datetime(2026,1,1),'EndDate',datetime(2026,4,1), ...
    'ApiKey','0123456789abcdef0123456789abcdef','CacheRoot',scratch,'FetchFcn',@fixture);
original=courseInputFingerprint(fullfile(root,'data','raw'),'FRED daily');
folder=refreshCourseFREDData(fullfile(root,'data','raw'),options);
T=readtable(fullfile(folder,'us_treasury_yields.csv'));
assert(height(T)>20 && width(T)==12 && ismember('DGS1MO',T.Properties.VariableNames));
provenance=fileread(fullfile(folder,'provenance.json'));
assert(~contains(provenance,{options.ApiKey,'api_key','FRED_API_KEY'}));
metadata=jsondecode(provenance); assert(numel(metadata.Series)==11 && metadata.Rows==height(T));
assert(isequal(original,courseInputFingerprint(fullfile(root,'data','raw'),'FRED daily')));
before=dir(fullfile(scratch,'*')); options.FetchFcn=@broken;
failed=false;
try
    refreshCourseFREDData(fullfile(root,'data','raw'),options);
catch err
    failed=true; assert(~contains(err.message,options.ApiKey));
    assert(strcmp(err.identifier,'ircr:FREDRequestFailed'));
end
assert(failed && numel(dir(fullfile(scratch,'*')))==numel(before));
fprintf('PASS: FRED response contract, immutable snapshot, all series, key redaction and failure preservation (fixture, no live request)\n');
end

function response=fixture(series,first,last,key)
assert(numel(key)==32 && startsWith(series,'DGS'));
dates=(first:caldays(1):last)'; dates=dates(ismember(weekday(dates),2:6));
observations=struct('date',cellstr(string(dates,'yyyy-MM-dd')),'value',repmat({'4.25'},numel(dates),1));
observations(1).value='.';
response=struct('observations',observations,'count',numel(dates));
end

function response=broken(~,~,~,key)
error('A fake request URL contains api_key=%s',key);
response=[]; %#ok<UNRCH>
end

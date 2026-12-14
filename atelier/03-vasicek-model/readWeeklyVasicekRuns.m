function runs = readWeeklyVasicekRuns(outputDir)
% Rebuild the list from saved folders; no shared index can overwrite another run.
files=dir(fullfile(outputDir,'*','summary.csv')); runs=table();
for k=1:numel(files)
    file=fullfile(files(k).folder,files(k).name);
    options=detectImportOptions(file,'TextType','string');
    dates={'From','To','PricingFrom','PricingTo'};
    options=setvartype(options,[{'RunID','Label','SavedAt','Sampling','Objective','Maturities_years'},dates],'string');
    if ismember('LambdaMode',options.VariableNames), options=setvartype(options,'LambdaMode','string'); end
    if ismember('PricingEstimator',options.VariableNames), options=setvartype(options,'PricingEstimator','string'); end
    for name={'Source','RateEstimator','RateWindowMode'}
        if ismember(name{1},options.VariableNames), options=setvartype(options,name{1},'string'); end
    end
    item=readtable(file,options);
    % Step 1-only runs have no pricing dates. Do not ask the CSV reader to
    % guess a date format from columns that contain only missing values.
    for name=dates
        values=item.(name{1}); present=~ismissing(values) & strlength(values)>0 & values~="NaT";
        parsed=NaT(height(item),1);
        parsed(present)=datetime(values(present),'InputFormat','yyyy-MM-dd');
        item.(name{1})=parsed;
    end
    % Keep runs saved before rolling lambda was added usable in the same list.
    if ~ismember('LambdaMode',item.Properties.VariableNames)
        item.LambdaMode=repmat("Full sample",height(item),1);
        item.LambdaMode(~logical(item.PricingComplete))="Not fitted";
        item.WindowWeeks=nan(height(item),1); item.LatestLambda=item.Lambda;
    end
    if ~ismember('SampleMean_pct',item.Properties.VariableNames)
        item.SampleMean_pct=nan(height(item),1);
    end
    for name={'RateRMSE_bp','RateRMSEWindowWeeks'}
        if ~ismember(name{1},item.Properties.VariableNames), item.(name{1})=nan(height(item),1); end
    end
    if ~ismember('PricingEstimator',item.Properties.VariableNames)
        item.PricingEstimator=repmat("Not recorded",height(item),1);
    end
    for name={'RateTrainingWeeks','ForecastRMSEWindowWeeks','ForecastWeeks','ForecastRMSE_bp','LastRateForecastRMSE_bp','UnstableRateWindows'}
        if ~ismember(name{1},item.Properties.VariableNames), item.(name{1})=nan(height(item),1); end
    end
    for name={'Source','RateEstimator'}
        if ~ismember(name{1},item.Properties.VariableNames), item.(name{1})=repmat("Not recorded",height(item),1); end
    end
    for name={'RawPersistence','PersistenceCapped','RbarSE_pp','ThetaSE_weekly','SigmaSE_bp'}
        if ~ismember(name{1},item.Properties.VariableNames), item.(name{1})=nan(height(item),1); end
    end
    if ~ismember('RateWindowMode',item.Properties.VariableNames)
        item.RateWindowMode=repmat("Rolling",height(item),1);
        item.RateWindowMode(isnan(item.RateTrainingWeeks))="Not recorded";
    end
    runs=[runs;item]; %#ok<AGROW>
end
if ~isempty(runs), runs=sortrows(runs,'RunID','descend'); end
end

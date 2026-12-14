function runDir = saveWeeklyVasicekRun(model,outputDir,runLabel)
% Each save gets a new folder. Source days and file hashes make the fit traceable.
if nargin<3 || strlength(strtrim(string(runLabel)))==0, runLabel="Untitled run"; end
if ~isfolder(outputDir), mkdir(outputDir); end
created=datetime('now','TimeZone','Europe/Zurich');
stamp=string(created,'yyyyMMdd-HHmmss-SSS');
[~,suffix]=fileparts(tempname(outputDir));
runID=stamp+"-"+string(suffix);
runDir=fullfile(outputDir,runID);
staging=tempname(outputDir); mkdir(staging);
cleanup=onCleanup(@() removeStaging(staging));
s=model.Settings;
lambda=NaN; rmse=NaN; pricingStart=NaT; pricingEnd=NaT; pricingWeeks=0;
maturities=""; objective="Not fitted";
if model.PricingComplete
    lambda=model.lambda; rmse=model.YieldRMSE;
    pricingStart=model.PricingDates(1); pricingEnd=model.PricingDates(end);
    pricingWeeks=numel(model.PricingDates); maturities=strjoin(string(model.Maturities),',');
    objective=string(s.Objective);
end
summary=table(runID,string(runLabel),string(created,'yyyy-MM-dd HH:mm:ss.SSS Z'), ...
    model.Dates(1),model.Dates(end),numel(model.Residual),string(s.Sampling), ...
    100*model.rbar,100*model.theta,1e4*model.sigma,model.HalfLifeYears, ...
    model.PricingComplete,objective,maturities,pricingStart,pricingEnd,pricingWeeks,lambda,rmse, ...
    'VariableNames',{'RunID','Label','SavedAt','From','To','Pairs','Sampling','LongRun_pct', ...
    'GapClosed_pct_week','Shock_bp_week','HalfLife_years','PricingComplete','Objective', ...
    'Maturities_years','PricingFrom','PricingTo','PricingWeeks','Lambda','YieldRMSE_bp'});
summary.LambdaMode="Not fitted"; summary.WindowWeeks=NaN; summary.LatestLambda=NaN;
if model.PricingComplete
    summary.LambdaMode="Full sample"; summary.LatestLambda=model.AppliedLambda(end);
    if model.Settings.RollingLambda
        summary.LambdaMode="Rolling"; summary.WindowWeeks=model.Settings.WindowWeeks;
    end
end
summary.SampleMean_pct=100*model.SampleMean;
summary.RateRMSE_bp=model.RateRMSE;
summary.RateRMSEWindowWeeks=s.RateRMSEWindowWeeks;
summary.PricingEstimator="Not fitted";
if model.PricingComplete, summary.PricingEstimator=string(model.EstimatorMethod); end
summary.RateTrainingWeeks=s.RateTrainingWeeks;
summary.RateWindowMode=string(model.RateForecast.Mode);
summary.ForecastRMSEWindowWeeks=s.ForecastRMSEWindowWeeks;
summary.ForecastWeeks=model.RateForecast.ScoredWeeks;
summary.ForecastRMSE_bp=model.RateForecast.RMSE_bp;
summary.LastRateForecastRMSE_bp=model.RateForecast.LastRateRMSE_bp;
summary.UnstableRateWindows=model.RateForecast.UnstableWindows;
summary.Source=string(s.Source); summary.RateEstimator=string(s.RateEstimator);
summary.RawPersistence=model.RawPersistence; summary.PersistenceCapped=model.WasCapped;
summary.RbarSE_pp=100*model.StandardErrors.rbar;
summary.ThetaSE_weekly=model.StandardErrors.theta; summary.SigmaSE_bp=1e4*model.StandardErrors.sigma;
writetable(summary,fullfile(staging,'summary.csv'));
writetable(model.Parameters,fullfile(staging,'parameters.csv'));
writetable(model.SampleAudit,fullfile(staging,'sample_audit.csv'));
writetable(struct2table(s,'AsArray',true),fullfile(staging,'settings.csv'));
weekly=table(model.Dates,model.SourceStartDates,model.SourceDates,cellfun(@numel,model.SourceRows), ...
    model.Rates,'VariableNames',{'Week','FirstSourceDate','LastSourceDate','SourceDays','Rate_decimal'});
writetable(weekly,fullfile(staging,'weekly_rates.csv'));
regression=table(model.PairStart,model.PairDates,model.CurrentRate,model.NextRate,model.Fitted,model.Residual, ...
    'VariableNames',{'FromWeek','ToWeek','CurrentRate_decimal','NextRate_decimal','Fitted_decimal','Residual_decimal'});
writetable(regression,fullfile(staging,'regression.csv'));
writetable(model.RateRMSEHistory,fullfile(staging,'rate_rmse.csv'));
writetable(model.RateForecast.Series,fullfile(staging,'rolling_rate_forecasts.csv'));
writetable(model.RateForecast.RMSEHistory,fullfile(staging,'rate_forecast_rmse.csv'));
sourceWeeks=NaT(0,1); sourceDays=NaT(0,1); sourceRates=zeros(0,1);
for k=1:numel(model.Dates)
    rows=model.SourceRows{k};
    sourceWeeks=[sourceWeeks;repmat(model.Dates(k),numel(rows),1)]; %#ok<AGROW>
    sourceDays=[sourceDays;model.DailyData.Date(rows)]; %#ok<AGROW>
    rates=model.DailyData.DGS1MO(rows)/100;
    if strcmp(s.Source,'FRED daily'), rates=treasuryContinuousYield(rates,1/12); end
    sourceRates=[sourceRates;rates]; %#ok<AGROW>
end
writetable(table(sourceWeeks,sourceDays,sourceRates,'VariableNames',{'Week','SourceDate','Rate_decimal'}), ...
    fullfile(staging,'source_days.csv'));
files="DGS1MO.csv";
if strcmp(s.Source,'FRED daily'), files="us_treasury_yields.csv"; end
if model.PricingComplete
    if ~strcmp(s.Source,'FRED daily'), files=[files;"feds200628.csv"]; end
    writetable(model.Fit,fullfile(staging,'fit_by_maturity.csv'));
    n=numel(model.PricingDates); m=numel(model.Maturities);
    points=table(repmat(model.PricingDates,m,1),repelem(model.Maturities(:),n), ...
        model.ObservedYields(:),model.ModelYields(:),model.ObservedPrices(:),model.ModelPrices(:), ...
        model.YieldErrorsBP(:),repmat(model.AppliedLambda,m,1), ...
        'VariableNames',{'Week','Years','ReferenceYield_decimal','ModelYield_decimal', ...
        'ReferencePrice','ModelPrice','Error_bp','AppliedLambda'});
    points.PricingWeight=model.AppliedPricingWeights(:);
    if isfield(model,'ForwardRates'), points.OneStepForward_decimal=model.ForwardRates(:); end
    writetable(points,fullfile(staging,'pricing_points.csv'));
    writetable(table(model.Maturities(:),model.FullSampleMaturityWeights(:), ...
        'VariableNames',{'Years','FullSampleWeight'}),fullfile(staging,'pricing_maturity_weights.csv'));
    writetable(table(model.LambdaGrid(:),model.LossGrid(:),'VariableNames',{'Lambda','MeanSquaredError'}), ...
        fullfile(staging,'lambda_fit.csv'));
    if model.Settings.RollingLambda
        writetable(model.Rolling,fullfile(staging,'rolling_lambda.csv'));
    end
    writetable(model.TermPremium.Summary,fullfile(staging,'term_premium_summary.csv'));
    writetable(model.TermPremium.Latest,fullfile(staging,'term_premium_latest.csv'));
    writetable(model.TermPremium.History,fullfile(staging,'term_premium_history.csv'));
end
hashes=strings(size(files));
for k=1:numel(files), hashes(k)=fileHash(fullfile(model.DataDir,files(k))); end
writetable(table(files,hashes,'VariableNames',{'File','SHA256'}),fullfile(staging,'inputs.csv'));
save(fullfile(staging,'model.mat'),'model');
% Publish the folder only after all numerical results have been written.
[ok,message]=movefile(staging,runDir); assert(ok,message);
end

function hash=fileHash(path)
% MATLAB on this Mac has no Java runtime. Quote the filename for the shell.
quoted="'"+replace(string(path),"'","'"+char(34)+"'"+char(34)+"'")+"'";
[status,result]=system("/usr/bin/shasum -a 256 < "+quoted);
hash=string(regexp(result,'(?m)^[0-9a-f]{64}(?=\s)','match','once'));
assert(status==0 && strlength(hash)==64,'Cannot calculate the input file fingerprint.');
end

function removeStaging(path)
if isfolder(path), rmdir(path,'s'); end
end

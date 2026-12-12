function folder = saveCourseComparison(comparison,outputDir)
% Keep the exact settings, source days, model coefficients and pricing results.
if ~isfolder(outputDir), mkdir(outputDir); end
[~,name]=fileparts(tempname(outputDir));
name=name(max(1,end-7):end);
destination=fullfile(outputDir,char(datetime('now','Format','yyyyMMdd-HHmmss'))+"-"+string(name));
folder=tempname(outputDir);
mkdir(folder);
cleanup=onCleanup(@() removeStaging(folder));
s=comparison.Settings;
settings=table(string(s.Source),s.StartDate,s.EndDate,string(s.RateEstimator), ...
    string(s.RiskSelection),s.RollingLambda,s.WindowWeeks,comparison.Data.Delta, ...
    comparison.Dates(1),comparison.Dates(end),numel(comparison.Dates), ...
    'VariableNames',{'Source','RequestedFrom','RequestedTo','Estimator','RiskSelection', ...
    'RollingLambda','WindowWeeks','Delta_years','EvaluatedFrom','EvaluatedTo','EvaluatedWeeks'});
writetable(settings,fullfile(folder,'settings.csv'));
writetable(comparison.Summary,fullfile(folder,'model_comparison.csv'));
writetable(comparison.Data.SourceDates,fullfile(folder,'source_dates.csv'));
writetable(comparison.InputFiles,fullfile(folder,'inputs.csv'));
states=array2table(comparison.Data.States,'VariableNames',comparison.Data.StateNames);
states=addvars(states,comparison.Data.Dates,'Before',1,'NewVariableNames','Week');
writetable(states,fullfile(folder,'states.csv'));
writematrix(comparison.Data.PCA.Loadings,fullfile(folder,'weekly_pca_loadings.csv'));
writematrix(comparison.PCA.Loadings,fullfile(folder,'main_pca_loadings.csv'));
for k=1:numel(comparison.Models)
    model=comparison.Models(k); prefix=string(model.Key); fit=model.Fit;
    writetable(fit.FitTable,fullfile(folder,prefix+"_fit.csv"));
    writematrix(model.Dynamics.A,fullfile(folder,prefix+"_A.csv"));
    writematrix(model.Dynamics.B,fullfile(folder,prefix+"_B.csv"));
    if k==1, covariance=model.Dynamics.sigma^2; else, covariance=model.Dynamics.Omega; end
    writematrix(covariance,fullfile(folder,prefix+"_covariance.csv"));
    risk=array2table(fit.AppliedLambda,'VariableNames',cellstr(compose('Lambda%d',1:k)));
    risk=addvars(risk,fit.Dates,'Before',1,'NewVariableNames','Week');
    writetable(risk,fullfile(folder,prefix+"_risk_prices.csv"));
    long=table(repelem(fit.Dates,numel(fit.Maturities)),repmat(fit.Maturities',numel(fit.Dates),1), ...
        reshape(fit.ObservedYields',[],1),reshape(fit.ModelYields',[],1), ...
        reshape(fit.ExactRateYields',[],1),reshape(fit.TermPremium',[],1), ...
        'VariableNames',{'Week','Years','Observed_decimal','Model_decimal','RateComponent_decimal','Premium_decimal'});
    writetable(long,fullfile(folder,prefix+"_yields.csv"));
end
save(fullfile(folder,'comparison.mat'),'comparison');
[ok,message]=movefile(folder,destination); assert(ok,message);
folder=destination;
end

function removeStaging(folder)
if isfolder(folder), rmdir(folder,'s'); end
end

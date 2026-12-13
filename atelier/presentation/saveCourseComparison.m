function folder = saveCourseComparison(comparison,outputDir)
% Keep the exact settings, source days, model coefficients and pricing results.
comparison.Settings=courseComparisonSettings(comparison.Settings);
for k=1:numel(comparison.Models)
    if ~isfield(comparison.Models(k).Fit,'StatePriceMatrix')
        m=comparison.Models(k);
        comparison.Models(k).Fit=completeNFactorPricing(m.Dynamics.A,m.Dynamics.B,comparison.Data.States(:,1:k),m.Fit);
    end
end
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
settings.RiskPriceModel=string(s.RiskPriceModel);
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
    writematrix(fit.StatePriceMatrix,fullfile(folder,prefix+"_state_price_matrix.csv"));
    intercepts=[table(fit.Dates,'VariableNames',{'Week'}),array2table(fit.AppliedLambda0, ...
        'VariableNames',cellstr(compose('Lambda0_%d',1:k)))];
    writetable(intercepts,fullfile(folder,prefix+"_risk_intercepts.csv"));
    long=table(repelem(fit.Dates,numel(fit.Maturities)),repmat(fit.Maturities',numel(fit.Dates),1), ...
        reshape(fit.ObservedYields',[],1),reshape(fit.ModelYields',[],1), ...
        reshape(fit.ExactRateYields',[],1),reshape(fit.TermPremium',[],1), ...
        'VariableNames',{'Week','Years','Observed_decimal','Model_decimal','RateComponent_decimal','Premium_decimal'});
    writetable(long,fullfile(folder,prefix+"_yields.csv"));
    long.ModelPrice=reshape(fit.BondPrices',[],1);
    long.OneStepForward_decimal=reshape(fit.ForwardRates',[],1);
    long.RateConstant_decimal=repmat(fit.RateConstant',numel(fit.Dates),1);
    long.PremiumConstant_decimal=reshape(fit.PremiumConstant',[],1);
    for state=1:k
        values=fit.RateByState(:,:,state); long.("RateState"+state+"_decimal")=reshape(values',[],1);
        values=fit.PremiumByState(:,:,state); long.("PremiumState"+state+"_decimal")=reshape(values',[],1);
    end
    writetable(long,fullfile(folder,prefix+"_decomposition_and_forwards.csv"));
end
save(fullfile(folder,'comparison.mat'),'comparison');
[ok,message]=movefile(folder,destination); assert(ok,message);
folder=destination;
end

function removeStaging(folder)
if isfolder(folder), rmdir(folder,'s'); end
end

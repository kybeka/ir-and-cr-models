function folder = saveNFactorEstimation(model,outputDir)
% Keep the PCA basis, aligned dates and both versions of the VAR together.
if ~isfolder(outputDir), mkdir(outputDir); end
stamp=string(datetime('now','TimeZone','Europe/Zurich'),'yyyyMMdd-HHmmss-SSS');
[~,suffix]=fileparts(tempname(outputDir)); folder=fullfile(outputDir,"var-"+stamp+"-"+string(suffix)); mkdir(folder);
data=model.Data; fit=model.VAR; names=data.StateNames;
writetable(struct2table(model.Settings,'AsArray',true),fullfile(folder,'settings.csv'));
writetable(data.SampleAudit,fullfile(folder,'sample_summary.csv'));
writetable(data.SourceDates,fullfile(folder,'source_dates.csv'));
states=[table(data.Dates,'VariableNames',{'Period'}),array2table(data.States,'VariableNames',names)];
writetable(states,fullfile(folder,'states_annual_decimals.csv'));
p=data.PCA;
writetable(array2table(p.Levels,'VariableNames',matlab.lang.makeValidName(p.Labels)),fullfile(folder,'pca_yields_percent.csv'));
writetable(array2table(p.Loadings,'RowNames',p.Labels),fullfile(folder,'pca_loadings.csv'),'WriteRowNames',true);
writetable(table(string(p.Labels(:)),p.Mean(:),'VariableNames',{'Maturity','Mean_pct'}),fullfile(folder,'pca_mean.csv'));
writetable(table((1:numel(p.Explained))',p.Explained,p.Cumulative, ...
    'VariableNames',{'PC','ExplainedShare','CumulativeShare'}),fullfile(folder,'pca_variance.csv'));
writetable(fit.Transition.EigenvalueChanges,fullfile(folder,'eigenvalues_original_applied.csv'));
for version={'Original','Applied'}
    tag=lower(version{1}); f=fit.(version{1});
    writetable(table(string(names(:)),f.A,f.Sigma,f.RMSE, ...
        'VariableNames',{'State','Intercept_decimal','ShockStd_decimal','SampleRMSE_decimal'}),fullfile(folder,[tag,'_parameters.csv']));
    for field={'B','Omega','OmegaDF'}
        matrix=array2table(f.(field{1}),'VariableNames',names,'RowNames',names);
        writetable(matrix,fullfile(folder,[tag,'_',field{1},'.csv']),'WriteRowNames',true);
    end
    pairs=[table(fit.PairStart,fit.PairDates,'VariableNames',{'FromPeriod','ToPeriod'}), ...
        array2table([fit.Current,fit.Next,f.Fitted,f.Residual],'VariableNames', ...
        [strcat('Current_',names),strcat('Next_',names),strcat('Fitted_',names),strcat('Residual_',names)])];
    writetable(pairs,fullfile(folder,[tag,'_sample_fit.csv']));
end
summary=table(fit.N,fit.DegreesOfFreedom,fit.SkippedPairs,fit.Original.Diagnostics.SpectralRadius, ...
    fit.Applied.Diagnostics.SpectralRadius,fit.Transition.ChangedCount,fit.AdjustmentNote,fit.OmegaDFNote, ...
    'VariableNames',{'LagPairs','DegreesOfFreedom','SkippedPairs','OriginalRadius','AppliedRadius','CappedRoots','Adjustment','CovarianceDFNote'});
writetable(summary,fullfile(folder,'fit_summary.csv'));
if isfield(model,'PricingSelection')
    writetable(model.PricingSelection,fullfile(folder,'risk_price_selection.csv'));
end
if isfield(model,'StatePriceSelection')
    writetable(model.StatePriceSelection,fullfile(folder,'state_price_selection.csv'));
    writetable(table(string(model.PricingRiskPriceModel),'VariableNames',{'RiskPriceModel'}),fullfile(folder,'risk_price_model.csv'));
end
if isfield(model,'Pricing') && ~isempty(model.Pricing)
    pricing=model.Pricing; risk=pricing.Selection; risk.Value=pricing.MeanLambda;
    risk.LatestValue=pricing.LatestLambda; risk.FullSampleReference=pricing.FullSampleLambda;
    writetable(risk,fullfile(folder,'risk_prices.csv'));
    writematrix(pricing.StatePriceMatrix,fullfile(folder,'state_price_matrix.csv'));
    if isfield(pricing,'StateSelection'), writetable(pricing.StateSelection,fullfile(folder,'state_price_selection.csv')); end
    lambdaHistory=[table(pricing.Dates,'VariableNames',{'Period'}),array2table(pricing.AppliedLambda, ...
        'VariableNames',cellstr(compose('Lambda%d',1:numel(pricing.Lambda))))];
    writetable(lambdaHistory,fullfile(folder,'risk_prices_over_time.csv'));
    writetable(pricing.FitTable,fullfile(folder,'pricing_fit.csv'));
    writetable(array2table(pricing.Sigma,'VariableNames',names,'RowNames',names), ...
        fullfile(folder,'pricing_shock_loadings.csv'),'WriteRowNames',true);
    suffixes=cellstr(compose('%gY',pricing.Maturities));
    yieldNames=matlab.lang.makeValidName([strcat('Observed_',suffixes),strcat('Model_',suffixes), ...
        strcat('RateComponent_',suffixes),strcat('PremiumBP_',suffixes),strcat('FitGapBP_',suffixes)]);
    curves=[table(pricing.Dates,'VariableNames',{'Period'}),array2table( ...
        [pricing.ObservedYields,pricing.ModelYields,pricing.ExactRateYields, ...
        1e4*pricing.TermPremium,1e4*pricing.ObservedModelGap],'VariableNames',yieldNames)];
    writetable(curves,fullfile(folder,'pricing_yields.csv'));
    forwards=[table(pricing.Dates,'VariableNames',{'Period'}),array2table(pricing.ForwardRates, ...
        'VariableNames',matlab.lang.makeValidName(strcat('Forward_',suffixes)))];
    writetable(forwards,fullfile(folder,'one_step_forward_rates.csv'));
    decomposition=table(repelem(pricing.Dates,numel(pricing.Maturities)), ...
        repmat(pricing.Maturities',numel(pricing.Dates),1), ...
        repmat(pricing.RateConstant',numel(pricing.Dates),1),reshape(pricing.PremiumConstant',[],1), ...
        'VariableNames',{'Period','Years','RateConstant_decimal','PremiumConstant_decimal'});
    for state=1:numel(names)
        values=pricing.RateByState(:,:,state); decomposition.("RateState"+state+"_decimal")=reshape(values',[],1);
        values=pricing.PremiumByState(:,:,state); decomposition.("PremiumState"+state+"_decimal")=reshape(values',[],1);
    end
    writetable(decomposition,fullfile(folder,'factor_decomposition.csv'));
    pricingSummary=table(pricing.YieldRMSE,sum(pricing.FreeMask),pricing.DesignCondition, ...
        pricing.Specification,pricing.ShockConvention,'VariableNames', ...
        {'YieldRMSE_bp','FreeLambdas','DesignCondition','Specification','ShockConvention'});
    pricingSummary.RollingLambda=pricing.RollingLambda; pricingSummary.WindowSteps=pricing.WindowWeeks;
    writetable(pricingSummary,fullfile(folder,'pricing_summary.csv'));
end
save(fullfile(folder,'model.mat'),'model');
end

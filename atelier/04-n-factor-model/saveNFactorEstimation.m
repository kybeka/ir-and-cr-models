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
save(fullfile(folder,'model.mat'),'model');
end

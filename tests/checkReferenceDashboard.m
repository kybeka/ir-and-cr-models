function checkReferenceDashboard(previewDir)
% Exercise the comparison settings through the full course dashboard.
if nargin<1, previewDir=''; end
root=fileparts(fileparts(mfilename('fullpath'))); addpath(genpath(fullfile(root,'atelier')));
scratch=tempname; mkdir(scratch); remove=onCleanup(@() rmdir(scratch,'s'));
ui=CourseDashboard(fullfile(root,'data','raw'),scratch); closeUI=onCleanup(@() delete(ui.Figure));
ui.ShowWorkspace();
v=ui.Vasicek; n=ui.NFactor;
assert(strcmp(ui.PCA.Source.Value,'FRED daily') && strcmp(ui.PCA.ModelHost.UserData.Frequency,'Daily'));
assert(strcmp(v.DataSource.Value,'FRED daily') && v.ModelHost.UserData.PricingComplete,v.Status.Text);
assert(isequal(v.ModelHost.UserData.Maturities,[.25 .5 1 2 3 5 7 10]));
v.Premium.Maturity.Value='0.25Y'; feval(v.Premium.Maturity.ValueChangedFcn,v.Premium.Maturity,[]);
assert(~isempty(v.Premium.Values.Data));
v.CalculationStage.Value='Pricing'; feval(v.CalculationStage.ValueChangedFcn,v.CalculationStage,[]);
v.CalculationMaturity.Value='0.25Y'; feval(v.CalculationMaturity.ValueChangedFcn,v.CalculationMaturity,[]);
assert(~isempty(v.CalculationTab.UserData));
v.RateEstimator.Value='Anchored OLS'; feval(v.RateEstimator.ValueChangedFcn,v.RateEstimator,[]); v.Estimate([],[]);
assert(~v.ModelHost.UserData.PricingComplete && v.ModelHost.UserData.rbar==v.ModelHost.UserData.SampleMean);
v.FitPricing([],[]); assert(v.ModelHost.UserData.PricingComplete,v.Status.Text);
v.Save([],[]); assert(~contains(v.Status.Text,'did not finish'),v.Status.Text);
folder=getappdata(v.ModelHost,'LastSavedRun'); inputs=readtable(fullfile(folder,'inputs.csv'),'TextType','string');
assert(height(inputs)==1 && inputs.File=="us_treasury_yields.csv");
runs=readWeeklyVasicekRuns(fullfile(scratch,'vasicek-dashboard','runs'));
assert(runs.Source=="FRED daily" && runs.RateEstimator=="Anchored OLS");
assert(~contains(v.CompareNote.Text,'Could not read'),v.CompareNote.Text);
ui.Tabs.SelectedTab=ui.VasicekTab; v.Tabs.SelectedTab=v.EstimationTab; capture('reference-vasicek-estimation.png');
assert(strcmp(n.Source.Value,'FRED daily')); n.Run([],[]);
physical=n.ModelHost.UserData; assert(~isempty(physical),n.Status.Text);
assert(physical.VAR.ReferenceCalculation && physical.VAR.CovarianceDenominator==physical.VAR.N-1);
n.Pricing.Fit([],[]); fitted=n.Pricing.ModelHost.UserData;
assert(~isempty(fitted),n.Pricing.Status.Text); assert(abs(fitted.YieldRMSE-38.5777522108)<1e-6);
n.Pricing.RollingLambda.Value=true;
feval(n.Pricing.RollingLambda.ValueChangedFcn,n.Pricing.RollingLambda,[]);
assert(isempty(n.Pricing.ModelHost.UserData) && isequaln(n.ModelHost.UserData.VAR,physical.VAR));
n.Pricing.RiskChecks{1}.Value=true;
feval(n.Pricing.RiskChecks{1}.ValueChangedFcn,n.Pricing.RiskChecks{1},[]); n.Pricing.Fit([],[]);
rolling=n.Pricing.ModelHost.UserData;
assert(~isempty(rolling),n.Pricing.Status.Text); assert(abs(rolling.YieldRMSE-12.64601897)<1e-6);
assert(rolling.RollingLambda && numel(rolling.Dates)==1310 && ~isempty(n.PremiumTab.UserData));
assert(contains(n.Pricing.ProfileAxes.Title.String,'Rolling lambdas'));
assert(max(abs(n.PremiumTable.Data(:,4)-1e4*mean(rolling.TermPremium,1)'))<1e-10);
ui.Tabs.SelectedTab=ui.NFactorTab; n.Tabs.SelectedTab=n.PricingTab; capture('reference-n-factor-rolling.png');
n.Save([],[]); assert(~contains(n.Status.Text,'did not finish'),n.Status.Text);
folder=getappdata(n.ModelHost,'LastSavedRun'); history=readtable(fullfile(folder,'risk_prices_over_time.csv'));
assert(height(history)==1310 && max(abs(history.Lambda2-rolling.AppliedLambda(:,2)))<1e-10);
n.Estimator.Value='Anchored OLS'; feval(n.Estimator.ValueChangedFcn,n.Estimator,[]); n.Run([],[]);
assert(~isempty(n.ModelHost.UserData),n.Status.Text);
assert(norm(n.ModelHost.UserData.VAR.LongRunMean-mean(n.ModelHost.UserData.Data.States,1)')<1e-10);
assert(isempty(n.Pricing.ModelHost.UserData));
fprintf('PASS: full comparison dashboard, daily PCA, fractional maturities, anchored estimation, independent pricing, rolling lambdas, premium and saved calculations\n');

    function capture(name)
        if isempty(previewDir), return; end
        if ~isfolder(previewDir), mkdir(previewDir); end
        drawnow; pause(.5); drawnow; exportapp(ui.Figure,fullfile(previewDir,name));
    end
end

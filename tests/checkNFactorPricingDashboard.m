function checkNFactorPricingDashboard(previewDir)
% Use the full course window, then change the risk-price choices independently.
if nargin<1, previewDir=''; end
root=fileparts(fileparts(mfilename('fullpath'))); addpath(fullfile(root,'atelier'));
scratch=tempname; mkdir(scratch); removeScratch=onCleanup(@() rmdir(scratch,'s'));
ui=CourseDashboard(fullfile(root,'data','raw'),scratch); closeUI=onCleanup(@() delete(ui.Figure));
useOriginalModelSetup(ui);
assert(isempty(ui.NFactor.ModelHost.UserData) && isempty(ui.NFactor.Pricing.ModelHost.UserData));
assert(~ui.NFactor.Pricing.RiskChecks{1}.Value && ui.NFactor.Pricing.RiskChecks{2}.Value);
beforePCA=ui.PCATab.UserData; beforeVasicek=ui.VasicekTab.UserData;
ui.NFactor.Run([],[]); physical=ui.NFactor.ModelHost.UserData;
assert(~isempty(physical),ui.NFactor.Status.Text);
assert(strcmp(ui.NFactor.Pricing.RiskChecks{2}.Enable,'on'));
assert(strcmp(ui.NFactor.Pricing.FixedInputs{1}.Enable,'on') && ui.NFactor.Pricing.FixedInputs{1}.Value==0);
assert(strcmp(ui.NFactor.Pricing.FixedInputs{2}.Enable,'off'));
ui.NFactor.Pricing.Fit([],[]); level=ui.NFactor.Pricing.ModelHost.UserData;
assert(~isempty(level),ui.NFactor.Pricing.Status.Text);
assert(isequal(level.FreeMask,[false;true]) && level.Lambda(1)==0 && isfinite(level.Lambda(2)));
assert(level.DesignRank==1 && isequal(level.ProfileIndices,2));
assert(isequaln(ui.NFactor.ModelHost.UserData.VAR,physical.VAR),'Pricing changed the VAR estimates.');
assert(isequaln(beforePCA,ui.PCATab.UserData) && isequaln(beforeVasicek,ui.VasicekTab.UserData));
assert(~isempty(ui.NFactor.PremiumTab.UserData) && ~isempty(ui.NFactor.VolatilityTab.UserData));
assert(max(abs(ui.NFactor.PremiumTable.Data(:,4)-1e4*mean(level.TermPremium,1)'))<1e-10);
assert(max(abs(ui.NFactor.Pricing.Parameters.Data{1,1}))==0);
ui.Tabs.SelectedTab=ui.NFactorTab; ui.NFactor.Tabs.SelectedTab=ui.NFactor.PricingTab;
capture('n-factor-pricing-level-only.png');
ui.NFactor.Tabs.SelectedTab=ui.NFactor.PremiumTab; capture('n-factor-premium.png');
ui.NFactor.Tabs.SelectedTab=ui.NFactor.VolatilityTab; capture('n-factor-volatility.png');
ui.NFactor.Tabs.SelectedTab=ui.NFactor.PricingTab;
ui.NFactor.Pricing.RiskChecks{1}.Value=true;
feval(ui.NFactor.Pricing.RiskChecks{1}.ValueChangedFcn,ui.NFactor.Pricing.RiskChecks{1},[]);
assert(isempty(ui.NFactor.Pricing.ModelHost.UserData) && isempty(ui.NFactor.ModelHost.UserData.Pricing));
assert(isempty(ui.NFactor.PremiumTab.UserData) && isempty(ui.NFactor.VolatilityTab.UserData));
assert(isequaln(ui.NFactor.ModelHost.UserData.VAR,physical.VAR));
ui.NFactor.Save([],[]); configFolder=getappdata(ui.NFactor.ModelHost,'LastSavedRun');
selection=readtable(fullfile(configFolder,'risk_price_selection.csv'));
assert(all(selection.Estimated) && ~isfile(fullfile(configFolder,'risk_prices.csv')));
ui.NFactor.Pricing.Fit([],[]); both=ui.NFactor.Pricing.ModelHost.UserData;
assert(~isempty(both),ui.NFactor.Pricing.Status.Text);
assert(all(both.FreeMask) && both.Loss<=level.Loss+1e-14 && both.DesignRank==2);
assert(numel(ui.NFactor.Pricing.ProfileChoice.Items)==2);
ui.NFactor.Pricing.ProfileChoice.Value=2;
feval(ui.NFactor.Pricing.ProfileChoice.ValueChangedFcn,ui.NFactor.Pricing.ProfileChoice,[]);
assert(contains(ui.NFactor.Pricing.ProfileAxes.XLabel.String,'lambda_2'));
capture('n-factor-pricing-both.png');
feval(ui.NFactor.Pricing.SaveButton.ButtonPushedFcn,ui.NFactor.Pricing.SaveButton,[]);
folder=getappdata(ui.NFactor.ModelHost,'LastSavedRun');
saved=load(fullfile(folder,'model.mat')); assert(isequaln(saved.model,ui.NFactor.ModelHost.UserData));
prices=readtable(fullfile(folder,'risk_prices.csv'));
assert(all(prices.Estimated) && max(abs(prices.Value-both.Lambda))<1e-10);
assert(isfile(fullfile(folder,'pricing_shock_loadings.csv')) && isfile(fullfile(folder,'pricing_yields.csv')));
curves=readtable(fullfile(folder,'pricing_yields.csv'));
assert(height(curves)==numel(both.Dates) && width(curves)==1+5*numel(both.Maturities));
ui.NFactor.Pricing.RiskChecks{1}.Value=false; ui.NFactor.Pricing.RiskChecks{2}.Value=false;
feval(ui.NFactor.Pricing.RiskChecks{2}.ValueChangedFcn,ui.NFactor.Pricing.RiskChecks{2},[]);
ui.NFactor.Pricing.Fit([],[]); zero=ui.NFactor.Pricing.ModelHost.UserData;
assert(all(zero.Lambda==0) && all(abs(zero.TermPremium)<1e-12,'all'));
assert(strcmp(ui.NFactor.Pricing.ProfileChoice.Enable,'off'));
ui.NFactor.Pricing.RiskChecks{2}.Value=true;
feval(ui.NFactor.Pricing.RiskChecks{2}.ValueChangedFcn,ui.NFactor.Pricing.RiskChecks{2},[]);
ui.NFactor.Pricing.FixedInputs{1}.Value=.02;
feval(ui.NFactor.Pricing.FixedInputs{1}.ValueChangedFcn,ui.NFactor.Pricing.FixedInputs{1},[]);
assert(isempty(ui.NFactor.ModelHost.UserData.Pricing));
assert(ui.NFactor.ModelHost.UserData.PricingSelection.FixedValue(1)==.02);
assert(contains(ui.NFactor.Pricing.VectorFormula.Text,'0.02'));
ui.NFactor.Pricing.Fit([],[]); fixed=ui.NFactor.Pricing.ModelHost.UserData;
assert(~isempty(fixed),ui.NFactor.Pricing.Status.Text);
assert(fixed.Lambda(1)==.02 && isequal(fixed.FreeMask,[false;true]));
assert(isequaln(ui.NFactor.ModelHost.UserData.VAR,physical.VAR),'Changing a risk coefficient changed VAR estimation.');
feval(ui.NFactor.Pricing.SaveButton.ButtonPushedFcn,ui.NFactor.Pricing.SaveButton,[]);
fixedFolder=getappdata(ui.NFactor.ModelHost,'LastSavedRun');
fixedSettings=readtable(fullfile(fixedFolder,'risk_price_selection.csv'));
fixedPrices=readtable(fullfile(fixedFolder,'risk_prices.csv'));
assert(fixedSettings.FixedValue(1)==.02 && ~fixedSettings.Estimated(1) && fixedPrices.Value(1)==.02);
ui.NFactor.Pricing.RiskChecks{2}.Value=false;
feval(ui.NFactor.Pricing.RiskChecks{2}.ValueChangedFcn,ui.NFactor.Pricing.RiskChecks{2},[]);
ui.NFactor.Pricing.Fit([],[]); entered=ui.NFactor.Pricing.ModelHost.UserData;
assert(isequal(entered.Lambda,[.02;0]) && entered.Method=="Fixed risk prices");
ui.NFactor.Pricing.RiskChecks{2}.Value=true;
feval(ui.NFactor.Pricing.RiskChecks{2}.ValueChangedFcn,ui.NFactor.Pricing.RiskChecks{2},[]);
ui.NFactor.Components.Value=3; feval(ui.NFactor.Components.ValueChangedFcn,ui.NFactor.Components,[]);
ui.NFactor.Run([],[]); ui.NFactor.Pricing.Fit([],[]); expanded=ui.NFactor.Pricing.ModelHost.UserData;
assert(~isempty(expanded),ui.NFactor.Pricing.Status.Text);
assert(isequal(expanded.FreeMask,[false;true;false;false]) && expanded.Lambda(1)==.02 && all(expanded.Lambda([3 4])==0));
assert(contains(ui.NFactor.Pricing.RiskChecks{3}.Text,'PC2'));
ui.NFactor.CapEigenvalues.Value=false;
feval(ui.NFactor.CapEigenvalues.ValueChangedFcn,ui.NFactor.CapEigenvalues,[]);
assert(isempty(ui.NFactor.Pricing.ModelHost.UserData) && isempty(ui.NFactor.VolatilityTab.UserData));
assert(isempty(ui.NFactor.PremiumTab.UserData));
assert(isequal(ui.NFactor.ModelHost.UserData.PricingSelection.Estimated,[false;true;false;false]));
assert(ui.NFactor.ModelHost.UserData.PricingSelection.FixedValue(1)==.02 && ui.NFactor.Pricing.FixedInputs{1}.Value==.02);
fprintf('PASS: full dashboard wiring, level-only default, checkbox masks, independent VAR, joint/zero fits, factor expansion, premium/volatility, stale clearing and saved pricing\n');
fprintf('Default lambda2 %.8g | RMSE %.4f bp; both lambdas [%.8g %.8g] | RMSE %.4f bp\n', ...
    level.Lambda(2),level.YieldRMSE,both.Lambda(1),both.Lambda(2),both.YieldRMSE);

    function capture(name)
        if isempty(previewDir), return; end
        if ~isfolder(previewDir), mkdir(previewDir); end
        figure(ui.Figure); drawnow; pause(1); drawnow; exportapp(ui.Figure,fullfile(previewDir,name));
    end
end

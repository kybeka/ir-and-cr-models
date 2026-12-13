function checkNFactorHandoutDashboard(previewDir)
% The native controls expose (10)-(12), forwards and the section 3.3 totals.
if nargin<1, previewDir=''; end
root=fileparts(fileparts(mfilename('fullpath'))); addpath(genpath(fullfile(root,'atelier')));
scratch=tempname; mkdir(scratch); removeScratch=onCleanup(@() rmdir(scratch,'s'));
ui=CourseDashboard(fullfile(root,'data','raw'),scratch); closeUI=onCleanup(@() delete(ui.Figure));
ui.ShowWorkspace(); ui.Tabs.SelectedTab=ui.NFactorTab;
ui.NFactor.Components.Value=2; ui.NFactor.Run([],[]); before=ui.NFactor.ModelHost.UserData.VAR;
p=ui.NFactor.Pricing; p.RiskPriceModel.Value='State dependent';
feval(p.RiskPriceModel.ValueChangedFcn,p.RiskPriceModel,[]);
assert(strcmp(p.StatePriceTable.Visible,'on') && contains(p.VectorFormula.Text,'Lambda'));
p.Fit([],[]); f=p.ModelHost.UserData; assert(~isempty(f),p.Status.Text);
assert(f.StateDependent && isequal(f.StateFreeMask,[false;true;false]) && f.StatePriceOptimization.Converged);
assert(isequaln(before,ui.NFactor.ModelHost.UserData.VAR));
assert(size(p.Parameters.Data,2)==3 && any(abs(f.PremiumByState(:))>1e-8));
p.CurveChoice.Value='One-step forward rates'; feval(p.CurveChoice.ValueChangedFcn,p.CurveChoice,[]);
line=findobj(p.CurveAxes,'Type','line'); assert(max(abs(line.YData-100*mean(f.ForwardRates,1)))<1e-10);
ui.NFactor.PremiumDate.Value=numel(f.Dates); feval(ui.NFactor.PremiumDate.ValueChangedFcn,ui.NFactor.PremiumDate,[]);
table=ui.NFactor.PremiumComponentsTable.Data; j=ui.NFactor.PremiumMaturity.Value;
assert(abs(table{end,2}-1e4*f.ExactRateYields(end,j))<1e-9 && abs(table{end,3}-1e4*f.TermPremium(end,j))<1e-9);
assert(abs(table{end,4}-1e4*f.ModelYields(end,j))<1e-9);
ui.NFactor.Save([],[]); folder=getappdata(ui.NFactor.ModelHost,'LastSavedRun');
assert(isfile(fullfile(folder,'state_price_matrix.csv')) && isfile(fullfile(folder,'factor_decomposition.csv')));
saved=readmatrix(fullfile(folder,'state_price_matrix.csv')); assert(norm(saved-f.StatePriceMatrix)<1e-10);
if ~isempty(previewDir)
    if ~isfolder(previewDir), mkdir(previewDir); end
    ui.NFactor.Tabs.SelectedTab=ui.NFactor.PricingTab; drawnow; exportapp(ui.Figure,fullfile(previewDir,'state-pricing.png'));
    ui.NFactor.Tabs.SelectedTab=ui.NFactor.PremiumTab; ui.NFactor.PremiumViews.SelectedTab=ui.NFactor.PremiumComponentsTab;
    drawnow; exportapp(ui.Figure,fullfile(previewDir,'state-components.png'));
end
ui.Presentation.Apply(struct('RiskPriceModel','State dependent'));
r=ui.Presentation.Report(); assert(strcmp(r.settings.riskPriceModel,'State dependent') && r.models(3).stateDependent);
folder=ui.Presentation.Save(); ui.Presentation.Open(folder);
assert(ui.Presentation.Report().models(3).stateDependent);
p.RiskChecks{2}.Value=false; feval(p.RiskChecks{2}.ValueChangedFcn,p.RiskChecks{2},[]); p.Fit([],[]);
assert(~isempty(p.ModelHost.UserData),p.Status.Text);
assert(~any(p.ModelHost.UserData.FreeMask) && p.ModelHost.UserData.StateDependent);
assert(~isempty(findobj(p.ProfileAxes,'Type','line')),'A slope-only fit should still show market prices of risk.');
p.RiskChecks{2}.Value=true; feval(p.RiskChecks{2}.ValueChangedFcn,p.RiskChecks{2},[]);
p.RiskPriceModel.Value='Constant'; feval(p.RiskPriceModel.ValueChangedFcn,p.RiskPriceModel,[]); p.Fit([],[]);
assert(~p.ModelHost.UserData.StateDependent && isempty(find(p.ModelHost.UserData.PremiumByState,1)));
fprintf('PASS: state-price GUI choices, preserved physical fit, forward chart, date-specific factor totals and saved/reopened state-dependent runs\n');
end

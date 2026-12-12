function checkWeeklyVasicekPremiumDashboard
% Check vector lambdas independently, then exercise the third project stage.
root=fileparts(fileparts(mfilename('fullpath'))); modelDir=fullfile(root,'atelier','03-vasicek-model');
addpath(modelDir); pathCleanup=onCleanup(@() rmpath(modelDir));
r=[.01;.03;.06]; theta=.04; rbar=.03; sigma=.002; lambda=[-.1;0;.08]; Delta=1/52; n=[1 52 520];
p=weeklyVasicekDecomposition(r,theta,rbar,sigma,lambda,Delta,n);
for k=1:numel(r)
    % Directly rebuild the bond recursion at each lambda, rather than using
    % the affine shortcut used by the vector decomposition.
    [A,B]=weeklyVasicekCoefficients(theta,rbar,sigma,lambda(k),Delta,max(n));
    direct=-(A(n+1)+B(n+1)*r(k))./(n*Delta);
    assert(max(abs(direct-p.modelYield(k,:)))<1e-12);
end
assert(all(p.exactPremium(1,2:end)>0) && all(p.exactPremium(3,2:end)<0));
assert(max(abs(p.exactPremium(2,:)))<1e-12 && all(p.approxPremium(2,:)<=1e-12));
assert(max(abs(p.exactPremium(:,1)))<1e-12);
assert(max(abs(p.modelYield-p.exactRate-p.exactPremium),[],'all')<1e-12);
assert(max(abs(p.modelYield-p.averageRate-p.approxPremium),[],'all')<1e-12);
% The physical expected-rate component cannot change when lambda changes.
zero=weeklyVasicekDecomposition(r,theta,rbar,sigma,0,Delta,n);
assert(max(abs(p.exactRate-zero.exactRate),[],'all')<1e-12);
assert(max(abs(p.averageRate-zero.averageRate),[],'all')<1e-12);

output=fullfile(root,'results','generated','vasicek-dashboard','premium-checks');
if ~isfolder(output), mkdir(output); end
ui=WeeklyVasicekDashboard(fullfile(root,'data','raw'),output);
figCleanup=onCleanup(@() delete(ui.Figure));
useOriginalModelSetup(ui);
assert(isequal({ui.Tabs.Children.Title},{'Calculations','Estimation','Pricing','Term premium','Saved runs'}));
assert(ui.Tabs.SelectedTab==ui.CalculationTab);
% Exercise the constant-lambda case explicitly; the window opens in rolling mode.
ui.RollingLambda.Value=false; feval(ui.RollingLambda.ValueChangedFcn,ui.RollingLambda,[]);
ui.FitPricing([],[]);
m=ui.Figure.UserData; p=m.TermPremium;
assert(max(abs(p.identityError),[],'all')<1e-12);
assert(max(abs(p.approxIdentityError),[],'all')<1e-12);
assert(max(abs(p.referenceGap+m.YieldErrorsBP/1e4),[],'all')<1e-12);
assert(max(max(p.exactPremium)-min(p.exactPremium))<1e-12);
assert(height(p.History)==numel(m.ModelYields));
assert(max(abs(p.Summary.ExactPremium_bp-1e4*mean(p.exactPremium,1)'))<1e-10);
differentReference=m; differentReference.ObservedYields=m.ModelYields-0.001;
differentParts=decomposeWeeklyVasicek(differentReference);
assert(max(abs(differentParts.exactPremium-p.exactPremium),[],'all')<1e-12);
assert(max(abs(differentParts.referenceGap+0.001),[],'all')<1e-12);
assert(abs(ui.PremiumTab.UserData.IdentityError)<1e-12);

ui.Premium.Maturity.Value='5Y'; feval(ui.Premium.Maturity.ValueChangedFcn,ui.Premium.Maturity,[]);
ui.Premium.Week.Value=ui.Premium.Week.Items{1}; feval(ui.Premium.Week.ValueChangedFcn,ui.Premium.Week,[]);
assert(abs(ui.PremiumTab.UserData.Premium-p.exactPremium(1,5))<1e-12);
ui.Premium.Definition.Value='Yield minus average expected rate';
feval(ui.Premium.Definition.ValueChangedFcn,ui.Premium.Definition,[]);
assert(abs(ui.PremiumTab.UserData.Premium-p.approxPremium(1,5))<1e-12);
assert(abs(ui.PremiumTab.UserData.ReferenceGap-p.referenceGap(1,5))<1e-12);
ui.Premium.Explain([],[]);
assert(ui.Tabs.SelectedTab==ui.CalculationTab && strcmp(ui.CalculationStage.Value,'Term premium'));
assert(abs(ui.CalculationTab.UserData.Numbers.ExactPremium-p.exactPremium(1,5))<1e-12);
exportapp(ui.Figure,fullfile(output,'calculation.png'));
ui.Premium.View.Value='Sample average'; feval(ui.Premium.View.ValueChangedFcn,ui.Premium.View,[]);
assert(abs(ui.PremiumTab.UserData.Premium-mean(p.approxPremium(:,5)))<1e-12);
assert(strcmp(ui.Premium.Week.Enable,'off'));
ui.Tabs.SelectedTab=ui.PremiumTab; drawnow; exportapp(ui.Figure,fullfile(output,'single.png'));

% A new fit must update every component, not reuse the single-lambda premium.
ui.RollingLambda.Value=true; ui.WindowWeeks.Value=52;
feval(ui.RollingLambda.ValueChangedFcn,ui.RollingLambda,[]);
assert(isempty(ui.PremiumTab.UserData),'A stale premium remained visible.');
ui.FitPricing([],[]); z=ui.Figure.UserData;
assert(z.PricingComplete,ui.Status.Text);
assert(numel(z.PricingDates)==numel(m.PricingDates)-51);
assert(max(z.TermPremium.exactPremium(:,end))-min(z.TermPremium.exactPremium(:,end))>1e-5);
assert(max(abs(z.TermPremium.identityError),[],'all')<1e-12);
assert(height(z.TermPremium.History)==numel(z.ModelYields));
ui.Premium.Definition.Value='Exact (handout)'; ui.Premium.View.Value='One week';
feval(ui.Premium.View.ValueChangedFcn,ui.Premium.View,[]);
ui.Premium.Maturity.Value='10Y'; feval(ui.Premium.Maturity.ValueChangedFcn,ui.Premium.Maturity,[]);
assert(abs(ui.PremiumTab.UserData.Premium-z.TermPremium.exactPremium(end,end))<1e-12);
ui.Premium.Explain([],[]);
assert(abs(ui.CalculationTab.UserData.Numbers.ExactPremium-z.TermPremium.exactPremium(end,end))<1e-12);
assert(abs(ui.CalculationTab.UserData.Numbers.ReferenceGap-z.TermPremium.referenceGap(end,end))<1e-12);
ui.RunName.Value='Rolling term premium - 52 weeks'; ui.Save([],[]);
assert(~contains(ui.Status.Text,'Save did not finish'),ui.Status.Text);
run=getappdata(ui.Figure,'LastSavedRun');
for file={'term_premium_summary.csv','term_premium_latest.csv','term_premium_history.csv','term_premium_view.csv','term-premium.png'}
    assert(isfile(fullfile(run,file{1})),['Missing term-premium output: ',file{1}]);
end
saved=readtable(fullfile(run,'term_premium_history.csv'));
assert(max(abs(saved.ExactPremium_decimal-z.TermPremium.exactPremium(:)))<1e-12);
assert(max(abs(saved.GSWMinusModel_decimal-z.TermPremium.referenceGap(:)))<1e-12);
ui.Tabs.SelectedTab=ui.PremiumTab; drawnow; exportapp(ui.Figure,fullfile(output,'rolling.png'));
ui.From.Value=datetime(2010,1,1); feval(ui.From.ValueChangedFcn,ui.From,[]);
assert(isempty(ui.PremiumTab.UserData) && strcmp(ui.Premium.Definition.Enable,'off'));
fprintf('PASS: vector lambda decomposition, tab order, definitions, time views, formula link, rolling refresh, exports and stale inputs\n');
end

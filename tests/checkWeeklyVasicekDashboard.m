function checkWeeklyVasicekDashboard
% Exercise both stages, missing data, real UI controls, and saved comparisons.
root=fileparts(fileparts(mfilename('fullpath')));
modelDir=fullfile(root,'atelier','03-vasicek-model');
addpath(modelDir); pathCleanup=onCleanup(@() rmpath(modelDir));
dataDir=fullfile(root,'data','raw');
output=fullfile(root,'results','generated','vasicek-dashboard','checks');
if ~isfolder(output), mkdir(output); end
scratch=tempname; mkdir(scratch); scratchCleanup=onCleanup(@() rmdir(scratch,'s'));
settings=struct('StartDate',datetime(2001,7,31),'EndDate',datetime(2026,11,6), ...
    'Sampling','Friday values','Objective','Price errors','Maturities',1:10);
m=fitWeeklyVasicekDashboard(dataDir,settings);
baselineFile=fullfile(root,'results','generated','vasicek-weekly-pricing','pricing_parameters.csv');
if ~isfile(baselineFile)
    evalin('base',['run(''',strrep(fullfile(modelDir,'WeeklyBondPricing.m'),'''',''''''),''');']);
    close all;
end
baseline=readtable(baselineFile);
assert(abs(m.theta-baseline.theta)<1e-10 && abs(m.rbar-baseline.rbar)<1e-10);
assert(abs(m.sigma-baseline.sigma)<1e-12 && abs(m.lambda-baseline.lambda)<1e-7);
assert(all(weekday(m.Dates)==6) && all(days(diff(m.Dates))==7));
assert(all(abs(exp(-m.ModelYields.*m.Maturities)-m.ModelPrices)<1e-12,'all'));
assert(max(abs(m.YieldErrorsBP-1e4*(m.ModelYields-m.ObservedYields)),[],'all')<1e-12);
assert(max(abs(m.Fit.RMSE_bp-sqrt(mean(m.YieldErrorsBP.^2,1))'))<1e-10);

% Short rates alone are sufficient for step 1 and for saving its results.
copyfile(fullfile(dataDir,'DGS1MO.csv'),fullfile(scratch,'DGS1MO.csv'));
e=estimateWeeklyVasicek(scratch,settings);
assert(~e.PricingComplete && e.theta==m.theta && e.rbar==m.rbar && e.sigma==m.sigma);
shortUI=WeeklyVasicekDashboard(scratch,fullfile(scratch,'runs'));
shortCleanup=onCleanup(@() delete(shortUI.Figure));
assert(~shortUI.Figure.UserData.PricingComplete);
assert(isempty(shortUI.PremiumTab.UserData),'A premium was shown without pricing data.');
assert(contains(shortUI.Status.Text,'Step 1 is ready'));
shortUI.Save([],[]); assert(~contains(shortUI.Status.Text,'Save did not finish'),shortUI.Status.Text);
step1Folder=getappdata(shortUI.Figure,'LastSavedRun');
assert(isfile(fullfile(step1Folder,'regression.csv')));
assert(~isfile(fullfile(step1Folder,'fit_by_maturity.csv')));
step1Runs=readWeeklyVasicekRuns(fullfile(scratch,'runs'));
assert(height(step1Runs)==1 && ~step1Runs.PricingComplete && isnan(step1Runs.YieldRMSE_bp));
assert(step1Runs.From==e.Dates(1) && step1Runs.To==e.Dates(end));
clear shortCleanup;

% Recover a known lambda from generated yields instead of trusting an old fit.
knownLambda=-0.04; synthetic=settings; synthetic.Maturities=[1 2 5]; synthetic.Objective='Yield errors';
tau=synthetic.Maturities; [A,B]=weeklyVasicekCoefficients(e.theta,e.rbar,e.sigma,knownLambda,e.Delta,52*max(tau));
Date=e.DailyData.Date; dailyRate=e.DailyData.DGS1MO/100;
yield=-(A(52*tau+1)+dailyRate*B(52*tau+1))./tau*100;
G=array2table(yield,'VariableNames',cellstr(compose('SVENY%02d',tau))); G=addvars(G,Date,'Before',1);
writetable(G,fullfile(scratch,'feds200628.csv'));
recovered=priceWeeklyVasicek(scratch,e,synthetic);
assert(abs(recovered.lambda-knownLambda)<1e-10 && recovered.YieldRMSE<1e-8);
% A missing GSW week is excluded from pricing, not from the rate estimates.
missingDay=e.SourceDates(10); G(G.Date==missingDay,:)=[]; writetable(G,fullfile(scratch,'feds200628.csv'));
matched=priceWeeklyVasicek(scratch,e,synthetic);
assert(matched.DroppedPricingWeeks==1 && matched.theta==e.theta);
% A missing short-rate week must not turn a two-week gap into a one-week pair.
T=e.DailyData; week=dateshift(T.Date,'start','week')+caldays(5);
T(week==e.Dates(20),:)=[]; writetable(T,fullfile(scratch,'DGS1MO.csv'));
gapped=estimateWeeklyVasicek(scratch,settings);
assert(gapped.SkippedPairs==1 && all(days(gapped.PairDates-gapped.PairStart)==7));

ui=WeeklyVasicekDashboard(dataDir,output);
figCleanup=onCleanup(@() delete(ui.Figure)); useOriginalModelSetup(ui); y=ui.Figure.UserData;
assert(y.PricingComplete && strcmp(y.Settings.Objective,'Yield errors'));
assert(y.YieldRMSE<=m.YieldRMSE+1e-8);
assert(y.Settings.RollingLambda && y.Settings.WindowWeeks==10);
assert(ui.WindowWeeks.Limits(1)==10);
assert(strcmp(ui.LambdaTabs.SelectedTab.Title,'Lambda over time'));
assert(ui.HistoryTabs.SelectedTab==ui.YieldHistoryTab && strcmp(ui.HistoryChoice.Value,'10Y'));
assert(contains(ui.YieldRMSESummary.Text,sprintf('%.1f bp',y.Fit.RMSE_bp(y.Fit.Years==10))));
assert(ui.CalculationTab.UserData.Numbers.PredictedRate==y.Fitted(end));
ui.CalculationStage.Value='Pricing'; feval(ui.CalculationStage.ValueChangedFcn,ui.CalculationStage,[]);
assert(abs(ui.CalculationTab.UserData.Numbers.Price-y.ModelPrices(end,end))<1e-12);
ui.CalculationStep.Value=1; ui.DrawCalculation([],[]);
assert(ui.CalculationTab.UserData.Numbers.RecursionA==0);
ui.CalculationStep.Value=520; ui.DrawCalculation([],[]);
ui.Tabs.SelectedTab=ui.CalculationTab; drawnow;
exportapp(ui.Figure,fullfile(output,'calculation-pricing.png'));
assert(strcmp(ui.ReadableParameters.Data{1,2},'1.85%'));
assert(strcmp(ui.ReadableParameters.Data{3,2},'13.51 bp'));
ui.HistoryChoice.Value='2Y'; feval(ui.HistoryChoice.ValueChangedFcn,ui.HistoryChoice,[]);
line=findobj(ui.ErrorAxes,'Type','line');
assert(any(arrayfun(@(p) isequal(p.YData(:),y.YieldErrorsBP(:,2)),line)));
ui.CurveView.Value='One week'; feval(ui.CurveView.ValueChangedFcn,ui.CurveView,[]);
ui.CurveWeek.Value=ui.CurveWeek.Items{1}; feval(ui.CurveWeek.ValueChangedFcn,ui.CurveWeek,[]);
lines=findobj(ui.CurveAxes,'Type','line');
assert(any(arrayfun(@(p) max(abs(p.YData(:)-100*y.ObservedYields(1,:)'))<1e-12,lines)));
ui.CurveView.Value='Average over sample'; feval(ui.CurveView.ValueChangedFcn,ui.CurveView,[]);
ui.RunName.Value='Friday values'; ui.Save([],[]); assert(~contains(ui.Status.Text,'Save did not finish'),ui.Status.Text);
first=getappdata(ui.Figure,'LastSavedRun');
assert(isfile(fullfile(first,'estimation.png')) && isfile(fullfile(first,'pricing.png')));
audit=readtable(fullfile(first,'sample_audit.csv'));
assert(audit.MaturityMonths==1 && abs(audit.SampleMean_pct-100*y.SampleMean)<1e-10);
hashes=readtable(fullfile(first,'inputs.csv'),'TextType','string');
assert(hashes.SHA256(1)=="ce1f9aa3ce5b81e97cfffc28491d783c93e524820ace597c07d9b72590ed9e8b");
points=readtable(fullfile(first,'pricing_points.csv'));
assert(height(points)==numel(y.ModelYields) && max(abs(points.Error_bp-y.YieldErrorsBP(:)))<1e-8);

% Pricing controls leave step 1 usable, and step 1 can be rerun without pricing.
ui.Objective.Value='Price errors'; feval(ui.Objective.ValueChangedFcn,ui.Objective,[]);
assert(~ui.Figure.UserData.PricingComplete && ui.Figure.UserData.theta==y.theta);
ui.FitPricing([],[]); assert(abs(ui.Figure.UserData.lambda-m.lambda)<1e-7);
ui.Sampling.Value='Weekly averages'; feval(ui.Sampling.ValueChangedFcn,ui.Sampling,[]);
assert(contains(ui.Status.Text,'changed'));
ui.Estimate([],[]); assert(~ui.Figure.UserData.PricingComplete);
z0=ui.Figure.UserData; assert(abs(z0.theta-y.theta)>1e-8);
ui.Objective.Value='Yield errors'; ui.FitPricing([],[]); z=ui.Figure.UserData;
assert(z.PricingComplete && z.theta==z0.theta);
% Verify that weekly-average reference yields use the same source days.
fullG=readtable(fullfile(dataDir,'feds200628.csv'),'NumHeaderLines',9,'TreatAsMissing',{'NA',''});
fullG.Date=datetime(fullG.Date); k=find(z.PricingMask,1); source=z.SourceRows{k};
[found,row]=ismember(z.DailyData.Date(source),fullG.Date); assert(all(found));
assert(max(abs(z.ObservedYields(1,:)-mean(fullG{row,cellstr(compose('SVENY%02d',z.Maturities))}/100,1)))<1e-12);
ui.RunName.Value='Weekly averages'; ui.Save([],[]); second=getappdata(ui.Figure,'LastSavedRun');
assert(~strcmp(first,second) && isfile(fullfile(first,'pricing_points.csv')));
runs=readWeeklyVasicekRuns(output); assert(height(runs)>=2);
assert(~any(isnat(runs.From)) && ~any(isnat(runs.To)));
assert(~isempty(ui.RunsTable.Data) && numel(ui.CompareA.ItemsData)>=2);
% Refreshing from disk must work without the models that created these runs.
ui.RefreshRuns([],[]); assert(~contains(ui.Status.Text,'Save did not finish'));
assert(~contains(ui.CompareNote.Text,'Could not read'));
ui.Tabs.SelectedTab=ui.ComparisonTab; drawnow;
assert(strcmp(ui.Tabs.SelectedTab.Title,'Saved runs'));
exportapp(ui.Figure,fullfile(output,'comparison.png'));

% Rolling controls affect pricing only. The displayed formula uses that week's lambda.
ui.RollingLambda.Value=true; ui.WindowWeeks.Value=52;
feval(ui.RollingLambda.ValueChangedFcn,ui.RollingLambda,[]);
assert(strcmp(ui.WindowWeeks.Enable,'on'));
ui.FitPricing([],[]); rolling=ui.Figure.UserData;
assert(rolling.PricingComplete && rolling.Settings.RollingLambda,ui.Status.Text);
assert(rolling.theta==z.theta && rolling.sigma==z.sigma && rolling.rbar==z.rbar);
assert(numel(rolling.PricingDates)==numel(rolling.CalibrationDates)-51);
meanLine=findobj(ui.LambdaTimeAxes,'Type','constantline');
assert(isscalar(meanLine) && abs(meanLine.Value-mean(rolling.Rolling.Lambda,'omitnan'))<1e-12);
assert(strcmp(meanLine.LineStyle,'--') && strcmp(meanLine.Label,'Rolling mean'));
assert(abs(meanLine.Value-rolling.lambda)>1e-6,'The rolling mean was replaced by the full-sample fit.');
assert(abs(ui.CalculationTab.UserData.Numbers.Yield-rolling.ModelYields(end,end))<1e-12);
ui.LambdaChoice.Value=ui.LambdaChoice.Items{2}; feval(ui.LambdaChoice.ValueChangedFcn,ui.LambdaChoice,[]);
minimum=findobj(ui.LambdaFitAxes,'Type','line','Marker','o');
assert(abs(minimum.XData-rolling.AppliedLambda(1))<1e-10);
ui.RunName.Value='Rolling lambda - 52 weeks'; ui.Save([],[]);
assert(~contains(ui.Status.Text,'Save did not finish'),ui.Status.Text);
saved=getappdata(ui.Figure,'LastSavedRun');
assert(isfile(fullfile(saved,'rolling_lambda.csv')) && isfile(fullfile(saved,'calculation.png')));
runs=readWeeklyVasicekRuns(output);
assert(any(runs.LambdaMode=="Rolling" & runs.WindowWeeks==52));
% An impossible window must leave the rate estimates available.
ui.WindowWeeks.Value=5200; ui.FitPricing([],[]);
assert(~ui.Figure.UserData.PricingComplete && ui.Figure.UserData.theta==z.theta);
ui.RollingLambda.Value=false; feval(ui.RollingLambda.ValueChangedFcn,ui.RollingLambda,[]);
ui.FitPricing([],[]); assert(ui.Figure.UserData.PricingComplete);

ui.From.Value=datetime(2005,1,1); ui.To.Value=datetime(2024,12,31);
ui.Maturities.Value={'2Y','5Y','10Y'}; ui.Refit([],[]); z=ui.Figure.UserData;
assert(z.PricingComplete && isequal(z.Maturities,[2 5 10]));
assert(z.Dates(1)>=ui.From.Value && z.Dates(end)<=ui.To.Value);
ui.From.Value=datetime(2026,1,1); ui.To.Value=datetime(2025,1,1);
ui.Refit([],[]); assert(contains(ui.Status.Text,'Estimate not updated'));
assert(isequaln(ui.Figure.UserData,z));
previous=getappdata(ui.Figure,'LastSavedRun'); ui.Save([],[]);
assert(strcmp(previous,getappdata(ui.Figure,'LastSavedRun')),'Stale results were saved.');
fprintf('PASS: unchanged baseline, independent estimation, known lambda, missing weeks, units, errors, week view, saved runs and stale inputs\n');
end

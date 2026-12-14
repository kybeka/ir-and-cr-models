function ui = WeeklyVasicekDashboard(dataDir,outputDir,parent)
% Three project stages, with worked calculations first and saved runs last.
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
if nargin<1, dataDir=fullfile(root,'data','raw'); end
if nargin<2, outputDir=fullfile(root,'results','generated','vasicek-dashboard','runs'); end
if nargin<3, parent=[]; end
theme=weeklyVasicekTheme;
embedded=~isempty(parent);
if embedded
    assert(isa(parent,'matlab.ui.container.Tab'),'The Vasicek parent must be a tab.');
    fig=ancestor(parent,'figure'); modelHost=parent;
else
    fig=uifigure('Name','Weekly Vasicek | Estimation, Pricing and Term Premium','Position',[60 50 1400 900]);
    modelHost=fig;
end
rootLayout=uigridlayout(modelHost,[4 1]); rootLayout.RowHeight={36,157,32,'1x'};
rootLayout.Padding=[16 12 16 12]; rootLayout.RowSpacing=8; rootLayout.Tag='vasicek-canvas';
header=uigridlayout(rootLayout,[1 2]); header.Padding=[4 0 4 0]; header.ColumnWidth={'1x',360};
uilabel(header,'Text','Weekly Vasicek','FontSize',22,'FontWeight','bold','Tag','vasicek-heading');
uilabel(header,'Text','1-month Treasury rates  /  weekly step 1/52','HorizontalAlignment','right','FontSize',12);
if embedded, rootLayout.RowHeight={0,157,32,'1x'}; header.Visible='off'; end
controls=uigridlayout(rootLayout,[4 8]);
controls.RowHeight={22,30,30,28}; controls.ColumnWidth={145,155,140,140,185,155,140,'1x'};
labelAt(controls,'Pricing data',1,1); labelAt(controls,'Short rate',1,2);
labelAt(controls,'From week',1,3); labelAt(controls,'To week',1,4);
labelAt(controls,'Weekly observation',1,5); labelAt(controls,'Fit lambda to (step 2)',1,6);
dataSource=uidropdown(controls,'Items',{'FRED comparison','GSW zero-coupon'},'ItemsData',{'FRED daily','GSW'}, ...
    'Tooltip','FRED comparison matches the shared reference: quote conversion, N-1 shock variance and a 0.999 persistence cap. GSW keeps the original calculation.');
dataSource.Layout.Row=2; dataSource.Layout.Column=1;
if ~isfile(fullfile(dataDir,'us_treasury_yields.csv')), dataSource.Value='GSW'; end
labelAt(controls,'1 month | DGS1MO',2,2);
from=uidatepicker(controls,'Value',datetime(2001,8,3),'DisplayFormat','dd-MMM-yyyy');
from.Layout.Row=2; from.Layout.Column=3;
to=uidatepicker(controls,'Value',datetime(2026,11,6),'DisplayFormat','dd-MMM-yyyy');
to.Layout.Row=2; to.Layout.Column=4;
sampling=uidropdown(controls,'Items',{'Friday end of period','Weekly averages'}, ...
    'ItemsData',{'Friday values','Weekly averages'},'Value','Friday values','Tooltip', ...
    'Class setting: Weekly, Ending Friday; End of Period. Weekly averages are an optional comparison.');
sampling.Layout.Row=2; sampling.Layout.Column=5;
objective=uidropdown(controls,'Items',{'Yield errors','Price errors'}); objective.Layout.Row=2; objective.Layout.Column=6;
estimateButton=uibutton(controls,'Text','1. Estimate rates','Tag','vasicek-primary','ButtonPushedFcn',@estimateRates);
estimateButton.Layout.Row=2; estimateButton.Layout.Column=7;
saveButton=uibutton(controls,'Text','Save run','ButtonPushedFcn',@saveResults); saveButton.Layout.Row=2; saveButton.Layout.Column=8;
note=uilabel(controls,'Text','Class: 1-month rate, Friday end of period. Step: 1/52 year. 1 bp = 0.01 percentage point.');
note.Layout.Row=3; note.Layout.Column=[1 5];
labelAt(controls,'Run name',3,6);
runName=uieditfield(controls,'text','Value','My experiment'); runName.Layout.Row=3; runName.Layout.Column=[7 8];
labelAt(controls,'Rate estimator',4,1);
rateEstimator=uidropdown(controls,'Items',{'Plain OLS','Anchored OLS'}, ...
    'Tooltip','Anchored OLS fixes rbar to the selected weekly sample mean.');
rateEstimator.Layout.Row=4; rateEstimator.Layout.Column=[2 3];
status=uilabel(rootLayout,'Text','Estimating the weekly rate...','WordWrap','on');
tabs=uitabgroup(rootLayout);
if embedded
    estTab=uitab(tabs,'Title','Estimation'); priceTab=uitab(tabs,'Title','Pricing');
    premiumTab=uitab(tabs,'Title','Term premium'); calcTab=uitab(tabs,'Title','Calculations');
else
    calcTab=uitab(tabs,'Title','Calculations'); estTab=uitab(tabs,'Title','Estimation');
    priceTab=uitab(tabs,'Title','Pricing'); premiumTab=uitab(tabs,'Title','Term premium');
end
compareTab=uitab(tabs,'Title','Saved runs');
premiumUI=weeklyVasicekPremiumPanel(premiumTab,@showPremiumCalculation,theme);

%% Estimation: useful units first, followed by the exact values used in the equations.
estimationLayout=uigridlayout(estTab,[1 1]); estimationLayout.Padding=[0 0 0 0];
estimationViews=uitabgroup(estimationLayout);
sampleFitTab=uitab(estimationViews,'Title','Sample fit');
forecastTab=uitab(estimationViews,'Title','Rolling estimates & forecasts');
forecastUI=weeklyVasicekForecastPanel(forecastTab,@updateRateForecast,theme);
eg=uigridlayout(sampleFitTab,[2 3]); eg.ColumnWidth={350,'1x','1x'}; eg.RowHeight={'1x','1x'};
left=uigridlayout(eg,[5 1]); left.Layout.Row=[1 2]; left.RowHeight={112,180,120,25,'1x'};
equationBlock=uigridlayout(left,[4 1]); equationBlock.RowHeight={20,26,26,20};
equationBlock.Padding=[0 0 0 0]; equationBlock.RowSpacing=4;
uilabel(equationBlock,'Text','Step 1 | Equation (3)','FontSize',14,'Tag','vasicek-heading');
rateFormula=uilabel(equationBlock,'Interpreter','latex','FontSize',17,'Tag','vasicek-formula', ...
    'Text','$r_{t+1}=\theta\bar{r}+(1-\theta)r_t+\sigma\varepsilon_{t+1}$', ...
    'Tooltip','The weekly Vasicek equation. Epsilon is standard normal; the fitted residual e equals sigma times epsilon.');
fittedFormula=uilabel(equationBlock,'Interpreter','latex','FontSize',15,'Tag','vasicek-formula');
sampleDetails=uilabel(equationBlock,'FontSize',12);
readable=uitable(left,'ColumnEditable',false,'ColumnName',{'Estimate','Value','Std. error'}, ...
    'ColumnWidth',{150,82,82},'RowName',{});
estimationNote=uilabel(left,'WordWrap','on','VerticalAlignment','top','Text',sprintf([ ...
    'Sample average: mean of the selected weekly observations. Rbar comes from a / (1-b); they need not match.\n\n', ...
    'Half-life: time to close half the gap toward rbar.\n', ...
    'Sigma: standard deviation of the weekly regression errors.']));
uilabel(left,'Text','Equation values (decimals)');
parameters=uitable(left,'ColumnEditable',false,'ColumnName',{'Name','Weekly','Annual approx.'}, ...
    'ColumnWidth',{60,110,125},'RowName',{},'Tooltip', ...
    'rbar is already an annual rate. Annual theta = weekly theta x 52; annual sigma = weekly sigma x sqrt(52). Pricing uses the weekly values.');
rateAx=uiaxes(eg); rateAx.Layout.Row=1; rateAx.Layout.Column=[2 3];
regAx=uiaxes(eg); regAx.Layout.Row=2; regAx.Layout.Column=2;
errorTabs=uitabgroup(eg); errorTabs.Layout.Row=2; errorTabs.Layout.Column=3;
rmseTab=uitab(errorTabs,'Title','Rate RMSE'); residualTab=uitab(errorTabs,'Title','Weekly errors');
residualGrid=uigridlayout(residualTab,[1 1]); resAx=uiaxes(residualGrid);
rmseGrid=uigridlayout(rmseTab,[4 1]); rmseGrid.RowHeight={28,38,'1x',38};
rmseControls=uigridlayout(rmseGrid,[1 2]); rmseControls.Padding=[0 0 0 0];
uilabel(rmseControls,'Text','Error window (weeks)');
rmseWeeks=uispinner(rmseControls,'Value',52,'Limits',[2 5200],'Step',1,'RoundFractionalValues','on', ...
    'ValueChangedFcn',@updateRateRMSE,'Tooltip','Trailing errors from the fixed sample fit. This does not refit the rate parameters.');
rmseSummary=uilabel(rmseGrid,'WordWrap','on'); rmseAx=uiaxes(rmseGrid);
uilabel(rmseGrid,'WordWrap','on','Text','RMSE = sqrt(mean(error^2)). These are errors within the fitted sample, not forecasts on new data.');

%% Pricing: averages, individual weeks and errors all use the same matched dates.
pg=uigridlayout(priceTab,[3 3]); pg.ColumnWidth={350,'1x','1x'}; pg.RowHeight={32,'1x','1.1x'};
pl=uigridlayout(pg,[6 1]); pl.Layout.Row=[1 3]; pl.RowHeight={55,32,108,'1x',20,64}; pl.RowSpacing=8;
estimatorBar=uigridlayout(pg,[1 3]); estimatorBar.Layout.Row=1; estimatorBar.Layout.Column=[2 3];
estimatorBar.Padding=[0 0 0 0]; estimatorBar.ColumnWidth={'1x',75,230};
estimatorNote=uilabel(estimatorBar,'Text','Step 1 stays OLS.','FontSize',12);
uilabel(estimatorBar,'Text','Estimator','HorizontalAlignment','right');
pricingEstimator=uidropdown(estimatorBar,'Items',{'Plain OLS','Weighted LS (provisional)'}, ...
    'ItemsData',{'Plain LS','Weighted LS'},'Value','Plain LS','Tooltip', ...
    'The second method is our provisional assumption, not confirmed in the handout. WLS weights each maturity by its inverse residual variance within the fitting window.');
rollingControls=uigridlayout(pl,[2 2]); rollingControls.RowHeight={18,27}; rollingControls.Padding=[0 0 0 0]; rollingControls.RowSpacing=3;
rollingCheck=uicheckbox(rollingControls,'Text','Rolling lambda','Value',true,'Tooltip', ...
    'Refit lambda over trailing windows. Theta, rbar and sigma stay fixed at their full-sample step 1 estimates.');
rollingCheck.Layout.Row=2; rollingCheck.Layout.Column=1;
labelAt(rollingControls,'Window length (weeks)',1,2);
windowWeeks=uispinner(rollingControls,'Value',10,'Limits',[10 5200],'Step',1,'RoundFractionalValues','on','Enable','on');
windowWeeks.Layout.Row=2; windowWeeks.Layout.Column=2;
priceButton=uibutton(pl,'Text','2. Fit pricing','Tag','vasicek-primary','ButtonPushedFcn',@fitPricing);
pricingSummary=uilabel(pl,'WordWrap','on','FontSize',13);
fitTable=uitable(pl,'ColumnEditable',false,'ColumnName',{'Year','Data %','Model %','RMSE bp','Bias bp'}, ...
    'ColumnWidth',{40,60,75,70,65},'RowName',{},'Tooltip','One row per fitted maturity. Bias = model minus data. RMSE measures errors across individual weeks.');
uilabel(pl,'Text','Change maturities (Ctrl/Cmd-click)');
matList=uilistbox(pl,'Items',cellstr(compose('%gY',1:30)),'Multiselect','on','Value',cellstr(compose('%gY',1:10)));
if strcmp(dataSource.Value,'FRED daily')
    matList.Items=cellstr(compose('%gY',[.25 .5 1 2 3 5 7 10 20 30]));
    matList.Value=cellstr(compose('%gY',[.25 .5 1 2 3 5 7 10]));
    sampling.Enable='off';
end
curveGrid=uigridlayout(pg,[2 1]); curveGrid.Layout.Row=2; curveGrid.Layout.Column=3;
curveGrid.RowHeight={28,'1x'}; curveGrid.Padding=[0 0 0 0];
viewControls=uigridlayout(curveGrid,[1 2]);
viewControls.Padding=[0 0 0 0];
curveView=uidropdown(viewControls,'Items',{'Average over sample','One week'},'ValueChangedFcn',@drawCurve);
curveWeek=uidropdown(viewControls,'Items',{'No pricing fit'},'Enable','off','ValueChangedFcn',@drawCurve);
lambdaTabs=uitabgroup(pg); lambdaTabs.Layout.Row=2; lambdaTabs.Layout.Column=2;
lambdaTimeTab=uitab(lambdaTabs,'Title','Lambda over time'); lambdaFitTab=uitab(lambdaTabs,'Title','Loss vs lambda');
lambdaGrid=uigridlayout(lambdaFitTab,[2 1]); lambdaGrid.RowHeight={26,'1x'};
lambdaChoice=uidropdown(lambdaGrid,'Items',{'Full-sample reference'},'ValueChangedFcn',@drawLambdaFit);
lossAx=uiaxes(lambdaGrid);
lambdaTimeGrid=uigridlayout(lambdaTimeTab,[1 1]); lambdaTimeAx=uiaxes(lambdaTimeGrid);
curveAx=uiaxes(curveGrid);
historyTabs=uitabgroup(pg); historyTabs.Layout.Row=3; historyTabs.Layout.Column=[2 3];
yieldHistoryTab=uitab(historyTabs,'Title','Yield history'); yieldErrorTab=uitab(historyTabs,'Title','Weekly yield errors');
bottom=uigridlayout(yieldHistoryTab,[2 1]); bottom.RowHeight={28,'1x'};
historyControls=uigridlayout(bottom,[1 3]); historyControls.ColumnWidth={95,90,'1x'}; historyControls.Padding=[0 0 0 0];
uilabel(historyControls,'Text','Bond maturity');
historyChoice=uidropdown(historyControls,'Items',{'10Y'},'ValueChangedFcn',@drawHistory);
yieldRMSE=uilabel(historyControls,'HorizontalAlignment','right','Tag','vasicek-metric','Tooltip', ...
    'RMSE of model minus data yields for this maturity over the displayed pricing dates. This is a fitted-sample error.');
historyAx=uiaxes(bottom);
errorGrid=uigridlayout(yieldErrorTab,[1 1]); errorAx=uiaxes(errorGrid);

%% Calculations: rendered equations beside the actual arithmetic for one example.
calculationLayout=uigridlayout(calcTab,[3 1]); calculationLayout.RowHeight={60,40,'1x'};
calculationControls=uigridlayout(calculationLayout,[2 4]); calculationControls.Padding=[0 0 0 0]; calculationControls.RowHeight={18,28};
calculationControls.ColumnWidth={'1x',210,150,170};
labelAt(calculationControls,'Calculation',1,1); labelAt(calculationControls,'Example week',1,2);
labelAt(calculationControls,'Bond maturity',1,3); labelAt(calculationControls,'Recursion step (weeks)',1,4);
calcStage=uidropdown(calculationControls,'Items',{'Estimation','Pricing','Term premium'},'ValueChangedFcn',@calculationStageChanged);
calcStage.Layout.Row=2; calcStage.Layout.Column=1;
calcWeek=uidropdown(calculationControls,'Items',{'Fit rates first'},'ValueChangedFcn',@drawCalculation);
calcWeek.Layout.Row=2; calcWeek.Layout.Column=2;
calcMaturity=uidropdown(calculationControls,'Items',{'10Y'},'Enable','off','ValueChangedFcn',@drawCalculation);
calcMaturity.Layout.Row=2; calcMaturity.Layout.Column=3;
calcStep=uispinner(calculationControls,'Value',520,'Limits',[1 520],'Step',1,'RoundFractionalValues','on', ...
    'Enable','off','ValueChangedFcn',@drawCalculation); calcStep.Layout.Row=2; calcStep.Layout.Column=4;
calcContext=uilabel(calculationLayout,'WordWrap','on');
blockGrid=uigridlayout(calculationLayout,[2 2]);
blockTitles=gobjects(4,1); blockValues=gobjects(4,1); blockNotes=gobjects(4,1); blockMath=gobjects(4,3);
blockEquationGrids=gobjects(4,1);
for blockIndex=1:4
    panel=uipanel(blockGrid);
    block=uigridlayout(panel,[4 1]); block.RowHeight={22,95,60,'1x'}; block.RowSpacing=5; block.Padding=[8 4 8 4];
    blockTitles(blockIndex)=uilabel(block,'FontSize',14,'FontWeight','bold','Tag','vasicek-heading');
    equations=uigridlayout(block,[3 1]); equations.Padding=[0 0 0 0]; equations.RowSpacing=0;
    blockEquationGrids(blockIndex)=equations;
    for mathIndex=1:3
        blockMath(blockIndex,mathIndex)=uilabel(equations,'Interpreter','latex','FontSize',16,'Tag','vasicek-formula');
    end
    blockValues(blockIndex)=uilabel(block,'WordWrap','on','VerticalAlignment','top','FontSize',13,'Tag','vasicek-value');
    blockNotes(blockIndex)=uilabel(block,'WordWrap','on','VerticalAlignment','top','FontSize',12);
end

%% Saved runs survive closing MATLAB. The table includes the settings behind each result.
cg=uigridlayout(compareTab,[4 1]); cg.RowHeight={45,230,35,'1x'};
compareNote=uilabel(cg,'WordWrap','on','Text', ...
    'Save named runs to keep your experiments. The table compares their settings and estimates. Curve comparisons show each run''s own sample average.');
runsTable=uitable(cg,'ColumnEditable',false,'RowName',{});
choices=uigridlayout(cg,[1 3]); choices.ColumnWidth={'1x','1x',130};
choices.Padding=[0 0 0 0];
compareA=uidropdown(choices,'Items',{'Save a run first'},'Enable','off','ValueChangedFcn',@drawComparison);
compareB=uidropdown(choices,'Items',{'Save a run first'},'Enable','off','ValueChangedFcn',@drawComparison);
uibutton(choices,'Text','Refresh runs','ButtonPushedFcn',@refreshRuns);
compareAx=uiaxes(cg);
model=[]; estimate=[]; dirty=true; savedRuns=table();
rateControls={from,to,sampling,rateEstimator};
for controlIndex=1:numel(rateControls), rateControls{controlIndex}.ValueChangedFcn=@markDirty; end
dataSource.ValueChangedFcn=@dataSourceChanged;
pricingControls={objective,matList,rollingCheck,windowWeeks,pricingEstimator};
for controlIndex=1:numel(pricingControls), pricingControls{controlIndex}.ValueChangedFcn=@markPricingDirty; end
ui=struct('Figure',fig,'ModelHost',modelHost,'Tabs',tabs,'From',from,'To',to,'Sampling',sampling,'Objective',objective, ...
    'DataSource',dataSource,'RateEstimator',rateEstimator, ...
    'EstimationFormula',rateFormula,'EstimationFittedFormula',fittedFormula,'EstimationSampleDetails',sampleDetails, ...
    'Maturities',matList,'HistoryChoice',historyChoice,'CurveView',curveView,'CurveWeek',curveWeek, ...
    'Status',status,'ReadableParameters',readable,'PricingSummary',pricingSummary,'ErrorAxes',errorAx, ...
    'CurveAxes',curveAx,'PricingFitTable',fitTable,'RunName',runName,'RunsTable',runsTable,'CompareA',compareA,'CompareB',compareB,'CompareNote',compareNote, ...
    'EstimationTab',estTab,'PricingTab',priceTab,'PremiumTab',premiumTab,'Premium',premiumUI, ...
    'ComparisonTab',compareTab,'CalculationTab',calcTab,'CalculationStage',calcStage,'CalculationWeek',calcWeek, ...
    'CalculationMaturity',calcMaturity,'CalculationStep',calcStep,'CalculationContext',calcContext, ...
    'RollingLambda',rollingCheck,'WindowWeeks',windowWeeks,'LambdaChoice',lambdaChoice,'LambdaTabs',lambdaTabs, ...
    'LambdaTimeAxes',lambdaTimeAx,'LambdaFitAxes',lossAx,'DrawCalculation',@drawCalculation, ...
    'RateRMSEWindowWeeks',rmseWeeks,'RateRMSEAxes',rmseAx,'RateRMSESummary',rmseSummary, ...
    'RateErrorTabs',errorTabs,'RateRMSETab',rmseTab, ...
    'EstimationViews',estimationViews,'SampleFitTab',sampleFitTab,'ForecastTab',forecastTab,'Forecast',forecastUI, ...
    'HistoryAxes',historyAx,'HistoryTabs',historyTabs,'YieldHistoryTab',yieldHistoryTab,'YieldRMSESummary',yieldRMSE, ...
    'PricingEstimator',pricingEstimator,'EstimatorNote',estimatorNote, ...
    'Estimate',@estimateRates,'FitPricing',@fitPricing,'Refit',@refit,'Save',@saveResults,'RefreshRuns',@refreshRuns);
addStyle(readable,uistyle('FontWeight','bold'),'column',2);
addStyle(readable,uistyle('FontColor',theme.Model),'row',6);
addStyle(fitTable,uistyle('FontColor',theme.Observed),'column',2);
addStyle(fitTable,uistyle('FontColor',theme.Model),'column',3);
weeklyVasicekTheme(fig); refreshRuns([],[]); refit([],[]);

    function settings=readSettings
        updateEstimatorLabels;
        settings=struct('StartDate',from.Value,'EndDate',to.Value,'Sampling',sampling.Value, ...
            'Source',dataSource.Value,'RateEstimator',rateEstimator.Value, ...
            'Objective',objective.Value,'Maturities',cellfun(@(s) sscanf(s,'%f'),matList.Value), ...
            'RollingLambda',rollingCheck.Value,'WindowWeeks',windowWeeks.Value,'RateRMSEWindowWeeks',rmseWeeks.Value, ...
            'RateWindowMode',forecastUI.Mode.Value,'RateTrainingWeeks',forecastUI.TrainingWeeks.Value, ...
            'ForecastRMSEWindowWeeks',forecastUI.ErrorWeeks.Value, ...
            'PricingEstimator',pricingEstimator.Value);
    end

    function dataSourceChanged(~,~)
        if strcmp(dataSource.Value,'FRED daily')
            matList.Items=cellstr(compose('%gY',[.25 .5 1 2 3 5 7 10 20 30]));
            matList.Value=cellstr(compose('%gY',[.25 .5 1 2 3 5 7 10]));
            sampling.Value='Friday values'; sampling.Enable='off';
        else
            matList.Items=cellstr(compose('%gY',1:30));
            matList.Value=cellstr(compose('%gY',1:10)); sampling.Enable='on';
        end
        markDirty([],[]);
    end

    function markDirty(~,~)
        dirty=true; status.Text='Dates or sampling changed. Press 1. Estimate rates, then 2. Fit pricing.';
        calcContext.Text='Inputs changed. Estimate rates again to update these calculations.';
        clearPricing('Dates or sampling changed. Estimate rates and fit pricing again to update these plots.');
        cla(rmseAx); rmseSummary.Text='Inputs changed. Estimate rates again to update RMSE.';
        forecastUI.Clear('Inputs changed. Estimate rates again to update rolling forecasts.');
        saveButton.Enable='off'; priceButton.Enable='off';
    end

    function updateEstimatorLabels
        if strcmp(objective.Value,'Yield errors')
            pricingEstimator.Items={'Plain OLS','Weighted LS (provisional)'};
        else
            pricingEstimator.Items={'Plain nonlinear LS','Weighted NLS (provisional)'};
        end
        if strcmp(pricingEstimator.Value,'Weighted LS')
            estimatorNote.Text='Provisional alternative; RMSE remains unweighted.';
        else
            estimatorNote.Text=['Equal maturity weights. Rate estimator: ',rateEstimator.Value,'.'];
        end
    end

    function markPricingDirty(~,~)
        updateEstimatorLabels;
        if rollingCheck.Value, windowWeeks.Enable='on'; else, windowWeeks.Enable='off'; end
        if isempty(estimate) || dirty, return; end
        model=estimate; model.Settings=readSettings();
        clearPricing('Pricing inputs changed. Press 2. Fit pricing. Step 1 is unchanged.');
        calculationStageChanged([],[]);
        modelHost.UserData=model; status.Text='Step 1 is ready. Pricing inputs changed; fit pricing again or save step 1 only.';
    end

    function refit(~,~)
        estimateRates([],[]);
        if ~dirty, fitPricing([],[]); end
    end

    function estimateRates(~,~)
        dirty=true; estimateButton.Enable='off'; priceButton.Enable='off'; saveButton.Enable='off';
        status.Text='Estimating the weekly rate...'; drawnow;
        try
            candidate=estimateWeeklyVasicek(dataDir,readSettings());
            estimate=candidate; model=candidate;
            fittedFormula.Text=sprintf('$r_{t+1}=%.7f%+.7f r_t+e_{t+1}$',model.a,model.b);
            sampleDetails.Text=sprintf('%d one-week pairs | %d gaps skipped',numel(model.Residual),model.SkippedPairs);
            readable.Data={'Long-run rate (rbar)',sprintf('%.2f%%',100*model.rbar); ...
                'Gap closed / week',sprintf('%.3f%%',100*model.theta); ...
                'Weekly shock size (sigma)',sprintf('%.2f bp',1e4*model.sigma); ...
                'Half-life',sprintf('%.2f years',model.HalfLifeYears); ...
                'Sample average',sprintf('%.4f%%',100*model.SampleMean); ...
                'Fitted next-week RMSE',sprintf('%.2f bp',model.RateRMSE)};
            readable.Data=[readable.Data,{sprintf('%.2f pp',100*model.StandardErrors.rbar); ...
                sprintf('%.3f%%',100*model.StandardErrors.theta);sprintf('%.2f bp',1e4*model.StandardErrors.sigma);'—';'—';'—'}];
            if strcmp(model.EstimationMethod,'Anchored OLS')
                estimationNote.Text=['Anchored OLS fixes rbar to the weekly sample mean. Theta measures movement toward that mean. ', ...
                    'Sigma is the weekly residual standard deviation. Standard errors after a cap are descriptive.'];
            else
                estimationNote.Text=['Plain OLS estimates rbar as a/(1-b); it can differ from the sample mean. ', ...
                    'Sigma is the weekly residual standard deviation. Standard errors after a cap are descriptive.'];
            end
            if model.WasCapped
                sampleDetails.Text=sprintf('%d pairs | b capped: %.5f to %.5f',numel(model.Residual),model.RawPersistence,model.b);
            end
            parameters.Data=[cellstr(model.Parameters.Parameter),cellstr(compose('%.7f',model.Parameters.WeeklyModel)), ...
                cellstr(compose('%.7f',model.Parameters.AnnualEquivalent))];
            cla(rateAx); plot(rateAx,model.Dates,100*model.Rates,'Color',theme.Observed,'LineWidth',1.5);
            yline(rateAx,100*model.rbar,'--','Long-run rate','Color',theme.Reference); grid(rateAx,'on');
            title(rateAx,'1-month Treasury rate, observed weekly'); ylabel(rateAx,'Annual rate (%)');
            cla(regAx); scatter(regAx,100*model.CurrentRate,1e4*(model.NextRate-model.CurrentRate),9,theme.Observed,'filled','MarkerFaceAlpha',.45); hold(regAx,'on');
            xs=linspace(min(model.CurrentRate),max(model.CurrentRate),100);
            plot(regAx,100*xs,1e4*(model.a-model.theta*xs),'Color',theme.Model,'LineWidth',1.8); yline(regAx,0,':','Color',theme.Reference); hold(regAx,'off'); grid(regAx,'on');
            title(regAx,'Weekly change vs starting rate'); xlabel(regAx,'Starting rate (%)'); ylabel(regAx,'Change (bp)');
            cla(resAx); plot(resAx,model.PairDates,1e4*model.Residual,'Color',theme.Model); yline(resAx,0,':','Color',theme.Reference); grid(resAx,'on');
            title(resAx,'Weekly regression errors'); ylabel(resAx,'Error (bp)');
            drawRateRMSE;
            forecastUI.Update(model);
            clearPricing(model.PricingMessage);
            dirty=false; modelHost.UserData=model;
            calculationStageChanged([],[]);
            priceButton.Enable='on'; saveButton.Enable='on';
            status.Text=sprintf('Step 1 ready | %s to %s | %s | %d weekly observations. Pricing is a separate step.', ...
                string(model.Dates(1),'dd-MMM-yyyy'),string(model.Dates(end),'dd-MMM-yyyy'), ...
                model.Settings.Sampling,numel(model.Dates));
        catch err
            status.Text=['Estimate not updated: ',err.message];
        end
        estimateButton.Enable='on'; weeklyVasicekTheme(fig); drawnow;
    end

    function updateRateRMSE(~,~)
        if isempty(estimate) || dirty, return; end
        estimate.Settings.RateRMSEWindowWeeks=rmseWeeks.Value;
        estimate.RateRMSEHistory=weeklyVasicekRMSE(estimate.PairDates,estimate.Residual,rmseWeeks.Value);
        model.Settings.RateRMSEWindowWeeks=rmseWeeks.Value;
        model.RateRMSEHistory=estimate.RateRMSEHistory;
        modelHost.UserData=model; drawRateRMSE;
    end

    function drawRateRMSE
        history=model.RateRMSEHistory; valid=find(~isnan(history.RMSE_bp));
        cla(rmseAx); plot(rmseAx,history.Week,history.RMSE_bp,'Color',theme.Model,'LineWidth',1.6);
        yline(rmseAx,model.RateRMSE,'--','Full sample','LabelHorizontalAlignment','left','Color',theme.Reference);
        grid(rmseAx,'on'); ylabel(rmseAx,'Rate RMSE (bp)');
        title(rmseAx,sprintf('%d-week trailing RMSE | fixed rate model',rmseWeeks.Value));
        if isempty(valid)
            rmseSummary.Text=sprintf('Full sample: %.2f bp. No complete %d-week error window.',model.RateRMSE,rmseWeeks.Value);
        else
            rmseSummary.Text=sprintf('Full sample: %.2f bp | latest complete window: %.2f bp (%s)', ...
                model.RateRMSE,history.RMSE_bp(valid(end)),string(history.Week(valid(end)),'dd-MMM-yyyy'));
        end
        weeklyVasicekTheme(fig);
    end

    function updateRateForecast(~,~)
        if isempty(estimate) || dirty, return; end
        estimate.Settings.RateWindowMode=forecastUI.Mode.Value;
        estimate.Settings.RateTrainingWeeks=forecastUI.TrainingWeeks.Value;
        estimate.Settings.ForecastRMSEWindowWeeks=forecastUI.ErrorWeeks.Value;
        estimate.RateForecast=rollingWeeklyVasicekRates(estimate.Dates,estimate.Rates, ...
            forecastUI.TrainingWeeks.Value,forecastUI.ErrorWeeks.Value,estimate.Settings);
        model.Settings.RateWindowMode=estimate.Settings.RateWindowMode;
        model.Settings.RateTrainingWeeks=estimate.Settings.RateTrainingWeeks;
        model.Settings.ForecastRMSEWindowWeeks=estimate.Settings.ForecastRMSEWindowWeeks;
        model.RateForecast=estimate.RateForecast;
        modelHost.UserData=model; forecastUI.Update(model);
    end

    function clearPricing(message)
        pricingSummary.Text=message; fitTable.Data={};
        yieldRMSE.Text='Fit pricing to show yield RMSE';
        premiumUI.Clear(message);
        for ax={lossAx,lambdaTimeAx,curveAx,historyAx,errorAx}, cla(ax{1}); title(ax{1},'Fit pricing to show results'); end
        curveWeek.Items={'No pricing fit'}; curveWeek.Enable='off'; historyChoice.Enable='off';
    end

    function fitPricing(~,~)
        if isempty(estimate) || dirty, status.Text='Estimate rates with the current dates and sampling first.'; return; end
        priceButton.Enable='off'; saveButton.Enable='off'; status.Text='Fitting pricing with the step 1 estimates held fixed...'; drawnow;
        try
            candidate=priceWeeklyVasicek(dataDir,estimate,readSettings()); model=candidate;
            fitTable.Data=[cellstr(compose('%gY',model.Fit.Years)),cellstr(compose('%.3f',model.Fit.Reference_pct)), ...
                cellstr(compose('%.3f',model.Fit.Model_pct)),cellstr(compose('%.1f',model.Fit.RMSE_bp)), ...
                cellstr(compose('%.1f',model.Fit.Bias_bp))];
            pricingSummary.Text=sprintf(['STEP 2 | lambda = %.6f\nYield RMSE: %.1f bp (%.2f percentage points)\n', ...
                '%d matched weeks; %d excluded.\nAverages can hide weekly errors.'], ...
                model.lambda,model.YieldRMSE,model.YieldRMSE/100,numel(model.PricingDates),model.DroppedPricingWeeks);
            lambdaChoice.Items={'Full-sample reference'};
            if model.Settings.RollingLambda
                lambdaChoice.Items=[{'Full-sample reference'},cellstr(string(model.PricingDates,'yyyy-MM-dd'))'];
                lambdaChoice.Value=lambdaChoice.Items{end};
                pricingSummary.Text=sprintf(['Rolling lambda | %d-week windows\nLatest: %.6f | mean: %.6f\nFull-sample reference: %.6f\n', ...
                    'Yield RMSE: %.1f bp | %d priced weeks\n%d warm-up/gap weeks not priced.\nStep 1 uses the full chosen sample.'], ...
                    model.Settings.WindowWeeks,model.AppliedLambda(end),mean(model.Rolling.Lambda,'omitnan'),model.lambda,model.YieldRMSE, ...
                    numel(model.PricingDates),model.UnpricedWindowWeeks);
            end
            pricingSummary.Text=sprintf('%s | %s',model.EstimatorMethod,pricingSummary.Text);
            drawLambdaFit([],[]); drawLambdaHistory;
            previous=historyChoice.Value; historyChoice.Items=cellstr(compose('%gY',model.Maturities));
            if ismember(previous,historyChoice.Items), historyChoice.Value=previous; else, historyChoice.Value=historyChoice.Items{end}; end
            historyChoice.Enable='on';
            curveWeek.Items=cellstr(string(model.PricingDates,'yyyy-MM-dd')); curveWeek.Value=curveWeek.Items{end};
            drawCurve([],[]); drawHistory([],[]); premiumUI.Update(model); calculationStageChanged([],[]); modelHost.UserData=model;
            status.Text=sprintf('All three parts ready | pricing: %s to %s | %s | historical fits.', ...
                string(model.PricingDates(1),'dd-MMM-yyyy'),string(model.PricingDates(end),'dd-MMM-yyyy'),model.Settings.Sampling);
        catch err
            model=estimate; model.Settings=readSettings(); model.PricingMessage=['Pricing unavailable: ',err.message];
            clearPricing(model.PricingMessage); modelHost.UserData=model;
            calculationStageChanged([],[]);
            status.Text=['Step 1 is ready and can be saved. ',model.PricingMessage];
        end
        priceButton.Enable='on'; saveButton.Enable='on'; weeklyVasicekTheme(fig); drawnow;
    end

    function drawLambdaFit(~,~)
        if isempty(model) || dirty || ~model.PricingComplete, return; end
        if strcmp(lambdaChoice.Value,'Full-sample reference')
            fit=struct('Grid',model.LambdaGrid,'LossGrid',model.LossGrid,'Lambda',model.lambda,'Loss',model.Loss);
            heading='Full-sample lambda fit';
        else
            last=find(model.CalibrationDates==datetime(lambdaChoice.Value,'InputFormat','yyyy-MM-dd'),1);
            rows=last-model.Settings.WindowWeeks+1:last;
            fit=fitWeeklyVasicekLambda(model.LogPriceBase(rows,:),model.LogPriceSensitivity, ...
                model.Maturities,model.CalibrationYields(rows,:),model.Settings.Objective,true,model.Settings.PricingEstimator);
            heading=sprintf('%d-week fit ending %s',model.Settings.WindowWeeks,lambdaChoice.Value);
        end
        scale=1; if strcmp(model.Settings.Objective,'Yield errors'), scale=1e8; end
        cla(lossAx); plot(lossAx,fit.Grid,scale*fit.LossGrid,'Color',theme.Lambda,'LineWidth',1.8); hold(lossAx,'on');
        plot(lossAx,fit.Lambda,scale*fit.Loss,'o','Color',theme.Model,'MarkerFaceColor',theme.Model,'MarkerSize',7,'LineWidth',1.5); hold(lossAx,'off'); grid(lossAx,'on');
        title(lossAx,heading); xlabel(lossAx,'lambda (weekly)');
        if scale==1e8, ylabel(lossAx,'Mean squared error (bp squared)'); else, ylabel(lossAx,'Mean squared price error ($1 face value)'); end
        if strcmp(model.Settings.PricingEstimator,'Weighted LS')
            if scale==1e8, ylabel(lossAx,'Weighted MSE (bp squared)'); else, ylabel(lossAx,'Weighted mean squared price error'); end
        end
        weeklyVasicekTheme(fig);
    end

    function drawLambdaHistory
        cla(lambdaTimeAx);
        if model.Settings.RollingLambda
            plot(lambdaTimeAx,model.Rolling.WindowEnd,model.Rolling.Lambda,'Color',theme.Lambda,'LineWidth',1.8);
            yline(lambdaTimeAx,mean(model.Rolling.Lambda,'omitnan'),'--','Rolling mean', ...
                'LabelHorizontalAlignment','left','Color',theme.Reference,'LineWidth',1.2);
            title(lambdaTimeAx,sprintf('Rolling lambda | %d-week windows',model.Settings.WindowWeeks));
        else
            plot(lambdaTimeAx,model.CalibrationDates,repmat(model.lambda,numel(model.CalibrationDates),1),'Color',theme.Lambda,'LineWidth',1.8);
            title(lambdaTimeAx,'Single lambda fitted over the whole sample');
        end
        grid(lambdaTimeAx,'on'); ylabel(lambdaTimeAx,'lambda (weekly)'); xlabel(lambdaTimeAx,'Window end week');
        weeklyVasicekTheme(fig);
    end

    function calculationStageChanged(~,~)
        if isempty(model), return; end
        if strcmp(calcStage.Value,'Estimation')
            calcWeek.Items=cellstr(string(model.PairDates,'yyyy-MM-dd')); calcWeek.Enable='on';
            calcMaturity.Enable='off'; calcStep.Enable='off';
        elseif model.PricingComplete
            calcWeek.Items=cellstr(string(model.PricingDates,'yyyy-MM-dd')); calcWeek.Enable='on';
            previous=calcMaturity.Value; calcMaturity.Items=cellstr(compose('%gY',model.Maturities));
            if ismember(previous,calcMaturity.Items), calcMaturity.Value=previous; else, calcMaturity.Value=calcMaturity.Items{end}; end
            calcMaturity.Enable='on';
            if strcmp(calcStage.Value,'Pricing'), calcStep.Enable='on'; else, calcStep.Enable='off'; end
        else
            calcWeek.Items={'Fit pricing first'}; calcWeek.Enable='off'; calcMaturity.Enable='off'; calcStep.Enable='off';
        end
        calcWeek.Value=calcWeek.Items{end}; drawCalculation([],[]);
    end

    function drawCalculation(~,~)
        if isempty(model) || dirty, return; end
        if ~strcmp(calcStage.Value,'Estimation') && ~model.PricingComplete
            calcContext.Text='Step 1 is available. Fit pricing to see the pricing and term-premium calculations.';
            calcTab.UserData=[];
            for exampleBlock=1:4
                blockTitles(exampleBlock).Text=''; blockValues(exampleBlock).Text=''; blockNotes(exampleBlock).Text='';
                for mathSlot=1:3, blockMath(exampleBlock,mathSlot).Text=''; end
            end
            return;
        end
        index=find(strcmp(calcWeek.Items,calcWeek.Value),1);
        years=sscanf(calcMaturity.Value,'%f');
        limit=52*years; previousStep=calcStep.Value; lastStep=previousStep==calcStep.Limits(2);
        calcStep.Value=min(previousStep,limit); calcStep.Limits=[1 limit];
        if lastStep, calcStep.Value=limit; end
        example=weeklyVasicekCalculation(model,calcStage.Value,index,years,calcStep.Value);
        calcContext.Text=example.Context; calcTab.UserData=example;
        for exampleBlock=1:4
            item=example.Blocks(exampleBlock);
            blockTitles(exampleBlock).Text=item.Title; blockValues(exampleBlock).Text=item.Values; blockNotes(exampleBlock).Text=item.Note;
            heights={0,0,0};
            for mathSlot=1:numel(item.Formula), heights{mathSlot}='1x'; end
            blockEquationGrids(exampleBlock).RowHeight=heights;
            for mathSlot=1:3
                blockMath(exampleBlock,mathSlot).Text='';
                if mathSlot<=numel(item.Formula), blockMath(exampleBlock,mathSlot).Text=item.Formula{mathSlot}; end
            end
        end
        weeklyVasicekTheme(fig);
    end

    function showPremiumCalculation(week,maturity)
        if embedded, parent.Parent.SelectedTab=parent; end
        calcStage.Value='Term premium'; calculationStageChanged([],[]);
        calcWeek.Value=week; calcMaturity.Value=maturity; drawCalculation([],[]);
        tabs.SelectedTab=calcTab;
    end

    function drawCurve(~,~)
        if isempty(model) || dirty || ~model.PricingComplete, return; end
        if strcmp(curveView.Value,'One week')
            curveWeek.Enable='on'; j=find(strcmp(curveWeek.Items,curveWeek.Value),1);
            reference=model.ObservedYields(j,:); predicted=model.ModelYields(j,:);
            heading=['Yield curve | week ',curveWeek.Value];
        else
            curveWeek.Enable='off'; reference=mean(model.ObservedYields,1); predicted=mean(model.ModelYields,1);
            heading='Average yield curve';
        end
        cla(curveAx); plot(curveAx,model.Maturities,100*reference,'o-','Color',theme.Observed,'LineWidth',1.6); hold(curveAx,'on');
        plot(curveAx,model.Maturities,100*predicted,'s--','Color',theme.Model,'LineWidth',1.8); hold(curveAx,'off');
        grid(curveAx,'on'); title(curveAx,heading); xlabel(curveAx,'Years to maturity'); ylabel(curveAx,'Annual yield (%)');
        legend(curveAx,'Observed yield','Model','Location','best');
        weeklyVasicekTheme(fig);
    end

    function drawHistory(~,~)
        if isempty(model) || dirty || ~model.PricingComplete, return; end
        maturity=sscanf(historyChoice.Value,'%f'); j=find(model.Maturities==maturity,1);
        % Leave gaps visible when rolling windows cannot be fitted.
        dates=(model.PricingDates(1):calweeks(1):model.PricingDates(end))';
        [~,rows]=ismember(model.PricingDates,dates); values=nan(numel(dates),3);
        values(rows,:)=[100*model.ObservedYields(:,j),100*model.ModelYields(:,j),model.YieldErrorsBP(:,j)];
        cla(historyAx); plot(historyAx,dates,values(:,1),'Color',theme.Observed,'LineWidth',1.5); hold(historyAx,'on');
        plot(historyAx,dates,values(:,2),'--','Color',theme.Model,'LineWidth',1.8); hold(historyAx,'off'); grid(historyAx,'on');
        title(historyAx,sprintf('%g-year yield',maturity)); xlabel(historyAx,'Week');
        yieldRMSE.Text=sprintf('%gY yield RMSE: %.1f bp (%.3f percentage points)', ...
            maturity,model.Fit.RMSE_bp(j),model.Fit.RMSE_bp(j)/100);
        ylabel(historyAx,'Yield (%)'); legend(historyAx,'Observed yield','Model','Location','best');
        cla(errorAx); plot(errorAx,dates,values(:,3),'Color',theme.Model,'LineWidth',1.3); yline(errorAx,0,':','Color',theme.Reference); grid(errorAx,'on');
        title(errorAx,'Model minus data | above zero means the model yield is too high'); ylabel(errorAx,'Error (bp)');
        weeklyVasicekTheme(fig);
    end

    function saveResults(~,~)
        if isempty(model) || dirty, status.Text='Estimate rates with the current inputs before saving.'; return; end
        saveButton.Enable='off'; status.Text='Saving a new run...'; drawnow;
        try
            runDir=saveWeeklyVasicekRun(model,outputDir,runName.Value);
            setappdata(modelHost,'LastSavedRun',runDir);
            status.Text=sprintf('Run: %s | %s to %s | %s | rates estimated; pricing fitted: %s', ...
                runName.Value,string(model.Dates(1),'dd-MMM-yyyy'),string(model.Dates(end),'dd-MMM-yyyy'), ...
                model.Settings.Sampling,string(model.PricingComplete));
            original=tabs.SelectedTab; originalLambda=lambdaTabs.SelectedTab; originalErrors=errorTabs.SelectedTab;
            originalHistory=historyTabs.SelectedTab;
            originalEstimation=estimationViews.SelectedTab;
            originalProject=[]; if embedded, originalProject=parent.Parent.SelectedTab; end
            restore=onCleanup(@() restoreTab(original,originalLambda,originalErrors,originalHistory,originalProject,originalEstimation));
            estimationViews.SelectedTab=sampleFitTab;
            exportTab(estTab,fullfile(runDir,'estimation.png'));
            errorTabs.SelectedTab=rmseTab; exportTab(estTab,fullfile(runDir,'rate-rmse.png'));
            estimationViews.SelectedTab=forecastTab; exportTab(estTab,fullfile(runDir,'rolling-rate-forecasts.png'));
            if model.PricingComplete
                lambdaTabs.SelectedTab=lambdaTimeTab; historyTabs.SelectedTab=yieldHistoryTab;
                exportTab(priceTab,fullfile(runDir,'pricing.png'));
                if model.Settings.RollingLambda
                    copyfile(fullfile(runDir,'pricing.png'),fullfile(runDir,'lambda-history.png'));
                end
                exportTab(premiumTab,fullfile(runDir,'term-premium.png'));
                selectedPremium=premiumUI.Selection();
                writetable(struct2table(selectedPremium),fullfile(runDir,'term_premium_view.csv'));
            end
            if ~isempty(calcTab.UserData)
                exportTab(calcTab,fullfile(runDir,'calculation.png'));
                example=calcTab.UserData; save(fullfile(runDir,'calculation_example.mat'),'example');
            end
            clear restore;
            refreshRuns([],[]); status.Text=sprintf('Saved "%s" as a new run. Compare it in Saved runs.',runName.Value);
            status.Tooltip=char(runDir);
        catch err
            status.Text=['Save did not finish: ',err.message];
        end
        saveButton.Enable='on';
    end

    function exportTab(tab,path)
        if embedded, parent.Parent.SelectedTab=parent; end
        tabs.SelectedTab=tab; figure(fig); drawnow;
        % Nested native tabs can report the new selection before painting it.
        pause(3); drawnow;
        try
            exportapp(fig,path);
        catch err
            if ~contains(err.message,'Export unsuccessful'), rethrow(err); end
            % The renderer can still be switching tabs after drawnow returns.
            pause(0.25); drawnow;
            exportapp(fig,path);
        end
        pause(0.5);
    end

    function restoreTab(tab,lambdaTab,errorTab,historyTab,projectTab,estimationTab)
        if isvalid(fig)
            tabs.SelectedTab=tab; lambdaTabs.SelectedTab=lambdaTab;
            errorTabs.SelectedTab=errorTab; historyTabs.SelectedTab=historyTab;
            estimationViews.SelectedTab=estimationTab;
            if embedded, parent.Parent.SelectedTab=projectTab; end
        end
    end

    function refreshRuns(~,~)
        try
            savedRuns=readWeeklyVasicekRuns(outputDir);
            if isempty(savedRuns)
                runsTable.Data={}; title(compareAx,'Save a run to start comparing'); return;
            end
            display=savedRuns(:,{'Label','Source','RateEstimator','From','To','Sampling','Pairs','LongRun_pct','SampleMean_pct','GapClosed_pct_week', ...
                'Shock_bp_week','HalfLife_years','RateRMSE_bp','RateWindowMode','RateTrainingWeeks','ForecastWeeks','ForecastRMSE_bp', ...
                'LastRateForecastRMSE_bp','Objective','PricingEstimator','Maturities_years','Lambda','LatestLambda','LambdaMode','WindowWeeks','PricingWeeks','YieldRMSE_bp'});
            display.From=string(display.From,'yyyy-MM-dd'); display.To=string(display.To,'yyyy-MM-dd');
            display.LongRun_pct=compose("%.2f",display.LongRun_pct);
            display.SampleMean_pct=compose("%.4f",display.SampleMean_pct);
            display.SampleMean_pct(isnan(savedRuns.SampleMean_pct))="Not recorded";
            display.GapClosed_pct_week=compose("%.3f",display.GapClosed_pct_week);
            display.Shock_bp_week=compose("%.2f",display.Shock_bp_week);
            display.HalfLife_years=compose("%.2f",display.HalfLife_years);
            display.RateRMSE_bp=compose("%.2f",display.RateRMSE_bp);
            display.RateRMSE_bp(isnan(savedRuns.RateRMSE_bp))="Not recorded";
            for name={'RateTrainingWeeks','ForecastWeeks','ForecastRMSE_bp','LastRateForecastRMSE_bp'}
                values=savedRuns.(name{1}); formatted=compose("%.2f",values);
                if ismember(name{1},{'RateTrainingWeeks','ForecastWeeks'}), formatted=compose("%.0f",values); end
                formatted(isnan(values))="Not recorded"; display.(name{1})=formatted;
            end
            noForecast=savedRuns.ForecastWeeks==0;
            display.ForecastRMSE_bp(noForecast)="No forecasts";
            display.LastRateForecastRMSE_bp(noForecast)="No forecasts";
            display.Lambda=compose("%.6f",display.Lambda);
            display.LatestLambda=compose("%.6f",display.LatestLambda);
            display.WindowWeeks=compose("%.0f",display.WindowWeeks);
            display.WindowWeeks(savedRuns.LambdaMode~="Rolling")="—";
            display.YieldRMSE_bp=compose("%.1f",display.YieldRMSE_bp);
            display.Lambda(~savedRuns.PricingComplete)="Not fitted";
            display.LatestLambda(~savedRuns.PricingComplete)="Not fitted";
            display.YieldRMSE_bp(~savedRuns.PricingComplete)="Not fitted";
            runsTable.Data=display;
            runsTable.ColumnName={'Name','Data','Rate estimator','Rates from','Rates to','Sampling','Pairs','rbar %','Sample mean %','Gap %/wk','Shock bp/wk', ...
                'Half-life yr','Fitted RMSE bp','Rate window','Training weeks','Forecast weeks','Forecast RMSE bp','Last-rate RMSE bp', ...
                'Fit to','Estimator','Maturities (years)','lambda ref.','Latest lambda','Lambda mode','Window weeks','Priced weeks','Yield RMSE bp'};
            runsTable.ColumnWidth={140,110,110,95,95,120,55,70,110,90,105,85,115,100,110,115,135,135,90,105,135,100,100,100,100,100,110};
            labels=cellstr(savedRuns.Label+" | "+savedRuns.SavedAt);
            choosers={compareA,compareB};
            for chooserIndex=1:numel(choosers)
                choosers{chooserIndex}.Items=labels;
                choosers{chooserIndex}.ItemsData=cellstr(savedRuns.RunID);
                choosers{chooserIndex}.Enable='on';
            end
            compareA.Value=compareA.ItemsData{1}; compareB.Value=compareB.ItemsData{min(2,height(savedRuns))};
            drawComparison([],[]);
        catch err
            compareNote.Text=['Could not read saved runs: ',err.message];
        end
    end

    function drawComparison(~,~)
        if isempty(savedRuns), return; end
        cla(compareAx); hold(compareAx,'on'); captions={};
        for selected={compareA.Value,compareB.Value}
            row=savedRuns(savedRuns.RunID==string(selected{1}),:);
            file=fullfile(outputDir,selected{1},'fit_by_maturity.csv');
            if ~isfile(file), continue; end
            fit=readtable(file);
            plot(compareAx,fit.Years,fit.Reference_pct,'o-'); plot(compareAx,fit.Years,fit.Model_pct,'s--');
            caption=sprintf('%s | %s | %s [%s to %s]',row.Label,row.Source,row.RateEstimator,string(row.PricingFrom,'yyyy-MM-dd'),string(row.PricingTo,'yyyy-MM-dd'));
            captions=[captions,{[caption,' | observed'],[caption,' | model']}]; %#ok<AGROW>
        end
        hold(compareAx,'off'); grid(compareAx,'on'); xlabel(compareAx,'Years to maturity'); ylabel(compareAx,'Average annual yield (%)');
        if isempty(captions)
            title(compareAx,'These runs have step 1 only. Compare their estimates in the table.'); legend(compareAx,'off');
        else
            title(compareAx,'Each run uses its own dates and maturities; errors in the table are within each sample');
            legend(compareAx,captions,'Location','best');
        end
        weeklyVasicekTheme(fig);
    end
end

function labelAt(grid,text,row,column)
label=uilabel(grid,'Text',text); label.Layout.Row=row; label.Layout.Column=column;
end

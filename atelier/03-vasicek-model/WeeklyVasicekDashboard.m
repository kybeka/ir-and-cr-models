function ui = WeeklyVasicekDashboard(dataDir,outputDir)
% Two separate stages, with saved experiments that can be compared later.
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
if nargin<1, dataDir=fullfile(root,'data','raw'); end
if nargin<2, outputDir=fullfile(root,'results','generated','vasicek-dashboard','runs'); end
fig=uifigure('Name','Weekly Vasicek | Estimation and Pricing','Position',[60 50 1400 900]);
rootLayout=uigridlayout(fig,[3 1]); rootLayout.RowHeight={125,40,'1x'};
controls=uigridlayout(rootLayout,[3 8]);
controls.RowHeight={22,30,30}; controls.ColumnWidth={145,155,140,140,155,155,140,'1x'};
labelAt(controls,'Pricing data',1,1); labelAt(controls,'Short rate',1,2);
labelAt(controls,'From',1,3); labelAt(controls,'To',1,4);
labelAt(controls,'Weekly observation',1,5); labelAt(controls,'Fit lambda to (step 2)',1,6);
labelAt(controls,'GSW zero-coupon',2,1); labelAt(controls,'1 month | DGS1MO',2,2);
from=uidatepicker(controls,'Value',datetime(2001,7,31),'DisplayFormat','dd-MMM-yyyy');
from.Layout.Row=2; from.Layout.Column=3;
to=uidatepicker(controls,'Value',datetime(2026,11,6),'DisplayFormat','dd-MMM-yyyy');
to.Layout.Row=2; to.Layout.Column=4;
sampling=uidropdown(controls,'Items',{'Friday values','Weekly averages'}); sampling.Layout.Row=2; sampling.Layout.Column=5;
objective=uidropdown(controls,'Items',{'Yield errors','Price errors'}); objective.Layout.Row=2; objective.Layout.Column=6;
estimateButton=uibutton(controls,'Text','1. Estimate rates','ButtonPushedFcn',@estimateRates);
estimateButton.Layout.Row=2; estimateButton.Layout.Column=7;
saveButton=uibutton(controls,'Text','Save run','ButtonPushedFcn',@saveResults); saveButton.Layout.Row=2; saveButton.Layout.Column=8;
note=uilabel(controls,'Text','Weekly step: 1/52 year. 1 basis point (bp) = 0.01 percentage point.');
note.Layout.Row=3; note.Layout.Column=[1 5];
labelAt(controls,'Run name',3,6);
runName=uieditfield(controls,'text','Value','My experiment'); runName.Layout.Row=3; runName.Layout.Column=[7 8];
status=uilabel(rootLayout,'Text','Estimating the weekly rate...','WordWrap','on');
tabs=uitabgroup(rootLayout);
estTab=uitab(tabs,'Title','Estimation'); priceTab=uitab(tabs,'Title','Pricing'); compareTab=uitab(tabs,'Title','Saved runs');

%% Estimation: useful units first, followed by the exact values used in the equations.
eg=uigridlayout(estTab,[2 3]); eg.ColumnWidth={350,'1x','1x'}; eg.RowHeight={'1x','1x'};
left=uigridlayout(eg,[5 1]); left.Layout.Row=[1 2]; left.RowHeight={80,155,100,25,'1x'};
equation=uilabel(left,'WordWrap','on','FontSize',14);
readable=uitable(left,'ColumnEditable',false,'ColumnName',{'Estimate','Value'}, ...
    'ColumnWidth',{195,120},'RowName',{});
uilabel(left,'WordWrap','on','VerticalAlignment','top','Text',sprintf([ ...
    'Half-life: time for half the gap toward the long-run rate to disappear.\n\n', ...
    'Shock size is the standard deviation of the weekly error. These estimates describe this sample.']));
uilabel(left,'Text','Equation values (decimals)');
parameters=uitable(left,'ColumnEditable',false,'ColumnName',{'Name','Weekly','Annual approx.'}, ...
    'ColumnWidth',{60,110,125},'RowName',{},'Tooltip', ...
    'rbar is already an annual rate. Annual theta = weekly theta x 52; annual sigma = weekly sigma x sqrt(52). Pricing uses the weekly values.');
rateAx=uiaxes(eg); rateAx.Layout.Row=1; rateAx.Layout.Column=[2 3];
regAx=uiaxes(eg); regAx.Layout.Row=2; regAx.Layout.Column=2;
resAx=uiaxes(eg); resAx.Layout.Row=2; resAx.Layout.Column=3;

%% Pricing: averages, individual weeks and errors all use the same matched dates.
pg=uigridlayout(priceTab,[3 3]); pg.ColumnWidth={350,'1x','1x'}; pg.RowHeight={32,'1x','1x'};
pl=uigridlayout(pg,[5 1]); pl.Layout.Row=[1 3]; pl.RowHeight={24,100,32,100,'1x'};
uilabel(pl,'Text','Maturities (Ctrl/Cmd-click for several)');
matList=uilistbox(pl,'Items',cellstr(compose('%dY',1:30)),'Multiselect','on','Value',cellstr(compose('%dY',1:10)));
priceButton=uibutton(pl,'Text','2. Fit pricing','ButtonPushedFcn',@fitPricing);
pricingSummary=uilabel(pl,'WordWrap','on','FontSize',13);
fitTable=uitable(pl,'ColumnEditable',false,'ColumnName',{'Yrs','GSW %','Model %','RMSE bp','Bias bp'}, ...
    'ColumnWidth',{35,65,75,70,65},'RowName',{},'Tooltip','Bias = model minus GSW. RMSE measures errors across individual weeks.');
viewControls=uigridlayout(pg,[1 2]); viewControls.Layout.Row=1; viewControls.Layout.Column=[2 3];
viewControls.Padding=[0 0 0 0];
curveView=uidropdown(viewControls,'Items',{'Average over sample','One week'},'ValueChangedFcn',@drawCurve);
curveWeek=uidropdown(viewControls,'Items',{'No pricing fit'},'Enable','off','ValueChangedFcn',@drawCurve);
lossAx=uiaxes(pg); lossAx.Layout.Row=2; lossAx.Layout.Column=2;
curveAx=uiaxes(pg); curveAx.Layout.Row=2; curveAx.Layout.Column=3;
bottom=uigridlayout(pg,[3 1]); bottom.Layout.Row=3; bottom.Layout.Column=[2 3]; bottom.RowHeight={26,'1x','1x'};
historyChoice=uidropdown(bottom,'Items',{'10Y'},'ValueChangedFcn',@drawHistory);
historyAx=uiaxes(bottom); errorAx=uiaxes(bottom);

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
rateControls={from,to,sampling};
for controlIndex=1:numel(rateControls), rateControls{controlIndex}.ValueChangedFcn=@markDirty; end
pricingControls={objective,matList};
for controlIndex=1:numel(pricingControls), pricingControls{controlIndex}.ValueChangedFcn=@markPricingDirty; end
ui=struct('Figure',fig,'Tabs',tabs,'From',from,'To',to,'Sampling',sampling,'Objective',objective, ...
    'Maturities',matList,'HistoryChoice',historyChoice,'CurveView',curveView,'CurveWeek',curveWeek, ...
    'Status',status,'ReadableParameters',readable,'PricingSummary',pricingSummary,'ErrorAxes',errorAx, ...
    'CurveAxes',curveAx,'RunName',runName,'RunsTable',runsTable,'CompareA',compareA,'CompareB',compareB,'CompareNote',compareNote, ...
    'ComparisonTab',compareTab, ...
    'Estimate',@estimateRates,'FitPricing',@fitPricing,'Refit',@refit,'Save',@saveResults,'RefreshRuns',@refreshRuns);
refreshRuns([],[]); refit([],[]);

    function settings=readSettings
        settings=struct('StartDate',from.Value,'EndDate',to.Value,'Sampling',sampling.Value, ...
            'Objective',objective.Value,'Maturities',cellfun(@(s) sscanf(s,'%d'),matList.Value));
    end

    function markDirty(~,~)
        dirty=true; status.Text='Dates or sampling changed. Press 1. Estimate rates, then 2. Fit pricing.';
        saveButton.Enable='off'; priceButton.Enable='off';
    end

    function markPricingDirty(~,~)
        if isempty(estimate) || dirty, return; end
        model=estimate; model.Settings=readSettings();
        clearPricing('Pricing inputs changed. Press 2. Fit pricing. Step 1 is unchanged.');
        fig.UserData=model; status.Text='Step 1 is ready. Pricing inputs changed; fit pricing again or save step 1 only.';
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
            equation.Text=sprintf('STEP 1 | Equation (3)\nr_next = %.7f + %.7f r_now + error\n%d one-week pairs | %d gaps skipped', ...
                model.a,model.b,numel(model.Residual),model.SkippedPairs);
            readable.Data={'Long-run rate (rbar)',sprintf('%.2f%%',100*model.rbar); ...
                'Gap closed each week (theta)',sprintf('%.3f%%',100*model.theta); ...
                'Weekly shock size (sigma)',sprintf('%.2f bp',1e4*model.sigma); ...
                'Half-life',sprintf('%.2f years',model.HalfLifeYears)};
            parameters.Data=[cellstr(model.Parameters.Parameter),cellstr(compose('%.7f',model.Parameters.WeeklyModel)), ...
                cellstr(compose('%.7f',model.Parameters.AnnualEquivalent))];
            cla(rateAx); plot(rateAx,model.Dates,100*model.Rates,'LineWidth',1.2);
            yline(rateAx,100*model.rbar,'--','Long-run rate'); grid(rateAx,'on');
            title(rateAx,'1-month Treasury rate, observed weekly'); ylabel(rateAx,'Annual rate (%)');
            cla(regAx); scatter(regAx,100*model.CurrentRate,1e4*(model.NextRate-model.CurrentRate),9,'filled'); hold(regAx,'on');
            xs=linspace(min(model.CurrentRate),max(model.CurrentRate),100);
            plot(regAx,100*xs,1e4*(model.a-model.theta*xs),'LineWidth',1.8); yline(regAx,0,':'); hold(regAx,'off'); grid(regAx,'on');
            title(regAx,'Weekly change vs starting rate'); xlabel(regAx,'Starting rate (%)'); ylabel(regAx,'Change (bp)');
            cla(resAx); plot(resAx,model.PairDates,1e4*model.Residual); yline(resAx,0,':'); grid(resAx,'on');
            title(resAx,'Weekly regression errors'); ylabel(resAx,'Error (bp)');
            clearPricing(model.PricingMessage);
            dirty=false; fig.UserData=model;
            priceButton.Enable='on'; saveButton.Enable='on';
            status.Text=sprintf('Step 1 ready | %s to %s | %s | %d weekly observations. Pricing is a separate step.', ...
                string(model.Dates(1),'dd-MMM-yyyy'),string(model.Dates(end),'dd-MMM-yyyy'), ...
                model.Settings.Sampling,numel(model.Dates));
        catch err
            status.Text=['Estimate not updated: ',err.message];
        end
        estimateButton.Enable='on'; drawnow;
    end

    function clearPricing(message)
        pricingSummary.Text=message; fitTable.Data={};
        for ax={lossAx,curveAx,historyAx,errorAx}, cla(ax{1}); title(ax{1},'Fit pricing to show results'); end
        curveWeek.Items={'No pricing fit'}; curveWeek.Enable='off'; historyChoice.Enable='off';
    end

    function fitPricing(~,~)
        if isempty(estimate) || dirty, status.Text='Estimate rates with the current dates and sampling first.'; return; end
        priceButton.Enable='off'; saveButton.Enable='off'; status.Text='Fitting pricing with the step 1 estimates held fixed...'; drawnow;
        try
            candidate=priceWeeklyVasicek(dataDir,estimate,readSettings()); model=candidate;
            fitTable.Data=[num2cell(model.Fit.Years),cellstr(compose('%.3f',model.Fit.Reference_pct)), ...
                cellstr(compose('%.3f',model.Fit.Model_pct)),cellstr(compose('%.1f',model.Fit.RMSE_bp)), ...
                cellstr(compose('%.1f',model.Fit.Bias_bp))];
            pricingSummary.Text=sprintf(['STEP 2 | lambda = %.6f\nYield RMSE: %.1f bp (%.2f percentage points)\n', ...
                '%d matched weeks; %d excluded.\nAverages can hide weekly errors.'], ...
                model.lambda,model.YieldRMSE,model.YieldRMSE/100,numel(model.PricingDates),model.DroppedPricingWeeks);
            cla(lossAx); scale=1;
            if strcmp(model.Settings.Objective,'Yield errors'), scale=1e8; end
            plot(lossAx,model.LambdaGrid,scale*model.LossGrid,'LineWidth',1.5); hold(lossAx,'on');
            plot(lossAx,model.lambda,scale*model.Loss,'o','MarkerSize',8,'LineWidth',2); hold(lossAx,'off'); grid(lossAx,'on');
            title(lossAx,['Fit criterion: ',model.Settings.Objective]); xlabel(lossAx,'lambda (weekly)');
            if scale==1e8, ylabel(lossAx,'Mean squared error (bp squared)'); else, ylabel(lossAx,'Mean squared price error ($1 face value)'); end
            previous=historyChoice.Value; historyChoice.Items=cellstr(compose('%dY',model.Maturities));
            if ismember(previous,historyChoice.Items), historyChoice.Value=previous; else, historyChoice.Value=historyChoice.Items{end}; end
            historyChoice.Enable='on';
            curveWeek.Items=cellstr(string(model.PricingDates,'yyyy-MM-dd')); curveWeek.Value=curveWeek.Items{end};
            drawCurve([],[]); drawHistory([],[]); fig.UserData=model;
            status.Text=sprintf('Both steps ready | pricing: %s to %s | %s | fitted to this sample, not future-data forecasts.', ...
                string(model.PricingDates(1),'dd-MMM-yyyy'),string(model.PricingDates(end),'dd-MMM-yyyy'),model.Settings.Sampling);
        catch err
            model=estimate; model.Settings=readSettings(); model.PricingMessage=['Pricing unavailable: ',err.message];
            clearPricing(model.PricingMessage); fig.UserData=model;
            status.Text=['Step 1 is ready and can be saved. ',model.PricingMessage];
        end
        priceButton.Enable='on'; saveButton.Enable='on'; drawnow;
    end

    function drawCurve(~,~)
        if isempty(model) || ~model.PricingComplete, return; end
        if strcmp(curveView.Value,'One week')
            curveWeek.Enable='on'; j=find(strcmp(curveWeek.Items,curveWeek.Value),1);
            reference=model.ObservedYields(j,:); predicted=model.ModelYields(j,:);
            heading=['Yield curve | week ',curveWeek.Value];
        else
            curveWeek.Enable='off'; reference=mean(model.ObservedYields,1); predicted=mean(model.ModelYields,1);
            heading='Sample average | see weekly errors below';
        end
        cla(curveAx); plot(curveAx,model.Maturities,100*reference,'o-',model.Maturities,100*predicted,'s--','LineWidth',1.3);
        grid(curveAx,'on'); title(curveAx,heading); xlabel(curveAx,'Years to maturity'); ylabel(curveAx,'Annual yield (%)');
        legend(curveAx,'GSW reference','Model','Location','best');
    end

    function drawHistory(~,~)
        if isempty(model) || ~model.PricingComplete, return; end
        maturity=sscanf(historyChoice.Value,'%d'); j=find(model.Maturities==maturity,1);
        cla(historyAx); plot(historyAx,model.PricingDates,100*model.ObservedYields(:,j), ...
            model.PricingDates,100*model.ModelYields(:,j),'--','LineWidth',1.1); grid(historyAx,'on');
        title(historyAx,sprintf('%d-year yield | weekly RMSE %.1f bp',maturity,model.Fit.RMSE_bp(j)));
        ylabel(historyAx,'Yield (%)'); legend(historyAx,'GSW reference','Model','Location','best');
        cla(errorAx); plot(errorAx,model.PricingDates,model.YieldErrorsBP(:,j),'LineWidth',1); yline(errorAx,0,':'); grid(errorAx,'on');
        title(errorAx,'Model minus GSW | above zero means the model yield is too high'); ylabel(errorAx,'Error (bp)');
    end

    function saveResults(~,~)
        if isempty(model) || dirty, status.Text='Estimate rates with the current inputs before saving.'; return; end
        saveButton.Enable='off'; status.Text='Saving a new run...'; drawnow;
        try
            runDir=saveWeeklyVasicekRun(model,outputDir,runName.Value);
            setappdata(fig,'LastSavedRun',runDir);
            status.Text=sprintf('Run: %s | %s to %s | %s | rates estimated; pricing fitted: %s', ...
                runName.Value,string(model.Dates(1),'dd-MMM-yyyy'),string(model.Dates(end),'dd-MMM-yyyy'), ...
                model.Settings.Sampling,string(model.PricingComplete));
            original=tabs.SelectedTab; restore=onCleanup(@() restoreTab(original));
            tabs.SelectedTab=estTab; drawnow; exportapp(fig,fullfile(runDir,'estimation.png'));
            if model.PricingComplete
                tabs.SelectedTab=priceTab; drawnow; exportapp(fig,fullfile(runDir,'pricing.png'));
            end
            clear restore;
            refreshRuns([],[]); status.Text=sprintf('Saved "%s" as a new run. Compare it in Saved runs.',runName.Value);
            status.Tooltip=char(runDir);
        catch err
            status.Text=['Save did not finish: ',err.message];
        end
        saveButton.Enable='on';
    end

    function restoreTab(tab)
        if isvalid(fig), tabs.SelectedTab=tab; end
    end

    function refreshRuns(~,~)
        try
            savedRuns=readWeeklyVasicekRuns(outputDir);
            if isempty(savedRuns)
                runsTable.Data={}; title(compareAx,'Save a run to start comparing'); return;
            end
            display=savedRuns(:,{'Label','From','To','Sampling','Pairs','LongRun_pct','GapClosed_pct_week', ...
                'Shock_bp_week','HalfLife_years','Objective','Maturities_years','Lambda','YieldRMSE_bp'});
            display.From=string(display.From,'yyyy-MM-dd'); display.To=string(display.To,'yyyy-MM-dd');
            display.LongRun_pct=compose("%.2f",display.LongRun_pct);
            display.GapClosed_pct_week=compose("%.3f",display.GapClosed_pct_week);
            display.Shock_bp_week=compose("%.2f",display.Shock_bp_week);
            display.HalfLife_years=compose("%.2f",display.HalfLife_years);
            display.Lambda=compose("%.6f",display.Lambda);
            display.YieldRMSE_bp=compose("%.1f",display.YieldRMSE_bp);
            display.Lambda(~savedRuns.PricingComplete)="Not fitted";
            display.YieldRMSE_bp(~savedRuns.PricingComplete)="Not fitted";
            runsTable.Data=display;
            runsTable.ColumnName={'Name','From','To','Sampling','Pairs','rbar %','Gap %/wk','Shock bp/wk', ...
                'Half-life yr','Fit to','Maturities (years)','lambda /wk','RMSE bp'};
            runsTable.ColumnWidth={140,95,95,120,55,70,90,105,85,90,135,100,100};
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
            caption=sprintf('%s [%s to %s]',row.Label,string(row.From,'yyyy-MM-dd'),string(row.To,'yyyy-MM-dd'));
            captions=[captions,{[caption,' | GSW'],[caption,' | model']}]; %#ok<AGROW>
        end
        hold(compareAx,'off'); grid(compareAx,'on'); xlabel(compareAx,'Years to maturity'); ylabel(compareAx,'Average annual yield (%)');
        if isempty(captions)
            title(compareAx,'These runs have step 1 only. Compare their estimates in the table.'); legend(compareAx,'off');
        else
            title(compareAx,'Each run uses its own dates and maturities; errors in the table are within each sample');
            legend(compareAx,captions,'Location','best');
        end
    end
end

function labelAt(grid,text,row,column)
label=uilabel(grid,'Text',text); label.Layout.Row=row; label.Layout.Column=column;
end

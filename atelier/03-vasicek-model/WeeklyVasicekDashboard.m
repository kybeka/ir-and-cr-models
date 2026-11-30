function ui = WeeklyVasicekDashboard
% One launcher for the two weekly estimation steps. Changing an input marks
% the displayed fit as old; nothing is silently refitted until Fit model is pressed.
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
dataDir=fullfile(root,'data','raw');
outputDir=fullfile(root,'results','generated','vasicek-dashboard');
fig=uifigure('Name','Weekly Vasicek | Estimation and Pricing','Position',[80 70 1400 900]);
rootLayout=uigridlayout(fig,[3 1]); rootLayout.RowHeight={105,32,'1x'};
controls=uigridlayout(rootLayout,[3 8]);
controls.RowHeight={22,30,25}; controls.ColumnWidth={160,170,150,170,140,190,125,'1x'};
labelAt(controls,'Rates',1,1); labelAt(controls,'Short rate',1,2);
labelAt(controls,'From',1,3); labelAt(controls,'To',1,4);
labelAt(controls,'Weekly observation',1,5); labelAt(controls,'Fit lambda to',1,6);
rates=uidropdown(controls,'Items',{'GSW zero-coupon'},'Tooltip','The professor''s GVT source has not been identified. This app uses the saved GSW data.');
rates.Layout.Row=2; rates.Layout.Column=1;
short=uidropdown(controls,'Items',{'1 month | DGS1MO'}); short.Layout.Row=2; short.Layout.Column=2;
from=uidatepicker(controls,'Value',datetime(2001,7,31),'DisplayFormat','dd-MMM-yyyy');
from.Layout.Row=2; from.Layout.Column=3;
to=uidatepicker(controls,'Value',datetime(2026,11,6),'DisplayFormat','dd-MMM-yyyy');
to.Layout.Row=2; to.Layout.Column=4;
sampling=uidropdown(controls,'Items',{'Friday values','Weekly averages'}); sampling.Layout.Row=2; sampling.Layout.Column=5;
objective=uidropdown(controls,'Items',{'Yield errors','Price errors'}); objective.Layout.Row=2; objective.Layout.Column=6;
fitButton=uibutton(controls,'Text','Fit model','ButtonPushedFcn',@refit); fitButton.Layout.Row=2; fitButton.Layout.Column=7;
saveButton=uibutton(controls,'Text','Save results','ButtonPushedFcn',@saveResults); saveButton.Layout.Row=2; saveButton.Layout.Column=8;
note=uilabel(controls,'Text','US Treasury data | Delta = 1/52 year | rates are annualized | yield fitting matches the professor''s displayed objective');
note.Layout.Row=3; note.Layout.Column=[1 8];
status=uilabel(rootLayout,'Text','Choose inputs and press Fit model.','WordWrap','on');
tabs=uitabgroup(rootLayout);
estTab=uitab(tabs,'Title','Estimation'); priceTab=uitab(tabs,'Title','Pricing');

%% Estimation: parameters beside the rate history and the fitted regression
eg=uigridlayout(estTab,[2 3]); eg.ColumnWidth={380,'1x','1x'}; eg.RowHeight={'1x','1x'};
left=uigridlayout(eg,[3 1]); left.Layout.Row=[1 2]; left.RowHeight={110,150,'1x'};
equation=uilabel(left,'WordWrap','on','FontSize',15);
parameters=uitable(left,'ColumnEditable',false,'ColumnName',{'Name','Weekly model','Annual equiv.'}, ...
    'ColumnWidth',{75,115,115},'RowName',{});
parameterNote=uilabel(left,'WordWrap','on','VerticalAlignment','top','Text', ...
    sprintf(['Values are decimals, not percent.\n\nrbar is already an annual rate. ', ...
    'The annual theta and sigma columns are reporting conversions. ', ...
    'The model still uses the weekly values.\n\nLambda is fitted in the Pricing tab.']));
rateAx=uiaxes(eg); rateAx.Layout.Row=1; rateAx.Layout.Column=[2 3];
regAx=uiaxes(eg); regAx.Layout.Row=2; regAx.Layout.Column=2;
resAx=uiaxes(eg); resAx.Layout.Row=2; resAx.Layout.Column=3;

%% Pricing: choose maturities, inspect the lambda fit, and follow one yield over time
pg=uigridlayout(priceTab,[2 3]); pg.ColumnWidth={380,'1x','1x'}; pg.RowHeight={'1x','1x'};
pl=uigridlayout(pg,[4 1]); pl.Layout.Row=[1 2]; pl.RowHeight={24,120,75,'1x'};
uilabel(pl,'Text','Maturities to fit (Ctrl/Cmd-click to select several)');
matList=uilistbox(pl,'Items',cellstr(compose('%dY',1:30)),'Multiselect','on', ...
    'Value',cellstr(compose('%dY',1:10)));
pricingSummary=uilabel(pl,'WordWrap','on','FontSize',14);
fitTable=uitable(pl,'ColumnEditable',false,'ColumnName',{'Yrs','GSW %','Model %','RMSE bp','Bias bp'}, ...
    'ColumnWidth',{45,72,72,78,72},'RowName',{});
lossAx=uiaxes(pg); lossAx.Layout.Row=1; lossAx.Layout.Column=2;
curveAx=uiaxes(pg); curveAx.Layout.Row=1; curveAx.Layout.Column=3;
bottom=uigridlayout(pg,[2 1]); bottom.Layout.Row=2; bottom.Layout.Column=[2 3]; bottom.RowHeight={28,'1x'};
historyChoice=uidropdown(bottom,'Items',{'10Y'},'ValueChangedFcn',@drawHistory);
historyAx=uiaxes(bottom);
model=[]; dirty=true;
for c={from,to,sampling,objective,matList}, c{1}.ValueChangedFcn=@markDirty; end
ui=struct('Figure',fig,'Tabs',tabs,'From',from,'To',to,'Sampling',sampling,'Objective',objective, ...
    'Maturities',matList,'HistoryChoice',historyChoice,'Status',status,'Refit',@refit,'Save',@saveResults);
refit([],[]);

    function markDirty(~,~)
        dirty=true; status.Text='Inputs changed. Press Fit model to update both tabs.';
        saveButton.Enable='off';
    end

    function refit(~,~)
        dirty=true; fitButton.Enable='off'; saveButton.Enable='off';
        status.Text='Fitting the weekly regression and yield curve...'; drawnow;
        try
            settings=struct('StartDate',from.Value,'EndDate',to.Value, ...
                'Sampling',sampling.Value,'Objective',objective.Value, ...
                'Maturities',cellfun(@(s) sscanf(s,'%d'),matList.Value));
            candidate=fitWeeklyVasicekDashboard(dataDir,settings);
            model=candidate; dirty=false; fig.UserData=model;
            parameters.Data=[cellstr(model.Parameters.Parameter(1:3)), ...
                cellstr(compose('%.7f',model.Parameters.WeeklyModel(1:3))), ...
                cellstr(compose('%.7f',model.Parameters.AnnualEquivalent(1:3)))];
            equation.Text=sprintf('STEP 1 | Equation (3)\nr_next = %.7f + %.7f r_now + error\n%d one-week pairs | half-life %.2f years', ...
                model.a,model.b,numel(model.Residual),log(0.5)/log(model.b)/52);
            cla(rateAx); plot(rateAx,model.Dates,100*model.Rates,'LineWidth',1.2);
            yline(rateAx,100*model.rbar,'--','rbar'); grid(rateAx,'on');
            title(rateAx,'1-month Treasury rate, observed weekly'); ylabel(rateAx,'Annual rate (%)');
            cla(regAx); scatter(regAx,100*model.CurrentRate,100*model.NextRate,9,'filled'); hold(regAx,'on');
            xs=linspace(min(model.CurrentRate),max(model.CurrentRate),100);
            plot(regAx,100*xs,100*(model.a+model.b*xs),'LineWidth',1.8); hold(regAx,'off'); grid(regAx,'on');
            title(regAx,'This week vs next week'); xlabel(regAx,'This week (%)'); ylabel(regAx,'Next week (%)');
            cla(resAx); plot(resAx,model.PairDates,100*model.Residual); yline(resAx,0,':'); grid(resAx,'on');
            title(resAx,'Regression errors'); ylabel(resAx,'Error (percentage points)');
            fitTable.Data=[num2cell(model.Fit.Years),cellstr(compose('%.3f',model.Fit.Reference_pct)), ...
                cellstr(compose('%.3f',model.Fit.Model_pct)),cellstr(compose('%.2f',model.Fit.RMSE_bp)), ...
                cellstr(compose('%.2f',model.Fit.Bias_bp))];
            pricingSummary.Text=sprintf('STEP 2 | Equations (4)-(7)\nlambda = %.6f | %s\nOverall yield RMSE: %.1f bp', ...
                model.lambda,model.Settings.Objective,model.YieldRMSE);
            cla(lossAx); plot(lossAx,model.LambdaGrid,model.LossGrid,'LineWidth',1.5); hold(lossAx,'on');
            plot(lossAx,model.lambda,model.Loss,'o','MarkerSize',8,'LineWidth',2); hold(lossAx,'off'); grid(lossAx,'on');
            title(lossAx,['Fit criterion: ',model.Settings.Objective]); xlabel(lossAx,'lambda'); ylabel(lossAx,'Mean squared error');
            cla(curveAx); plot(curveAx,model.Maturities,100*mean(model.ObservedYields,1),'o-', ...
                model.Maturities,100*mean(model.ModelYields,1),'s--','LineWidth',1.3); grid(curveAx,'on');
            title(curveAx,'Average yield curve'); xlabel(curveAx,'Years to maturity'); ylabel(curveAx,'Annual yield (%)');
            legend(curveAx,'GSW reference','Model','Location','best');
            previous=historyChoice.Value; historyChoice.Items=cellstr(compose('%dY',model.Maturities));
            if ismember(previous,historyChoice.Items), historyChoice.Value=previous; else, historyChoice.Value=historyChoice.Items{end}; end
            drawHistory([],[]);
            status.Text=sprintf('Fitted %s to %s | %s | %d matched pricing weeks | GSW reference, not individual bond quotes', ...
                datestr(model.Dates(1),'dd-mmm-yyyy'),datestr(model.Dates(end),'dd-mmm-yyyy'), ...
                model.Settings.Sampling,numel(model.PricingDates));
            saveButton.Enable='on';
        catch err
            status.Text=['Fit not updated: ',err.message];
        end
        fitButton.Enable='on'; drawnow;
    end

    function drawHistory(~,~)
        if isempty(model), return; end
        maturity=sscanf(historyChoice.Value,'%d'); j=find(model.Maturities==maturity,1);
        cla(historyAx); plot(historyAx,model.PricingDates,100*model.ObservedYields(:,j), ...
            model.PricingDates,100*model.ModelYields(:,j),'--','LineWidth',1.1); grid(historyAx,'on');
        title(historyAx,sprintf('%d-year yield | RMSE %.1f bp | fit to the estimation sample',maturity,model.Fit.RMSE_bp(j)));
        ylabel(historyAx,'Annual yield (%)'); legend(historyAx,'GSW reference','Model','Location','best');
    end

    function saveResults(~,~)
        if isempty(model) || dirty, status.Text='Fit the current inputs before saving.'; return; end
        if ~isfolder(outputDir), mkdir(outputDir); end
        writetable(model.Parameters,fullfile(outputDir,'parameters.csv'));
        writetable(model.Fit,fullfile(outputDir,'fit_by_maturity.csv'));
        settings=model.Settings; settings.Rates='GSW zero-coupon'; settings.ShortRate='DGS1MO';
        settings.Lambda=model.lambda; settings.Delta=model.Delta;
        writetable(struct2table(settings,'AsArray',true),fullfile(outputDir,'settings.csv'));
        original=tabs.SelectedTab;
        tabs.SelectedTab=estTab; drawnow; exportapp(fig,fullfile(outputDir,'estimation.png'));
        tabs.SelectedTab=priceTab; drawnow; exportapp(fig,fullfile(outputDir,'pricing.png'));
        tabs.SelectedTab=original;
        status.Text=['Saved both tabs and result tables to ',outputDir];
    end
end

function labelAt(grid,text,row,column)
label=uilabel(grid,'Text',text); label.Layout.Row=row; label.Layout.Column=column;
end

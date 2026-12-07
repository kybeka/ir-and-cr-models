function ui = weeklyVasicekForecastPanel(parent,changed,theme)
% Past-only rate fits and their next-week errors live apart from the sample fit.
layout=uigridlayout(parent,[4 1]); layout.RowHeight={32,48,'1x',58};
controls=uigridlayout(layout,[1 5]); controls.Padding=[0 0 0 0];
controls.ColumnWidth={155,100,150,100,'1x'};
uilabel(controls,'Text','Training window (weeks)');
training=uispinner(controls,'Limits',[10 5200],'Value',260,'Step',1,'RoundFractionalValues','on', ...
    'ValueChangedFcn',changed,'Tooltip','W weekly rates through this Friday: W-1 regression pairs. Predict the following Friday.');
uilabel(controls,'Text','RMSE window (weeks)');
errorWindow=uispinner(controls,'Limits',[2 5200],'Value',52,'Step',1,'RoundFractionalValues','on','ValueChangedFcn',changed);
uilabel(controls,'Text','Refits automatically; pricing keeps its sample fit.');
summary=uilabel(layout,'WordWrap','on','Tag','vasicek-metric');
charts=uigridlayout(layout,[2 3]); charts.RowHeight={'1x','1.2x'};
rbarAx=uiaxes(charts); thetaAx=uiaxes(charts); sigmaAx=uiaxes(charts);
predictionAx=uiaxes(charts); predictionAx.Layout.Row=2; predictionAx.Layout.Column=[1 2];
rmseAx=uiaxes(charts); rmseAx.Layout.Row=2; rmseAx.Layout.Column=3;
note=uilabel(layout,'WordWrap','on','Text', ...
    ['Each fit uses past weeks only. Sigma describes errors inside its training window; RMSE scores the following week. ', ...
    'Windows with b outside (0,1) are flagged: rbar is hidden, but their forecasts stay in RMSE. ', ...
    'The last-rate rule is compared on exactly the same weeks.']);
axesList=[rbarAx thetaAx sigmaAx predictionAx rmseAx];
ui=struct('TrainingWeeks',training,'ErrorWeeks',errorWindow,'Summary',summary,'Note',note, ...
    'RbarAxes',rbarAx,'ThetaAxes',thetaAx,'SigmaAxes',sigmaAx,'PredictionAxes',predictionAx, ...
    'RMSEAxes',rmseAx,'Update',@update,'Clear',@clearPanel);

    function update(model)
        result=model.RateForecast; t=result.Series; h=result.RMSEHistory;
        [dates,values]=calendarSeries(t.OriginWeek,[100*t.Rbar_decimal,100*t.Theta_weekly,1e4*t.Sigma_weekly]);
        for k=1:3
            cla(axesList(k)); plot(axesList(k),dates,values(:,k),'LineWidth',1.4,'Color',theme.Lambda);
            grid(axesList(k),'on'); xlabel(axesList(k),'Fit ends this week');
        end
        title(rbarAx,'Rolling rbar'); ylabel(rbarAx,'Annual rate (%)');
        title(thetaAx,'Rolling theta'); ylabel(thetaAx,'Gap closed / week (%)');
        hold(thetaAx,'on'); invalid=isfinite(t.Forecast_decimal) & ~t.StableMeanReversion;
        scatter(thetaAx,t.OriginWeek(invalid),100*t.Theta_weekly(invalid),12,theme.Model,'filled');
        yline(thetaAx,0,':','Color',theme.Reference); hold(thetaAx,'off');
        title(sigmaAx,'Rolling sigma'); ylabel(sigmaAx,'Weekly shock (bp)');
        [dates,values]=calendarSeries(t.TargetWeek,100*[t.Actual_decimal,t.Forecast_decimal]);
        cla(predictionAx); plot(predictionAx,dates,values(:,1),'Color',theme.Observed,'LineWidth',1.4);
        hold(predictionAx,'on'); plot(predictionAx,dates,values(:,2),'--','Color',theme.Model,'LineWidth',1.3); hold(predictionAx,'off');
        grid(predictionAx,'on'); title(predictionAx,'Next-week rate | forecast made the week before');
        ylabel(predictionAx,'Annual rate (%)'); xlabel(predictionAx,'Week being predicted');
        legend(predictionAx,'Observed','Rolling OLS forecast','Location','best');
        [dates,values]=calendarSeries(h.TargetWeek,[h.ModelRMSE_bp,h.LastRateRMSE_bp]);
        cla(rmseAx); plot(rmseAx,dates,values(:,1),'Color',theme.Model,'LineWidth',1.5); hold(rmseAx,'on');
        plot(rmseAx,dates,values(:,2),'--','Color',theme.Reference,'LineWidth',1.3); hold(rmseAx,'off');
        grid(rmseAx,'on'); title(rmseAx,sprintf('%d-week forecast RMSE',result.ErrorWeeks));
        ylabel(rmseAx,'RMSE (bp)'); xlabel(rmseAx,'Week being predicted');
        legend(rmseAx,'Rolling OLS','Last-rate rule','Location','best');
        if result.ScoredWeeks==0
            summary.Text=sprintf('No scored forecasts. A %d-week training window needs %d consecutive observations before a next-week error is available.', ...
                result.TrainingWeeks,result.TrainingWeeks+1);
        else
            summary.Text=sprintf(['Past-only forecasts: %d weeks | RMSE: %.2f bp | last-rate rule: %.2f bp | ', ...
                '%d of %d fitted windows lack stable mean reversion (orange theta points).'], ...
                result.ScoredWeeks,result.RMSE_bp,result.LastRateRMSE_bp,result.UnstableWindows,result.FittedWindows);
        end
        if result.ScoredWeeks>0 && ~any(isfinite(h.ModelRMSE_bp))
            summary.Text=sprintf('%s No complete %d-week RMSE window.',summary.Text,result.ErrorWeeks);
        end
        latest=find(isfinite(t.Forecast_decimal),1,'last');
        if ~isempty(latest) && isnan(t.Actual_decimal(latest))
            summary.Text=sprintf('%s Latest forecast: %.3f%% for %s; no target observation in this data copy.', ...
                summary.Text,100*t.Forecast_decimal(latest),string(t.TargetWeek(latest),'dd-MMM-yyyy'));
        end
        parent.UserData=result; weeklyVasicekTheme(ancestor(parent,'figure'));
    end

    function clearPanel(message)
        for ax=axesList, cla(ax); title(ax,'Estimate rates to show rolling forecasts'); end
        summary.Text=message; parent.UserData=[];
    end
end

function [calendar,values]=calendarSeries(dates,input)
calendar=(dates(1):calweeks(1):dates(end))';
values=nan(numel(calendar),size(input,2)); [~,rows]=ismember(dates,calendar); values(rows,:)=input;
end

function ui = weeklyVasicekForecastPanel(parent,changed,theme)
% Past-only rate fits and their next-week errors live apart from the sample fit.
layout=uigridlayout(parent,[4 1]); layout.RowHeight={32,44,'1x',48};
controls=uigridlayout(layout,[1 6]); controls.Padding=[0 0 0 0];
controls.ColumnWidth={135,145,90,140,90,'1x'};
mode=uidropdown(controls,'Items',{'Rolling','Expanding'},'ValueChangedFcn',changed, ...
    'Tooltip','Rolling keeps the last W rates. Expanding keeps the start date and adds one week at a time.');
windowLabel=uilabel(controls,'Text','Window (weeks)');
training=uispinner(controls,'Limits',[10 5200],'Value',260,'Step',1,'RoundFractionalValues','on', ...
    'ValueChangedFcn',changed,'Tooltip','Use at least 10 weeks. In expanding mode this is the minimum before the first fit.');
uilabel(controls,'Text','RMSE window (weeks)');
errorWindow=uispinner(controls,'Limits',[2 5200],'Value',52,'Step',1,'RoundFractionalValues','on','ValueChangedFcn',changed);
hint=uilabel(controls,'WordWrap','on','Text','Pricing keeps the full-sample estimates.');
summary=uilabel(layout,'WordWrap','on','Tag','vasicek-metric');
charts=uigridlayout(layout,[2 3]); charts.RowHeight={'1x','1.2x'};
rbarAx=uiaxes(charts); thetaAx=uiaxes(charts); sigmaAx=uiaxes(charts);
predictionAx=uiaxes(charts); predictionAx.Layout.Row=2; predictionAx.Layout.Column=[1 2];
rmseAx=uiaxes(charts); rmseAx.Layout.Row=2; rmseAx.Layout.Column=3;
note=uilabel(layout,'WordWrap','on');
axesList=[rbarAx thetaAx sigmaAx predictionAx rmseAx];
ui=struct('Mode',mode,'TrainingWeeks',training,'ErrorWeeks',errorWindow,'Summary',summary,'Note',note, ...
    'RbarAxes',rbarAx,'ThetaAxes',thetaAx,'SigmaAxes',sigmaAx,'PredictionAxes',predictionAx, ...
    'RMSEAxes',rmseAx,'Update',@update,'Clear',@clearPanel);

    function update(model)
        result=model.RateForecast; t=result.Series; h=result.RMSEHistory;
        windowLabel.Text='Window (weeks)';
        hint.Text=sprintf('Each Friday uses the last %d weekly rates.',result.TrainingWeeks);
        if strcmp(result.Mode,'Expanding')
            windowLabel.Text='Minimum weeks';
            hint.Text=sprintf('Each fit starts on %s and adds one week.',string(t.OriginWeek(1),'dd MMM yyyy'));
        end
        [dates,values]=calendarSeries(t.OriginWeek,[100*t.Rbar_decimal,100*t.Theta_weekly,1e4*t.Sigma_weekly]);
        reference=[100*model.rbar,100*model.theta,1e4*model.sigma];
        hues=[theme.Violet; theme.Lambda; theme.Observed];
        labels={'Long-run rate (r̄)','Mean reversion (θ)','Shock size (σ)'};
        units={'Annual rate (%)','Gap closed / week (%)','Weekly shock (bp)'};
        formats={'%.3f%%','%.3f%%','%.2f bp'};
        for k=1:3
            ax=axesList(k); cla(ax);
            plot(ax,dates,values(:,k),'LineWidth',1.4,'Color',hues(k,:));
            hold(ax,'on');
            if any(isfinite(values(:,k))) && isfinite(reference(k))
                yline(ax,reference(k),'--','Color',theme.Reference);
                if sum(isfinite(values(:,k)))==1
                    scatter(ax,dates,values(:,k),18,hues(k,:),'filled');
                end
            end
            if k==1 && any(t.WasCapped)
                scatter(ax,t.OriginWeek(t.WasCapped),100*t.Rbar_decimal(t.WasCapped),10,theme.Model,'filled');
            end
            hold(ax,'off'); grid(ax,'on'); xlabel(ax,'Fit ending Friday'); ylabel(ax,units{k});
            latestValue='Unavailable';
            if isfinite(values(end,k)), latestValue=sprintf(formats{k},values(end,k)); end
            title(ax,sprintf('%s  |  %s',labels{k},latestValue));
        end
        hold(thetaAx,'on'); invalid=isfinite(t.Forecast_decimal) & ~t.StableMeanReversion;
        scatter(thetaAx,t.OriginWeek(invalid),100*t.Theta_weekly(invalid),12,theme.Model,'filled');
        yline(thetaAx,0,':','Color',theme.Reference); hold(thetaAx,'off');
        note.Text=sprintf(['Titles show the fit ending %s. Dashed lines above show the full sample used for pricing. ', ...
            'Orange dots on the long-run rate mark %d capped fits. Orange dots on mean reversion mark unstable fits, where the long-run rate is undefined.'], ...
            string(t.OriginWeek(end),'dd MMM yyyy'),sum(t.WasCapped));
        [dates,values]=calendarSeries(t.TargetWeek,100*[t.Actual_decimal,t.Forecast_decimal]);
        cla(predictionAx); plot(predictionAx,dates,values(:,1),'Color',theme.Observed,'LineWidth',1.4);
        hold(predictionAx,'on'); plot(predictionAx,dates,values(:,2),'--','Color',theme.Model,'LineWidth',1.3); hold(predictionAx,'off');
        grid(predictionAx,'on'); title(predictionAx,'Next-week rate | forecast made the week before');
        ylabel(predictionAx,'Annual rate (%)'); xlabel(predictionAx,'Week being predicted');
        legend(predictionAx,'Observed',[result.Mode ' forecast'],'Location','best');
        [dates,values]=calendarSeries(h.TargetWeek,[h.ModelRMSE_bp,h.LastRateRMSE_bp]);
        cla(rmseAx); plot(rmseAx,dates,values(:,1),'Color',theme.Model,'LineWidth',1.5); hold(rmseAx,'on');
        plot(rmseAx,dates,values(:,2),'--','Color',theme.Reference,'LineWidth',1.3); hold(rmseAx,'off');
        grid(rmseAx,'on'); title(rmseAx,sprintf('%d-week forecast RMSE',result.ErrorWeeks));
        ylabel(rmseAx,'RMSE (bp)'); xlabel(rmseAx,'Week being predicted');
        legend(rmseAx,[result.Mode ' fit'],'Last-rate rule','Location','best');
        if result.ScoredWeeks==0
            summary.Text=sprintf('No scored forecasts. At least %d weekly rates with variation and a next-week observation are needed.',result.TrainingWeeks);
        else
            summary.Text=sprintf(['Past-only forecasts: %d weeks | RMSE: %.2f bp | last-rate rule: %.2f bp | ', ...
                '%d of %d fitted windows lack stable mean reversion.'], ...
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
        summary.Text=message; note.Text=''; hint.Text=''; parent.UserData=[];
    end
end

function [calendar,values]=calendarSeries(dates,input)
calendar=(dates(1):calweeks(1):dates(end))';
values=nan(numel(calendar),size(input,2)); [~,rows]=ismember(dates,calendar); values(rows,:)=input;
end

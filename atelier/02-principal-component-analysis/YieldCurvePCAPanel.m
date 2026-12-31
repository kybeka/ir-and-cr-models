function ui = YieldCurvePCAPanel(parent,dataDir,outputDir)
% An embedded PCA view; its settings and results belong only to this tab.
fig=ancestor(parent,'figure'); theme=weeklyVasicekTheme;
layout=uigridlayout(parent,[2 3]); layout.ColumnWidth={300,'1x','1x'}; layout.RowHeight={'1x','1x'};
left=uigridlayout(layout,[12 1]); left.Layout.Row=[1 2];
left.RowHeight={18,28,30,54,54,54,32,32,64,20,'1x',64}; left.RowSpacing=8;
uilabel(left,'Text','Yield data');
source=uidropdown(left,'Items',{'FRED daily · comparison','GSW zero-coupon yields','FRED monthly'},'ItemsData',{'FRED daily','GSW','FRED'});
frequency=uidropdown(left,'Items',{'Daily','Monthly'},'Tooltip','The daily FRED comparison supports daily or month-end changes. Other sources remain monthly.');
range=uigridlayout(left,[2 2]); range.Padding=[0 0 0 0]; range.RowHeight={18,28}; range.RowSpacing=4;
uilabel(range,'Text','From date'); uilabel(range,'Text','To date');
from=uidatepicker(range,'Value',datetime(2000,1,3),'DisplayFormat','dd-MMM-yyyy');
to=uidatepicker(range,'Value',datetime(2026,11,6),'DisplayFormat','dd-MMM-yyyy');
modeGrid=uigridlayout(left,[2 1]); modeGrid.Padding=[0 0 0 0]; modeGrid.RowHeight={18,28};
uilabel(modeGrid,'Text','Analyse');
mode=uidropdown(modeGrid,'Items',{'Yield levels','Yield changes'},'ItemsData',[0 1],'Value',1);
dimensions=uigridlayout(left,[2 2]); dimensions.Padding=[0 0 0 0]; dimensions.RowHeight={18,28}; dimensions.RowSpacing=4;
uilabel(dimensions,'Text','Maximum maturity (years)'); uilabel(dimensions,'Text','Components to keep');
maximum=uispinner(dimensions,'Value',30,'Limits',[3 30],'Step',1,'RoundFractionalValues','on');
components=uispinner(dimensions,'Value',3,'Limits',[1 10],'Step',1,'RoundFractionalValues','on');
runButton=uibutton(left,'Text','Run PCA','Tag','vasicek-primary','ButtonPushedFcn',@runPCA);
saveButton=uibutton(left,'Text','Save PCA results','ButtonPushedFcn',@saveResults);
status=uilabel(left,'WordWrap','on'); uilabel(left,'Text','Reconstruction error by maturity');
fitTable=uitable(left,'ColumnName',{'Maturity','RMSE bp'},'ColumnWidth',{'110x','125x'},'RowName',{});
note=uilabel(left,'WordWrap','on','FontSize',12);
loadAx=uiaxes(layout); loadAx.Layout.Row=1; loadAx.Layout.Column=2;
varianceAx=uiaxes(layout); varianceAx.Layout.Row=1; varianceAx.Layout.Column=3;
historyGrid=uigridlayout(layout,[2 1]); historyGrid.Layout.Row=2; historyGrid.Layout.Column=[2 3]; historyGrid.RowHeight={28,'1x'};
historyChoice=uidropdown(historyGrid,'Items',{'PC1 · level','PC2 · slope','PC3 · curvature'},'ItemsData',1:3,'ValueChangedFcn',@drawHistory);
historyAx=uiaxes(historyGrid);
model=[]; dirty=true; factorColors=[theme.Observed;theme.Model;theme.Premium];
controls={source,from,to,mode,maximum,components,frequency};
for controlIndex=1:numel(controls), controls{controlIndex}.ValueChangedFcn=@markDirty; end
ui=struct('ModelHost',parent,'Source',source,'From',from,'To',to,'Mode',mode,'MaxMaturity',maximum, ...
    'Components',components,'Status',status,'Frequency',frequency,'LoadingsAxes',loadAx,'VarianceAxes',varianceAx, ...
    'HistoryAxes',historyAx,'HistoryChoice',historyChoice,'Run',@runPCA,'Save',@saveResults);
runPCA([],[]);

    function markDirty(~,~)
        upper=4;
        if strcmp(source.Value,'GSW')
            maximum.Enable='on'; upper=maximum.Value;
        elseif strcmp(source.Value,'FRED daily')
            maximum.Enable='on'; upper=sum([.25 .5 1 2 3 5 7 10 20 30]<=maximum.Value);
        else
            maximum.Enable='off';
        end
        if strcmp(source.Value,'FRED daily'), frequency.Enable='on';
        else, frequency.Value='Monthly'; frequency.Enable='off'; end
        components.Value=min(components.Value,upper); components.Limits=[1 upper];
        dirty=true; saveButton.Enable='off'; status.Text='Settings changed. Press Run PCA.';
        fitTable.Data={};
        for ax={loadAx,varianceAx,historyAx}, cla(ax{1}); title(ax{1},'Run PCA with the new settings'); end
    end

    function runPCA(~,~)
        runButton.Enable='off'; saveButton.Enable='off'; status.Text='Calculating the monthly components...'; drawnow;
        try
            settings=struct('Source',source.Value,'StartDate',from.Value,'EndDate',to.Value, ...
                'UseChanges',mode.Value,'MaxMaturity',maximum.Value,'Components',components.Value,'Frequency',frequency.Value);
            candidate=fitYieldCurvePCA(dataDir,settings); model=candidate; parent.UserData=model; dirty=false;
            cla(loadAx); hold(loadAx,'on');
            for componentIndex=1:3
                plot(loadAx,model.Maturities,model.Loadings(:,componentIndex),'o-','Color',factorColors(componentIndex,:),'LineWidth',1.7);
            end
            hold(loadAx,'off'); grid(loadAx,'on'); title(loadAx,'How each component weights the curve');
            xlabel(loadAx,'Years to maturity'); ylabel(loadAx,'Loading');
            legend(loadAx,'PC1 · level','PC2 · slope','PC3 · curvature','Location','best');
            cla(varianceAx); bar(varianceAx,100*model.Explained,'FaceColor',theme.Lambda); hold(varianceAx,'on');
            plot(varianceAx,1:numel(model.Explained),100*model.Cumulative,'o-','Color',theme.Model,'LineWidth',1.6);
            hold(varianceAx,'off'); grid(varianceAx,'on'); title(varianceAx,'Variation explained');
            xlabel(varianceAx,'Principal component'); ylabel(varianceAx,'Share (%)'); ylim(varianceAx,[0 105]);
            legend(varianceAx,'Each component','Cumulative','Location','best');
            fitTable.Data=[model.Labels',num2cell(model.RMSE_bp')]; drawHistory([],[]);
            status.Text=sprintf('%d %s observations | %d components explain %.3f%%\n%s to %s', ...
                numel(model.Dates),lower(model.Frequency),components.Value,100*model.Cumulative(components.Value), ...
                string(model.Dates(1),'MMM-yyyy'),string(model.Dates(end),'MMM-yyyy'));
            if strcmp(source.Value,'GSW')
                note.Text=sprintf('Monthly last values. The saved daily file ends %s; its final month may be partial.',string(model.AvailableTo,'dd-MMM-yyyy'));
            elseif strcmp(source.Value,'FRED daily')
                note.Text='Comparison PCA uses quoted yield changes. The N-Factor tab separately builds PCs from continuously compounded weekly yield levels.';
            else
                note.Text='FRED inputs are the supplied monthly Treasury series. Their maturities and sampling differ from the weekly Vasicek input.';
            end
            saveButton.Enable='on';
        catch err
            dirty=true; status.Text=['PCA not updated: ',err.message];
        end
        runButton.Enable='on'; weeklyVasicekTheme(fig); drawnow;
    end

    function drawHistory(~,~)
        if isempty(model) || dirty, return; end
        factorIndex=historyChoice.Value; cla(historyAx);
        dates=model.Dates; scores=model.Scores;
        if isfield(model,'LevelScores'), dates=model.LevelDates; scores=model.LevelScores; end
        plot(historyAx,dates,scores(:,factorIndex),'Color',factorColors(factorIndex,:),'LineWidth',1.5);
        grid(historyAx,'on'); title(historyAx,sprintf('PC%d over time | %.2f%% of variation',factorIndex,100*model.Explained(factorIndex)));
        xlabel(historyAx,'Observation date'); ylabel(historyAx,'Factor value (percentage points)'); weeklyVasicekTheme(fig);
    end

    function saveResults(~,~)
        if isempty(model) || dirty, status.Text='Run PCA with the current settings before saving.'; return; end
        saveButton.Enable='off';
        try
            if ~isfolder(outputDir), mkdir(outputDir); end
            stamp=string(datetime('now','TimeZone','Europe/Zurich'),'yyyyMMdd-HHmmss-SSS');
            [~,suffix]=fileparts(tempname(outputDir));
            folder=fullfile(outputDir,"pca-"+stamp+"-"+string(suffix)); mkdir(folder);
            originalTab=parent.Parent.SelectedTab;
            cleanup=onCleanup(@() restoreSelection(originalTab));
            parent.Parent.SelectedTab=parent; drawnow; pause(.15);
            monthly=array2timetable([model.Levels,model.Scores(:,1:3)],'RowTimes',model.Dates, ...
                'VariableNames',[strcat('y_',model.Labels),{'PC1_Level','PC2_Slope','PC3_Curvature'}]);
            filename='pca_monthly_matlab.csv';
            if strcmp(model.Frequency,'Daily'), filename='pca_daily_matlab.csv'; end
            writetimetable(monthly,fullfile(folder,filename));
            if isfield(model,'LevelScores')
                history=array2timetable(model.LevelScores(:,1:3),'RowTimes',model.LevelDates, ...
                    'VariableNames',{'PC1_Level','PC2_Slope','PC3_Curvature'});
                writetimetable(history,fullfile(folder,'pca_factor_levels.csv'));
            end
            loadings=array2table(model.Loadings(:,1:3),'VariableNames',{'Level','Slope','Curvature'},'RowNames',model.Labels);
            writetable(loadings,fullfile(folder,'pca_loadings_matlab.csv'),'WriteRowNames',true);
            writetable(table((1:numel(model.Explained))',100*model.Explained,100*model.Cumulative, ...
                'VariableNames',{'PC','Explained_pct','Cumulative_pct'}),fullfile(folder,'pca_variance.csv'));
            writetable(table(string(model.Labels)',model.RMSE_bp','VariableNames',{'Maturity','RMSE_bp'}),fullfile(folder,'pca_fit.csv'));
            writetable(struct2table(model.Settings,'AsArray',true),fullfile(folder,'settings.csv'));
            save(fullfile(folder,'model.mat'),'model');
            try
                exportapp(fig,fullfile(folder,'pca.png'));
            catch err
                if ~contains(err.message,'Export unsuccessful'), rethrow(err); end
                pause(.25); drawnow; exportapp(fig,fullfile(folder,'pca.png'));
            end
            setappdata(parent,'LastSavedRun',folder); status.Text='PCA results saved. Hover here for the folder path.';
            status.Tooltip=char(folder); clear cleanup;
        catch err
            status.Text=['Save did not finish: ',err.message];
        end
        saveButton.Enable='on';
    end

    function restoreSelection(tab)
        if isvalid(fig), parent.Parent.SelectedTab=tab; end
    end
end

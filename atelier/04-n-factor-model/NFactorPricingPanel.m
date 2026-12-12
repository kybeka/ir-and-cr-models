function ui = NFactorPricingPanel(parent,onPricingChanged,onSave)
% Estimate checked components of the constant risk-price vector.
theme=weeklyVasicekTheme; estimate=[]; selectedNames={'PC1'};
fixedByState=struct('ShortRate',0,'PC1',0,'PC2',0,'PC3',0);
layout=uigridlayout(parent,[1 2]); layout.ColumnWidth={360,'1x'}; layout.ColumnSpacing=16;
left=uigridlayout(layout,[11 1]); left.Padding=[8 8 8 8]; left.RowSpacing=8;
left.RowHeight={28,72,72,48,18,80,34,64,'1x',34,64};
uilabel(left,'Text','2. Choose which risks to price','FontSize',18,'Tag','vasicek-heading');
formula=uigridlayout(left,[2 1]); formula.Padding=[0 0 0 0]; formula.RowHeight={32,32}; formula.RowSpacing=4;
vector=uilabel(formula,'Interpreter','latex','FontSize',21,'Tag','vasicek-formula');
uilabel(formula,'Text','$\log P_t(n)=a_n+B_n^{\top}X_t$','Interpreter','latex','FontSize',19,'Tag','vasicek-formula');
checks=uigridlayout(left,[5 2]); checks.Padding=[0 0 0 0]; checks.RowSpacing=4; checks.ColumnWidth={'1x',88};
uilabel(checks,'Text','Estimate'); uilabel(checks,'Text','Fixed value');
riskChecks=cell(1,4); fixedInputs=cell(1,4);
for controlIndex=1:4
    riskChecks{controlIndex}=uicheckbox(checks,'ValueChangedFcn',@selectionChanged);
    fixedInputs{controlIndex}=uieditfield(checks,'numeric','Value',0,'ValueDisplayFormat','%.5g','ValueChangedFcn',@fixedChanged);
    fixedInputs{controlIndex}.Tooltip='Coefficient used when this lambda is unchecked. Checked lambdas are estimated instead.';
end
uilabel(left,'WordWrap','on','Text', ...
    'Tick to estimate. Untick to use the fixed value. The default fixes lambda 1 at zero and estimates lambda 2.');
uilabel(left,'Text','Maturities to fit (Ctrl/Cmd-click)');
calibrationMaturities=uilistbox(left,'Items',{'Estimate first'},'Multiselect','on','Enable','off','ValueChangedFcn',@pricingSettingsChanged);
fitButton=uibutton(left,'Text','Fit risk prices','Tag','vasicek-primary','ButtonPushedFcn',@runFit);
status=uilabel(left,'WordWrap','on','VerticalAlignment','top');
parameterTable=uitable(left,'ColumnName',{'Value / step','Estimated'},'ColumnWidth',{125,90},'ColumnEditable',false);
saveButton=uibutton(left,'Text','Save run','ButtonPushedFcn',onSave);
uilabel(left,'WordWrap','on','Text', ...
    'Constant risk prices (capital Lambda = 0). Shock order: short rate, then PCs. The level shock is measured after accounting for the short-rate shock.');
right=uigridlayout(layout,[3 2]); right.RowHeight={110,'1x','1x'}; right.RowSpacing=16;
top=uigridlayout(right,[2 1]); top.Layout.Column=[1 2]; top.RowHeight={30,70}; top.Padding=[0 0 0 0];
rollingControls=uigridlayout(top,[1 3]); rollingControls.Padding=[0 0 0 0]; rollingControls.ColumnWidth={'1x',170,110};
rolling=uicheckbox(rollingControls,'Text','Rolling lambda calibration','Value',false,'ValueChangedFcn',@pricingSettingsChanged);
uilabel(rollingControls,'Text','Window length (steps)');
window=uispinner(rollingControls,'Value',10,'Limits',[10 5200],'Step',1,'RoundFractionalValues','on','Enable','off', ...
    'ValueChangedFcn',@pricingSettingsChanged);
summary=uilabel(top,'WordWrap','on');
curveAx=uiaxes(right);
profileLayout=uigridlayout(right,[2 1]); profileLayout.RowHeight={28,'1x'}; profileLayout.Padding=[0 0 0 0];
profileChoice=uidropdown(profileLayout,'Items',{'No fitted lambda'},'ValueChangedFcn',@drawProfile);
profileAx=uiaxes(profileLayout);
history=uigridlayout(right,[2 1]); history.Layout.Column=[1 2]; history.RowHeight={28,'1x'}; history.Padding=[0 0 0 0];
maturityChoice=uidropdown(history,'Items',{'No fitted maturity'},'ValueChangedFcn',@drawHistory);
historyAx=uiaxes(history);
ui=struct('ModelHost',parent,'RiskChecks',{riskChecks},'FixedInputs',{fixedInputs},'VectorFormula',vector,'Parameters',parameterTable, ...
    'Status',status,'Summary',summary,'FitButton',fitButton,'Fit',@runFit,'SetEstimation',@setEstimation, ...
    'Clear',@clearEstimation,'Selection',@selection,'CurveAxes',curveAx,'ProfileAxes',profileAx, ...
    'HistoryAxes',historyAx,'ProfileChoice',profileChoice,'MaturityChoice',maturityChoice,'SaveButton',saveButton, ...
    'RollingLambda',rolling,'WindowWeeks',window,'CalibrationMaturities',calibrationMaturities);
clearEstimation;

    function setEstimation(candidate)
        estimate=candidate; clearPricing(false); updateControls;
        calibrationMaturities.Items=cellstr(compose('%gY',candidate.Data.PCA.Maturities));
        calibrationMaturities.Value=calibrationMaturities.Items;
    end

    function clearEstimation
        estimate=[]; clearPricing(false); updateControls;
    end

    function updateControls
        names={'ShortRate','PC1'};
        if ~isempty(estimate), names=estimate.Data.StateNames; end
        K=numel(names); heights=repmat({0},1,5); heights{1}=18; heights(2:K+1)={28};
        checks.RowHeight=heights; rows=left.RowHeight; rows{3}=34+28*K; left.RowHeight=rows;
        labels=cell(1,K); entries=cell(1,K);
        for j=1:4
            riskChecks{j}.Visible='off'; riskChecks{j}.Enable='off'; fixedInputs{j}.Visible='off'; fixedInputs{j}.Enable='off';
            if j>K, continue; end
            riskChecks{j}.Visible='on'; fixedInputs{j}.Visible='on';
            if ~isempty(estimate), riskChecks{j}.Enable='on'; end
            if ~isfield(fixedByState,names{j}), fixedByState.(names{j})=0; end
            label=stateLabel(names{j}); labels{j}=sprintf('λ%d',j);
            riskChecks{j}.Text=sprintf('λ%d · %s',j,label);
            riskChecks{j}.Value=ismember(names{j},selectedNames); fixedInputs{j}.Value=fixedByState.(names{j});
            entries{j}=sprintf('%.5g',fixedInputs{j}.Value);
            if ~isempty(estimate) && ~riskChecks{j}.Value, fixedInputs{j}.Enable='on'; end
            if riskChecks{j}.Value, entries{j}=sprintf('\\lambda_{%d}',j); end
        end
        vector.Text=sprintf('$\\lambda=(%s)^{\\top}$',strjoin(entries,',\\ '));
        parameterTable.RowName=labels; values=repmat({'Not fitted'},K,1); free=false(K,1);
        step='step'; if ~isempty(estimate), step=riskStep(estimate.Data.Delta); end
        parameterTable.ColumnName={['Value / ',step],'Estimated'};
        for j=1:K
            free(j)=riskChecks{j}.Value;
            if ~free(j), values{j}=fixedInputs{j}.Value; end
        end
        if isempty(parent.UserData), parameterTable.Data=[values,num2cell(free)]; end
        fitButton.Enable='off'; saveButton.Enable='off';
        if isempty(estimate)
            status.Text='Estimate PCA + VAR first. Then fit the selected risk prices here.';
        elseif ~ismember(estimate.Settings.Source,{'GSW','FRED daily'})
            status.Text='Use GSW yields for zero-coupon pricing. The supplied FRED series remain available for PCA and VAR estimation.';
        elseif ~strcmp(names{1},'ShortRate')
            status.Text='Include the 1-month short rate in Estimation to use the handout''s first-state pricing rule.';
        else
            fitButton.Enable='on';
            if isempty(parent.UserData), status.Text='VAR estimates are fixed. Press Fit risk prices to estimate the checked lambdas.'; end
        end
        if ~isempty(estimate), saveButton.Enable='on'; end
        calibrationMaturities.Enable=fitButton.Enable;
    end

    function tableValue=selection
        names={'ShortRate','PC1'};
        if ~isempty(estimate), names=estimate.Data.StateNames; end
        free=ismember(names,selectedNames)'; fixed=zeros(numel(names),1);
        for j=1:numel(names), fixed(j)=fixedByState.(names{j}); end
        tableValue=table((1:numel(names))',string(names(:)),free,fixed, ...
            'VariableNames',{'LambdaIndex','State','Estimated','FixedValue'});
    end

    function selectionChanged(~,~)
        if isempty(estimate), return; end
        names=estimate.Data.StateNames; checked=false(1,numel(names));
        for j=1:numel(names)
            checked(j)=riskChecks{j}.Value;
        end
        selectedNames=[selectedNames(~ismember(selectedNames,names)),names(checked)];
        clearPricing(true); updateControls;
    end

    function fixedChanged(~,~)
        if isempty(estimate), return; end
        names=estimate.Data.StateNames;
        for j=1:numel(names), fixedByState.(names{j})=fixedInputs{j}.Value; end
        clearPricing(true); updateControls;
    end

    function pricingSettingsChanged(~,~)
        if rolling.Value, window.Enable='on'; else, window.Enable='off'; end
        clearPricing(true); updateControls;
    end

    function runFit(~,~)
        if isempty(estimate), updateControls; return; end
        fitButton.Enable='off'; clearPricing(false); status.Text='Fitting the checked risk prices...'; drawnow;
        try
            assert(ismember(estimate.Settings.Source,{'GSW','FRED daily'}),'Choose GSW or the daily FRED comparison for pricing.');
            assert(strcmp(estimate.Data.StateNames{1},'ShortRate'),'Include the 1-month short rate in the state vector before pricing.');
            mask=selection; d=estimate.Data; v=estimate.VAR;
            included=ismember(cellstr(compose('%gY',d.PCA.Maturities)),calibrationMaturities.Value);
            options=struct('RollingLambda',rolling.Value,'WindowWeeks',window.Value,'CalibrationMask',included,'Dates',d.Dates);
            candidate=fitNFactorRiskPrices(v.A,v.B,v.Omega,d.States,d.PCA.Maturities,d.PCA.Levels/100,d.Delta,mask.Estimated,mask.FixedValue,options);
            candidate.Dates=d.Dates(candidate.Rows); candidate.StateNames=d.StateNames; candidate.Selection=mask;
            parent.UserData=candidate;
            parameterTable.Data=[num2cell(candidate.MeanLambda),num2cell(candidate.FreeMask)];
            step=riskStep(candidate.Delta);
            status.Text=sprintf('Fitting lambda %s | RMSE %.3f bp\nValues per %s; rolling mode shows their mean.', ...
                strjoin(string(find(candidate.FreeMask))',', '),candidate.YieldRMSE,step);
            summary.Text=sprintf(['%s | %d dates x %d maturities | %s to %s\n', ...
                'Step: 1 %s | Applied VAR held fixed | Design condition: %.3g | In-sample fit'], ...
                candidate.Method,numel(candidate.Dates),numel(candidate.Maturities),string(candidate.Dates(1),'dd-MMM-yyyy'), ...
                string(candidate.Dates(end),'dd-MMM-yyyy'),step,candidate.DesignCondition);
            cla(curveAx); plot(curveAx,candidate.Maturities,100*mean(candidate.ObservedYields,1),'o-','Color',theme.Observed,'LineWidth',1.6);
            hold(curveAx,'on'); plot(curveAx,candidate.Maturities,100*mean(candidate.ModelYields,1),'s-','Color',theme.Model,'LineWidth',1.6);
            hold(curveAx,'off'); grid(curveAx,'on'); title(curveAx,'Average yield curve'); xlabel(curveAx,'Years to maturity'); ylabel(curveAx,'Annual yield (%)');
            legend(curveAx,'Observed yields','Model','Location','best');
            maturityChoice.ItemsData=[]; maturityChoice.Items=cellstr(compose('%g-year yield',candidate.Maturities));
            maturityChoice.ItemsData=1:numel(candidate.Maturities); [~,nearTen]=min(abs(candidate.Maturities-10)); maturityChoice.Value=nearTen;
            maturityChoice.Enable='on';
            profileChoice.ItemsData=[];
            if candidate.RollingLambda
                profileChoice.Items={'Rolling lambdas'}; profileChoice.ItemsData=1; profileChoice.Value=1; profileChoice.Enable='off';
            elseif isempty(candidate.ProfileIndices)
                profileChoice.Items={'No free lambdas'}; profileChoice.ItemsData=1; profileChoice.Value=1; profileChoice.Enable='off';
            else
                profileChoice.Items=cellstr(compose('lambda %d profile',candidate.ProfileIndices));
                profileChoice.ItemsData=1:numel(candidate.ProfileIndices); profileChoice.Value=1; profileChoice.Enable='on';
            end
            drawHistory([],[]); drawProfile([],[]); onPricingChanged(candidate);
        catch err
            clearPricing(true); status.Text=['Pricing not updated: ',err.message];
        end
        updateControls; weeklyVasicekTheme(ancestor(parent,'figure'));
    end

    function drawHistory(~,~)
        f=parent.UserData; if isempty(f), return; end
        j=maturityChoice.Value; cla(historyAx);
        plot(historyAx,f.Dates,100*f.ObservedYields(:,j),'Color',theme.Observed,'LineWidth',1.2); hold(historyAx,'on');
        plot(historyAx,f.Dates,100*f.ModelYields(:,j),'Color',theme.Model,'LineWidth',1.2); hold(historyAx,'off');
        grid(historyAx,'on'); title(historyAx,sprintf('%g-year yield | in-sample RMSE %.3f bp',f.Maturities(j),f.FitTable.RMSE_bp(j)));
        ylabel(historyAx,'Annual yield (%)'); xlabel(historyAx,'Period'); legend(historyAx,'Observed yields','Model','Location','best');
    end

    function drawProfile(~,~)
        f=parent.UserData; if isempty(f), return; end
        cla(profileAx);
        if f.RollingLambda
            columns=find(f.FreeMask); colors=lines(max(1,numel(columns))); hold(profileAx,'on');
            for j=1:numel(columns)
                k=columns(j); plot(profileAx,f.Dates,f.AppliedLambda(:,k),'Color',colors(j,:),'LineWidth',1.4);
                yline(profileAx,f.MeanLambda(k),'--','Color',colors(j,:),'HandleVisibility','off');
            end
            hold(profileAx,'off'); grid(profileAx,'on');
            title(profileAx,sprintf('Rolling lambdas | %d-step windows; dashed means',f.WindowWeeks));
            ylabel(profileAx,'Risk price / step'); xlabel(profileAx,'Window end');
            if ~isempty(columns), legend(profileAx,cellstr(compose('lambda %d',columns)),'Location','best'); end
            return;
        end
        if isempty(f.ProfileIndices), title(profileAx,'All lambdas use fixed coefficients'); return; end
        j=profileChoice.Value; k=f.ProfileIndices(j);
        plot(profileAx,f.ProfileGrids(:,j),f.ProfileRMSE(:,j),'Color',theme.Lambda,'LineWidth',1.7);
        xline(profileAx,f.Lambda(k),'--','Color',theme.Reference); grid(profileAx,'on');
        xlabel(profileAx,sprintf('\\lambda_%d (per model step)',k)); ylabel(profileAx,'Yield RMSE (bp)');
        title(profileAx,'Other coefficients held fixed');
    end

    function clearPricing(notify)
        parent.UserData=[]; parameterTable.Data={};
        for chart={curveAx,profileAx,historyAx}
            cla(chart{1}); legend(chart{1},'off'); title(chart{1},'Fit risk prices to show results');
        end
        maturityChoice.ItemsData=[]; maturityChoice.Items={'No fitted maturity'};
        profileChoice.ItemsData=[]; profileChoice.Items={'No fitted lambda'};
        maturityChoice.Enable='off'; profileChoice.Enable='off';
        summary.Text='Choose risks and fitting maturities. Rolling windows refit lambda only; PCA, A, B and Omega stay fixed. These are historical fits.';
        if notify, onPricingChanged([]); end
    end
end

function name=riskStep(Delta)
name='step';
if abs(Delta-1/52)<1e-12, name='week'; elseif abs(Delta-1/12)<1e-12, name='month'; end
end

function label=stateLabel(name)
switch name
    case 'ShortRate', label='Short rate (1M)';
    case 'PC1', label='PC1 (level)';
    case 'PC2', label='PC2 (slope)';
    case 'PC3', label='PC3 (curvature)';
    otherwise, label=name;
end
end

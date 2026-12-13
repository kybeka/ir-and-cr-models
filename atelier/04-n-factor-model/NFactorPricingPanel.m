function ui = NFactorPricingPanel(parent,onPricingChanged,onSave)
% Select constant prices or the handout's diagonal state-dependent prices.
theme=weeklyVasicekTheme; estimate=[]; selectedNames={'PC1'};
fixedByState=struct('ShortRate',0,'PC1',0,'PC2',0,'PC3',0);
stateSelectedNames={'PC1'}; fixedSlopes=struct('ShortRate',0,'PC1',0,'PC2',0,'PC3',0);
layout=uigridlayout(parent,[1 2]); layout.ColumnWidth={360,'1x'}; layout.ColumnSpacing=16;
left=uigridlayout(layout,[13 1]); left.Padding=[8 8 8 8]; left.RowSpacing=8; left.Scrollable='on';
left.RowHeight={28,30,72,72,48,0,18,80,34,76,110,34,84};
uilabel(left,'Text','2. Choose which risks to price','FontSize',18,'Tag','vasicek-heading');
specification=uidropdown(left,'Items',{'Constant risk prices','State dependent (diagonal Lambda)'}, ...
    'ItemsData',{'Constant','State dependent'},'ValueChangedFcn',@pricingSettingsChanged);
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
    'Tick to estimate the intercept lambda0. Untick to use its fixed value. The default prices the PC1 shock.');
stateTable=uitable(left,'ColumnName',{'State','Estimate slope','Fixed slope'},'ColumnWidth',{80,110,100}, ...
    'ColumnEditable',[false true true],'ColumnFormat',{'char','logical','numeric'}, ...
    'CellEditCallback',@stateSlopesChanged,'RowName',{},'Visible','off');
uilabel(left,'Text','Maturities to fit (Ctrl/Cmd-click)');
calibrationMaturities=uilistbox(left,'Items',{'Estimate first'},'Multiselect','on','Enable','off','ValueChangedFcn',@pricingSettingsChanged);
fitButton=uibutton(left,'Text','Fit risk prices','Tag','vasicek-primary','ButtonPushedFcn',@runFit);
status=uilabel(left,'WordWrap','on','VerticalAlignment','top');
parameterTable=uitable(left,'ColumnName',{'Value / step','Estimated'},'ColumnWidth',{125,90},'ColumnEditable',false);
saveButton=uibutton(left,'Text','Save run','ButtonPushedFcn',onSave);
specificationNote=uilabel(left,'WordWrap','on','Text', ...
    'Constant risk prices (capital Lambda = 0). Shock order: short rate, then PCs. The level shock is measured after accounting for the short-rate shock.');
right=uigridlayout(layout,[3 2]); right.RowHeight={110,'1x','1x'}; right.RowSpacing=16;
top=uigridlayout(right,[2 1]); top.Layout.Column=[1 2]; top.RowHeight={30,70}; top.Padding=[0 0 0 0];
rollingControls=uigridlayout(top,[1 3]); rollingControls.Padding=[0 0 0 0]; rollingControls.ColumnWidth={'1x',170,110};
rolling=uicheckbox(rollingControls,'Text','Rolling lambda calibration','Value',false,'ValueChangedFcn',@pricingSettingsChanged);
uilabel(rollingControls,'Text','Window length (steps)');
window=uispinner(rollingControls,'Value',10,'Limits',[10 5200],'Step',1,'RoundFractionalValues','on','Enable','off', ...
    'ValueChangedFcn',@pricingSettingsChanged);
summary=uilabel(top,'WordWrap','on');
curveLayout=uigridlayout(right,[2 1]); curveLayout.RowHeight={28,'1x'}; curveLayout.Padding=[0 0 0 0];
curveChoice=uidropdown(curveLayout,'Items',{'Yield curve','One-step forward rates'},'ValueChangedFcn',@drawCurve);
curveAx=uiaxes(curveLayout);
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
    'RollingLambda',rolling,'WindowWeeks',window,'CalibrationMaturities',calibrationMaturities, ...
    'RiskPriceModel',specification,'StatePriceTable',stateTable,'StateSelection',@stateSelection,'CurveChoice',curveChoice);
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
        checks.RowHeight=heights; rows=left.RowHeight; rows{4}=34+28*K;
        stateDependent=strcmp(specification.Value,'State dependent');
        rows{6}=0; stateTable.Visible='off';
        if stateDependent, rows{6}=42+25*K; stateTable.Visible='on'; end
        left.RowHeight=rows;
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
        if stateDependent, vector.Text='$\lambda_t=\lambda^0+\Lambda X_t$'; end
        slopeValues=cell(K,3);
        for j=1:K, slopeValues(j,:)={stateLabel(names{j}),ismember(names{j},stateSelectedNames),fixedSlopes.(names{j})}; end
        stateTable.Data=slopeValues;
        if stateDependent
            specificationNote.Text='Each slope multiplies its own annual-decimal state. Rolling windows refit lambda0 only; the fitted diagonal Lambda stays fixed. Shock order: short rate, then PCs.';
            rolling.Text='Rolling lambda0 intercepts';
        else
            specificationNote.Text='Constant risk prices: capital Lambda = 0. Shock order: short rate, then PCs. The PC1 shock is measured after accounting for the short-rate shock.';
            rolling.Text='Rolling lambda calibration';
        end
        parameterTable.RowName=labels; values=repmat({'Not fitted'},K,1); free=false(K,1);
        step='step'; if ~isempty(estimate), step=riskStep(estimate.Data.Delta); end
        if stateDependent
            parameterTable.ColumnName={'lambda0','Mean lambda_t','State slope'};
            parameterTable.ColumnWidth={100,115,100};
        else
            parameterTable.ColumnName={['Value / ',step],'Estimated'};
            parameterTable.ColumnWidth={125,90};
        end
        for j=1:K
            free(j)=riskChecks{j}.Value;
            if ~free(j), values{j}=fixedInputs{j}.Value; end
        end
        if isempty(parent.UserData)
            if stateDependent, parameterTable.Data=[values,values,repmat({'Not fitted'},K,1)];
            else, parameterTable.Data=[values,num2cell(free)]; end
        end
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

    function tableValue=stateSelection
        names={'ShortRate','PC1'};
        if ~isempty(estimate), names=estimate.Data.StateNames; end
        free=ismember(names,stateSelectedNames)'; fixed=zeros(numel(names),1);
        for j=1:numel(names), fixed(j)=fixedSlopes.(names{j}); end
        tableValue=table(string(names(:)),free,fixed,'VariableNames',{'State','Estimated','FixedSlope'});
    end

    function stateSlopesChanged(~,~)
        if isempty(estimate), return; end
        names=estimate.Data.StateNames; values=stateTable.Data;
        try
            for j=1:numel(names), validateattributes(values{j,3},{'numeric'},{'scalar','real','finite'}); end
            stateSelectedNames=names(cellfun(@logical,values(:,2)));
            for j=1:numel(names), fixedSlopes.(names{j})=values{j,3}; end
            clearPricing(true); updateControls;
        catch error
            updateControls; status.Text=['Slope not changed: ',error.message];
        end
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
            options.StateDependent=strcmp(specification.Value,'State dependent'); slopes=stateSelection;
            options.StateFreeMask=slopes.Estimated; options.FixedStatePrices=slopes.FixedSlope;
            candidate=fitNFactorRiskPrices(v.A,v.B,v.Omega,d.States,d.PCA.Maturities,d.PCA.Levels/100,d.Delta,mask.Estimated,mask.FixedValue,options);
            candidate.Dates=d.Dates(candidate.Rows); candidate.StateNames=d.StateNames; candidate.Selection=mask;
            candidate.StateSelection=slopes;
            parent.UserData=candidate;
            if options.StateDependent
                parameterTable.Data=[num2cell(candidate.Lambda0),num2cell(candidate.MeanLambda), ...
                    num2cell(diag(candidate.StatePriceMatrix))];
            else
                parameterTable.Data=[num2cell(candidate.MeanLambda),num2cell(candidate.FreeMask)];
            end
            step=riskStep(candidate.Delta);
            status.Text=sprintf('Fitting lambda %s | RMSE %.3f bp\nValues per %s; rolling mode shows their mean.', ...
                strjoin(string(find(candidate.FreeMask))',', '),candidate.YieldRMSE,step);
            summary.Text=sprintf(['%s | %d dates x %d maturities | %s to %s\n', ...
                'Step: 1 %s | Applied VAR held fixed | Design condition: %.3g | In-sample fit'], ...
                candidate.Method,numel(candidate.Dates),numel(candidate.Maturities),string(candidate.Dates(1),'dd-MMM-yyyy'), ...
                string(candidate.Dates(end),'dd-MMM-yyyy'),step,candidate.DesignCondition);
            drawCurve([],[]);
            maturityChoice.ItemsData=[]; maturityChoice.Items=cellstr(compose('%g-year yield',candidate.Maturities));
            maturityChoice.ItemsData=1:numel(candidate.Maturities); [~,nearTen]=min(abs(candidate.Maturities-10)); maturityChoice.Value=nearTen;
            maturityChoice.Enable='on';
            profileChoice.ItemsData=[];
            if candidate.RollingLambda
                profileChoice.Items={'Rolling lambdas'}; profileChoice.ItemsData=1; profileChoice.Value=1; profileChoice.Enable='off';
            elseif candidate.StateDependent && isempty(candidate.ProfileIndices)
                profileChoice.Items={'State-dependent market prices'}; profileChoice.ItemsData=1; profileChoice.Value=1; profileChoice.Enable='off';
            elseif isempty(candidate.ProfileIndices)
                profileChoice.Items={'No intercept profile'}; profileChoice.ItemsData=1; profileChoice.Value=1; profileChoice.Enable='off';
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

    function drawCurve(~,~)
        f=parent.UserData; if isempty(f), return; end
        cla(curveAx); legend(curveAx,'off');
        if strcmp(curveChoice.Value,'One-step forward rates')
            plot(curveAx,f.Maturities,100*mean(f.ForwardRates,1),'o-','Color',theme.Reference,'LineWidth',1.6);
            title(curveAx,'One-step forwards ending at each maturity');
            legend(curveAx,'Model forward','Location','best');
        else
            plot(curveAx,f.Maturities,100*mean(f.ObservedYields,1),'o-','Color',theme.Observed,'LineWidth',1.6);
            hold(curveAx,'on'); plot(curveAx,f.Maturities,100*mean(f.ModelYields,1),'s-','Color',theme.Model,'LineWidth',1.6); hold(curveAx,'off');
            title(curveAx,'Average yield curve'); legend(curveAx,'Observed yields','Model','Location','best');
        end
        grid(curveAx,'on'); xlabel(curveAx,'Years to maturity'); ylabel(curveAx,'Annual rate (%)');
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
        if f.RollingLambda || (f.StateDependent && isempty(f.ProfileIndices))
            shown=f.FreeMask;
            if f.StateDependent, shown=shown | f.StateFreeMask | any(f.StatePriceMatrix~=0,2); end
            columns=find(shown); colors=lines(max(1,numel(columns))); hold(profileAx,'on');
            for j=1:numel(columns)
                k=columns(j); plot(profileAx,f.Dates,f.AppliedLambda(:,k),'Color',colors(j,:),'LineWidth',1.4);
                yline(profileAx,f.MeanLambda(k),'--','Color',colors(j,:),'HandleVisibility','off');
            end
            hold(profileAx,'off'); grid(profileAx,'on');
            if f.StateDependent
                title(profileAx,'State-dependent market prices; dashed means');
            else
                title(profileAx,sprintf('Rolling lambdas | %d-step windows; dashed means',f.WindowWeeks));
            end
            ylabel(profileAx,'Risk price / step'); xlabel(profileAx,'Window end');
            if ~isempty(columns), legend(profileAx,cellstr(compose('lambda %d',columns)),'Location','best'); end
            return;
        end
        if isempty(f.ProfileIndices), title(profileAx,'No free intercept profile'); return; end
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

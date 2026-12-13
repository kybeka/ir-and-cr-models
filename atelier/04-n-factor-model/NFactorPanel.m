function ui = NFactorPanel(parent,dataDir,outputDir,pcaUI)
% Keep physical estimation and risk-price calibration as separate steps.
project=fileparts(fileparts(fileparts(mfilename('fullpath'))));
if nargin<2, dataDir=fullfile(project,'data','raw'); end
if nargin<3, outputDir=fullfile(project,'results','generated','n-factor','runs'); end
if nargin<4, pcaUI=[]; end
addpath(fullfile(project,'atelier','02-principal-component-analysis'));
fig=ancestor(parent,'figure'); theme=weeklyVasicekTheme;
root=uigridlayout(parent,[2 1]); root.Padding=[12 12 12 12]; root.RowHeight={32,'1x'};
status=uilabel(root,'FontSize',14,'Tag','vasicek-heading');
tabs=uitabgroup(root);
estimation=uitab(tabs,'Title','Estimation'); pricing=uitab(tabs,'Title','Pricing');
premium=uitab(tabs,'Title','Term premium'); volatility=uitab(tabs,'Title','Volatility');
body=uigridlayout(estimation,[1 2]); body.ColumnWidth={360,'1x'}; body.ColumnSpacing=16;
left=uigridlayout(body,[14 1]); left.Padding=[8 8 8 8]; left.RowSpacing=8;
left.RowHeight={30,68,54,54,54,30,32,32,40,54,34,34,24,'1x'};
uilabel(left,'Text','1. Estimate the factor dynamics','FontSize',18,'Tag','vasicek-heading');
formula=uigridlayout(left,[2 1]); formula.Padding=[0 0 0 0]; formula.RowHeight={30,30};
uilabel(formula,'Text','$X_{t+1}=A+B X_t+u_{t+1}$','Interpreter','latex','FontSize',19,'Tag','vasicek-formula');
uilabel(formula,'Text','$u_{t+1}\sim\mathcal{N}(0,\Omega)$','Interpreter','latex','FontSize',19,'Tag','vasicek-formula');
choices=twoFields(left,'Yield data','Observation frequency');
source=uidropdown(choices,'Items',{'FRED daily · comparison','GSW zero-coupon','FRED monthly'}, ...
    'ItemsData',{'FRED daily','GSW','FRED'});
frequency=uidropdown(choices,'Items',{'Weekly Friday','Monthly'});
range=twoFields(left,'From period','To period');
from=uidatepicker(range,'Value',datetime(2001,8,3),'DisplayFormat','dd-MMM-yyyy');
to=uidatepicker(range,'Value',datetime(2026,11,6),'DisplayFormat','dd-MMM-yyyy');
dimensions=twoFields(left,'Principal components','GSW maximum years');
components=uispinner(dimensions,'Value',1,'Limits',[1 3],'Step',1,'RoundFractionalValues','on');
maximum=uispinner(dimensions,'Value',10,'Limits',[3 30],'Step',1,'RoundFractionalValues','on');
estimator=uidropdown(left,'Items',{'Plain OLS','Anchored OLS'},'Tooltip', ...
    'Anchored OLS fixes the long-run state means to the sample means before estimating B.');
includeShort=uicheckbox(left,'Text','Include 1-month short rate (DGS1MO)','Value',true);
copyButton=uibutton(left,'Text','Use PCA tab settings','ButtonPushedFcn',@copyPCA);
if isempty(pcaUI), copyButton.Enable='off'; end
capCheck=uicheckbox(left,'Text','Cap |eigenvalue| above 0.999','Value',true,'ValueChangedFcn',@capChanged);
capCheck.Tooltip='After OLS, preserve each affected root''s sign or complex angle. Refit the intercept and residual covariance for the adjusted B.';
viewGroup=uigridlayout(left,[2 1]); viewGroup.Padding=[0 0 0 0]; viewGroup.RowHeight={18,28};
uilabel(viewGroup,'Text','Results to display');
fitView=uidropdown(viewGroup,'Items',{'Applied fit','Original OLS'},'ValueChangedFcn',@drawResults);
runButton=uibutton(left,'Text','Estimate PCA + VAR','Tag','vasicek-primary','ButtonPushedFcn',@runEstimation);
saveButton=uibutton(left,'Text','Save estimates','Enable','off','ButtonPushedFcn',@saveResults);
uilabel(left,'Text','Rate and factor units','Tag','vasicek-heading');
uilabel(left,'WordWrap','on','VerticalAlignment','top','Text', ...
    'Internal rates: annual decimals. PC plots: percentage points. See Sample dates for the matched source days.');
views=uitabgroup(body);
coefficientTab=uitab(views,'Title','Coefficients'); eigenTab=uitab(views,'Title','Eigenvalues');
fitTab=uitab(views,'Title','Fit diagnostics'); pcaTab=uitab(views,'Title','PCA factors');
auditTab=uitab(views,'Title','Sample dates');
coefficients=uigridlayout(coefficientTab,[3 2]); coefficients.RowHeight={86,180,'1x'};
coefficientDetail=uilabel(coefficients,'WordWrap','on'); coefficientDetail.Layout.Column=[1 2];
summaryPanel=uipanel(coefficients,'Title','Intercept, stationary mean and shocks'); summaryPanel.Layout.Column=[1 2];
summaryLayout=uigridlayout(summaryPanel,[1 1]);
summaryTable=uitable(summaryLayout,'ColumnName',{'A (bp/step)','Long-run (% / pp)','Mean SE (pp)','Shock (bp/step)','Fit RMSE (bp)'}, ...
    'ColumnWidth',{125,130,110,135,125},'ColumnEditable',false);
bPanel=uipanel(coefficients,'Title','Transition B | dimensionless');
bTable=uitable(uigridlayout(bPanel,[1 1]),'ColumnEditable',false);
omegaPanel=uipanel(coefficients,'Title','Shock covariance Omega | bp squared / step');
omegaTable=uitable(uigridlayout(omegaPanel,[1 1]),'ColumnEditable',false);
spectral=uigridlayout(eigenTab,[3 2]); spectral.RowHeight={96,220,'1x'}; spectral.ColumnWidth={'1.35x','1x'};
transitionDetail=uilabel(spectral,'WordWrap','on'); transitionDetail.Layout.Column=[1 2];
transitionTable=uitable(spectral,'ColumnName', ...
    {'Original root','Magnitude','Applied root','Magnitude','Capped'}, ...
    'ColumnWidth',{150,80,150,80,90},'ColumnEditable',false,'RowName',{},'Visible','off');
rootAx=uiaxes(spectral);
vPanel=uipanel(spectral,'Title','Eigenvectors V'); vTable=uitable(uigridlayout(vPanel,[1 1]),'ColumnEditable',false);
dPanel=uipanel(spectral,'Title','Eigenvalues D'); dTable=uitable(uigridlayout(dPanel,[1 1]),'ColumnEditable',false);
fitLayout=uigridlayout(fitTab,[3 1]); fitLayout.RowHeight={30,'1x','1x'};
stateChoice=uidropdown(fitLayout,'Items',{'Run estimation first'},'ValueChangedFcn',@drawFit);
fitAx=uiaxes(fitLayout); residualAx=uiaxes(fitLayout);
pcaLayout=uigridlayout(pcaTab,[3 1]); pcaLayout.RowHeight={62,'1x','1x'};
pcaDetail=uilabel(pcaLayout,'WordWrap','on'); loadAx=uiaxes(pcaLayout); scoreAx=uiaxes(pcaLayout);
auditLayout=uigridlayout(auditTab,[2 1]); auditLayout.RowHeight={220,'1x'};
sampleDetail=uilabel(auditLayout,'WordWrap','on','VerticalAlignment','top');
dateTable=uitable(auditLayout,'ColumnEditable',false,'RowName',{});
pricingUI=NFactorPricingPanel(pricing,@pricingChanged,@saveResults);
[premiumLayout,premiumDetail]=stage(premium,'3. Separate the rate component and term premium', ...
    {'$TP_t(n)=y_t^{\mathrm{model}}(n)-q_t(n)$';'$q_t(n)=-\frac{\alpha_n+\beta_n^{\top}X_t}{n\Delta}$'}, ...
    'Fit risk prices first. The rate component uses the same states and covariance with all risk prices set to zero.');
premiumLayout.RowHeight={34,112,62,'1x'};
premiumViews=uitabgroup(premiumLayout); premiumViews.Layout.Row=4;
splitTab=uitab(premiumViews,'Title','Yield split'); componentsTab=uitab(premiumViews,'Title','By factor · handout 3.3');
premiumBottom=uigridlayout(splitTab,[1 2]); premiumBottom.ColumnWidth={'1x',510};
premiumAxes=uiaxes(premiumBottom);
premiumTable=uitable(premiumBottom,'ColumnName',{'Years','Model (%)','Rate (% / year)','Premium (bp)','Fit gap (bp)'}, ...
    'ColumnWidth',{60,95,110,100,100},'ColumnEditable',false,'RowName',{});
componentLayout=uigridlayout(componentsTab,[3 1]); componentLayout.RowHeight={34,52,'1x'};
componentControls=uigridlayout(componentLayout,[1 2]); componentControls.Padding=[0 0 0 0];
componentDate=uidropdown(componentControls,'Items',{'Fit pricing first'},'ValueChangedFcn',@drawFactorBreakdown);
componentMaturity=uidropdown(componentControls,'Items',{'Fit pricing first'},'ValueChangedFcn',@drawFactorBreakdown);
componentNote=uilabel(componentLayout,'WordWrap','on','Text', ...
    'q = constant + sum of state contributions. TP = constant + sum of state contributions. Choose a date or sample average. All table values are annual basis points.');
componentResults=uigridlayout(componentLayout,[1 2]); componentResults.ColumnWidth={'1x','1.2x'}; componentResults.Padding=[0 0 0 0];
componentTable=uitable(componentResults,'ColumnName',{'Component','Rate (bp)','Premium (bp)','Combined (bp)'}, ...
    'ColumnWidth',{120,100,100,100},'ColumnEditable',false,'RowName',{});
componentAxes=uiaxes(componentResults);
layout=uigridlayout(volatility,[1 2]); layout.ColumnWidth={420,'1x'}; layout.ColumnSpacing=20;
volLeft=uigridlayout(layout,[5 1]); volLeft.RowHeight={28,64,136,64,'1x'}; volLeft.Padding=[0 0 0 0];
uilabel(volLeft,'Text','4. Volatility across maturities','FontSize',18,'Tag','vasicek-heading');
uilabel(volLeft,'WordWrap','on','Text', ...
    ['A curve across maturities can exist. With fixed parameters in this Gaussian model, ', ...
    'each maturity''s conditional volatility stays constant over time.']);
formulas=uigridlayout(volLeft,[3 1]); formulas.Padding=[0 0 0 0]; formulas.RowHeight={30,64,30}; formulas.RowSpacing=2;
for equation={'$\log P_t(n)=a_n+B_n^{\top}X_t$', ...
        '$\sigma_y(n)=\frac{\sqrt{B_n^{\top}\Omega B_n}}{n\Delta}$', ...
        '$\tau=n\Delta,\quad\Omega=\mathrm{Cov}(u_{t+1})$'}
    uilabel(formulas,'Text',equation{1},'Interpreter','latex','FontSize',18,'Tag','vasicek-formula');
end
detail=uilabel(volLeft,'WordWrap','on');
values=uitable(volLeft,'ColumnName',{'Years','Yield shock (bp/step)'},'ColumnWidth',{80,170},'ColumnEditable',false,'RowName',{});
right=uigridlayout(layout,[2 1]); right.RowHeight={'1x',64}; right.Padding=[0 0 0 0]; ax=uiaxes(right);
uilabel(right,'WordWrap','on','Text', ...
    ['Each point measures the next model-step shock in the annual yield for a fixed maturity. ', ...
    'The number of factors alone does not determine whether volatility changes over time; the constant-covariance assumption does.']);
model=[]; originalTransition=[]; dirty=true;
controls={source,frequency,from,to,components,maximum,includeShort,estimator};
for k=1:numel(controls), controls{k}.ValueChangedFcn=@markDirty; end
ui=struct('ModelHost',parent,'Tabs',tabs,'EstimationTab',estimation,'PricingTab',pricing,'PremiumTab',premium, ...
    'VolatilityTab',volatility,'Status',status,'Source',source,'Frequency',frequency,'From',from,'To',to, ...
    'Components',components,'MaxMaturity',maximum,'IncludeShortRate',includeShort,'FitView',fitView,'Estimator',estimator, ...
    'Run',@runEstimation,'Save',@saveResults,'CopyPCA',@copyPCA,'SampleDetail',sampleDetail, ...
    'Views',views,'CoefficientTab',coefficientTab,'EigenvalueTab',eigenTab,'FitTab',fitTab,'PCATab',pcaTab, ...
    'SummaryTable',summaryTable,'BTable',bTable,'OmegaTable',omegaTable,'StateChoice',stateChoice, ...
    'FitAxes',fitAx,'ResidualAxes',residualAx,'RootAxes',rootAx,'LoadingsAxes',loadAx,'ScoreAxes',scoreAx, ...
    'SourceDatesTable',dateTable,'VTable',vTable,'DTable',dTable, ...
    'Pricing',pricingUI,'PremiumAxes',premiumAxes,'PremiumTable',premiumTable,'PremiumDetail',premiumDetail, ...
    'PremiumViews',premiumViews,'PremiumComponentsTab',componentsTab,'PremiumComponentsTable',componentTable, ...
    'PremiumDate',componentDate,'PremiumMaturity',componentMaturity,'PremiumComponentsAxes',componentAxes, ...
    'VolatilityAxes',ax,'VolatilityTable',values,'VolatilityDetail',detail, ...
    'UpdateVolatility',@updateVolatility,'ClearVolatility',@clearVolatility, ...
    'CapEigenvalues',capCheck,'TransitionDetail',transitionDetail,'TransitionTable',transitionTable, ...
    'PrepareTransition',@prepareTransition,'ClearTransition',@clearTransition);
clearTransition;

    function markDirty(~,~)
        clearTransition;
        if strcmp(source.Value,'FRED'), maximum.Enable='off'; else, maximum.Enable='on'; end
        if strcmp(source.Value,'FRED daily')
            capCheck.Text='Cap |eigenvalue| above 0.999';
            capCheck.Tooltip='Reference rule: reduce every root above 0.999 in magnitude to 0.999. Keep original estimates for comparison.';
        else
            capCheck.Text='Cap |eigenvalue| > 1 at 0.95';
            capCheck.Tooltip='Original rule: only unstable roots above one are moved to magnitude 0.95.';
        end
        status.Text='N-Factor | Settings changed. Press Estimate PCA + VAR.';
    end

    function copyPCA(~,~)
        if isempty(pcaUI), return; end
        source.Value=pcaUI.Source.Value; from.Value=pcaUI.From.Value; to.Value=pcaUI.To.Value;
        maximum.Value=pcaUI.MaxMaturity.Value; components.Value=min(3,pcaUI.Components.Value);
        markDirty([],[]);
        status.Text='N-Factor | PCA settings copied. Yield levels will be recalculated at the selected frequency.';
    end

    function runEstimation(~,~)
        runButton.Enable='off'; saveButton.Enable='off'; status.Text='N-Factor | Aligning data, calculating PCA and fitting the VAR...'; drawnow;
        try
            settings=struct('Source',source.Value,'Frequency',frequency.Value,'StartDate',from.Value,'EndDate',to.Value, ...
                'Components',components.Value,'MaxMaturity',maximum.Value,'IncludeShortRate',includeShort.Value, ...
                'CapEnabled',capCheck.Value,'RateEstimator',estimator.Value);
            settings.ReferenceCalculation=strcmp(source.Value,'FRED daily');
            settings.RootCap=.95; settings.RootThreshold=1;
            if settings.ReferenceCalculation, settings.RootCap=.999; settings.RootThreshold=.999; end
            data=prepareNFactorData(dataDir,settings);
            fit=estimateVAR1(data.Dates,data.States,data.Delta,capCheck.Value,settings);
            model=struct('Settings',settings,'Data',data,'PCA',data.PCA,'VAR',fit,'Pricing',[]);
            pricingUI.SetEstimation(model); model.PricingSelection=pricingUI.Selection();
            dirty=false; parent.UserData=model; originalTransition=fit.Original.B; estimation.UserData=fit.Transition;
            clearVolatility; clearPremium; stateChoice.ItemsData=[]; stateChoice.Items=data.Labels;
            stateChoice.ItemsData=1:numel(data.Labels); stateChoice.Value=1;
            dateTable.Data=data.SourceDates; drawResults([],[]); saveButton.Enable='on';
        catch err
            clearTransition; status.Text=['N-Factor | Estimate not updated: ',err.message];
        end
        runButton.Enable='on'; weeklyVasicekTheme(fig); drawnow;
    end

    function capChanged(~,~)
        if ~isempty(model) && ~dirty
            fit=estimateVAR1(model.Data.Dates,model.Data.States,model.Data.Delta,capCheck.Value,model.Settings);
            model.VAR=fit; model.Settings.CapEnabled=capCheck.Value; model.Data.Settings.CapEnabled=capCheck.Value;
            model.Pricing=[]; pricingUI.SetEstimation(model); model.PricingSelection=pricingUI.Selection();
            parent.UserData=model;
            estimation.UserData=fit.Transition; clearVolatility; clearPremium; drawResults([],[]);
        elseif ~isempty(originalTransition)
            prepareTransition(originalTransition);
        else
            transitionDetail.Text='No fitted B yet. This setting applies after VAR estimation; the original matrix will be retained.';
        end
    end

    function result=prepareTransition(B)
        % Keep the standalone matrix hook; a data fit also needs A and Omega.
        cap=.95; threshold=1;
        if strcmp(source.Value,'FRED daily'), cap=.999; threshold=.999; end
        candidate=capVAR1Eigenvalues(B,cap,capCheck.Value,threshold);
        clearTransition; originalTransition=candidate.OriginalB; estimation.UserData=candidate;
        showTransition(candidate); bTable.Data=candidate.B;
        status.Text='N-Factor | Transition matrix supplied. No intercept or covariance has been fitted from data.';
        result=candidate;
    end

    function drawResults(~,~)
        if isempty(model) || dirty
            if ~isempty(estimation.UserData)
                showTransition(estimation.UserData);
                if strcmp(fitView.Value,'Original OLS'), bTable.Data=estimation.UserData.OriginalB;
                else, bTable.Data=estimation.UserData.B; end
            end
            return;
        end
        f=displayedFit; m=model.VAR; names=model.Data.Labels; K=numel(names); meanState=nan(K,1);
        if f.Diagnostics.IsStable && ~f.Diagnostics.NearUnitBoundary && rcond(eye(K)-f.B)>sqrt(eps)
            meanState=(eye(K)-f.B)\f.A;
        end
        meanSE=m.StandardErrorsMean;
        if strcmp(fitView.Value,'Original OLS') && m.Transition.WasAdjusted, meanSE(:)=NaN; end
        summaryTable.RowName=names; summaryTable.Data=[1e4*f.A,100*meanState,100*meanSE,1e4*f.Sigma,1e4*f.RMSE];
        matrixData(bTable,f.B,names); matrixData(omegaTable,1e8*f.Omega,names);
        coefficientDetail.Text=sprintf(['%s | %s | A: %dx1, B and Omega: %dx%d. Omega = residual cross-products / %d.\n', ...
            'Shock sizes are sqrt(diag(Omega)); errors are within the fitted sample. %s'], ...
            fitView.Value,m.Estimator,K,K,K,m.CovarianceDenominator,m.AdjustmentNote);
        sampleDetail.Text=sprintf(['%d PCs + %d short rate = %d states\n%s\n%d observations | %d lag pairs | %d gaps skipped\n', ...
            '%s to %s\nStep: %.8g year | design condition: %.3g\n\n', ...
            'Internal units: annual-rate decimals. PC plots use percentage points. Matrix tables state their display units. ', ...
            'Weekly PCA uses matched daily data; monthly scores are never interpolated.'], ...
            components.Value,includeShort.Value,K,model.Data.Sampling,numel(m.Dates),m.N,m.SkippedPairs, ...
            string(m.Dates(1),'dd-MMM-yyyy'),string(m.Dates(end),'dd-MMM-yyyy'),m.Delta,m.DesignCondition);
        showTransition(m.Transition); drawFit([],[]); drawPCA;
        status.Text=sprintf('N-Factor | %d states, %d lag pairs | %s | %s',K,m.N,fitView.Value,f.Diagnostics.Stability);
        weeklyVasicekTheme(fig);
    end

    function f=displayedFit
        if strcmp(fitView.Value,'Original OLS'), f=model.VAR.Original; else, f=model.VAR.Applied; end
    end

    function showTransition(candidate)
        changes=candidate.EigenvalueChanges;
        transitionTable.Data=[rootText(changes.OriginalEigenvalue),num2cell(changes.OriginalModulus), ...
            rootText(changes.AppliedEigenvalue),num2cell(changes.AppliedModulus),num2cell(changes.Changed)];
        transitionTable.Visible='on'; d=candidate.Applied;
        if strcmp(fitView.Value,'Original OLS'), d=candidate.Original; end
        transitionDetail.Text=sprintf(['Original: %s (radius %.6f) | Applied: %s (radius %.6f) | %d roots changed.\n', ...
            '%s | reconstruction error %.3g | eigenbasis condition %.3g\n%s'], ...
            candidate.Original.Stability,candidate.Original.SpectralRadius,candidate.Applied.Stability, ...
            candidate.Applied.SpectralRadius,candidate.ChangedCount,d.DecompositionMethod, ...
            d.ReconstructionRelativeError,d.EigenbasisCondition,candidate.Note);
        if d.EigenbasisReliable
            vPanel.Title='Eigenvectors V | B = V D / V'; dPanel.Title='Eigenvalues D';
            vTable.Data=complexCells(d.V); dTable.Data=complexCells(d.D);
        else
            vPanel.Title='Schur Q | B = Q T Q*'; dPanel.Title='Schur T';
            vTable.Data=complexCells(d.Q); dTable.Data=complexCells(d.T);
        end
        cla(rootAx); angle=linspace(0,2*pi,250);
        unit=plot(rootAx,cos(angle),sin(angle),'--','Color',theme.Reference); hold(rootAx,'on');
        raw=plot(rootAx,real(candidate.Original.Eigenvalues),imag(candidate.Original.Eigenvalues),'x','Color',theme.Model,'MarkerSize',9,'LineWidth',1.6);
        applied=plot(rootAx,real(candidate.Applied.Eigenvalues),imag(candidate.Applied.Eigenvalues),'o','Color',theme.Lambda,'MarkerSize',7,'LineWidth',1.6);
        hold(rootAx,'off'); axis(rootAx,'equal'); grid(rootAx,'on'); xlabel(rootAx,'Real part'); ylabel(rootAx,'Imaginary part');
        title(rootAx,'Roots inside the unit circle are stable'); legend(rootAx,[unit raw applied],{'Unit circle','Original','Applied'},'Location','best');
    end

    function drawFit(~,~)
        if isempty(model) || dirty, return; end
        f=displayedFit; m=model.VAR; j=stateChoice.Value;
        cla(fitAx); plot(fitAx,m.PairDates,100*m.Next(:,j),'Color',theme.Observed,'LineWidth',1.1); hold(fitAx,'on');
        plot(fitAx,m.PairDates,100*f.Fitted(:,j),'Color',theme.Model,'LineWidth',1.1); hold(fitAx,'off'); grid(fitAx,'on');
        title(fitAx,[model.Data.Labels{j},' | fitted sample']); legend(fitAx,'Observed','Fitted','Location','best');
        ylabel(fitAx,'Rate (%) / PC (percentage points)');
        cla(residualAx); plot(residualAx,m.PairDates,1e4*f.Residual(:,j),'Color',theme.Premium,'LineWidth',1.1);
        yline(residualAx,0,'--','Color',theme.Reference); grid(residualAx,'on'); ylabel(residualAx,'Residual (bp)');
        title(residualAx,sprintf('In-sample RMSE %.3f bp | %s',1e4*f.RMSE(j),fitView.Value));
        xlabel(residualAx,'Target period'); weeklyVasicekTheme(fig);
    end

    function drawPCA
        p=model.PCA; K=model.Settings.Components; colors=[theme.Observed;theme.Model;theme.Premium];
        cla(loadAx); cla(scoreAx); hold(loadAx,'on'); hold(scoreAx,'on');
        for j=1:K
            plot(loadAx,p.Maturities,p.Loadings(:,j),'o-','Color',colors(j,:),'LineWidth',1.5);
            plot(scoreAx,model.Data.Dates,p.Scores(:,j),'Color',colors(j,:),'LineWidth',1.2);
        end
        hold(loadAx,'off'); hold(scoreAx,'off'); grid(loadAx,'on'); grid(scoreAx,'on');
        labels=cellstr(compose('PC%d',1:K)); legend(loadAx,labels,'Location','best'); legend(scoreAx,labels,'Location','best');
        xlabel(loadAx,'Years to maturity'); ylabel(loadAx,'Loading'); title(loadAx,'PCA weights from the aligned yield levels');
        ylabel(scoreAx,'Factor value (percentage points)'); xlabel(scoreAx,'Period'); title(scoreAx,'Factors used in this VAR fit');
        pcaDetail.Text=sprintf('Variation explained: %.3f%% with %d PCs kept. PCA is centred and fitted on the same %d observations as the state series.', ...
            100*p.Cumulative(K),K,numel(model.Data.Dates));
    end

    function saveResults(~,~)
        if isempty(model) || dirty, status.Text='N-Factor | Estimate with the current settings before saving.'; return; end
        try
            folder=saveNFactorEstimation(model,outputDir);
            setappdata(parent,'LastSavedRun',folder); status.Text='N-Factor | Estimates saved. Hover here for the folder path.';
            status.Tooltip=char(folder);
        catch err
            status.Text=['N-Factor | Save did not finish: ',err.message];
        end
    end

    function pricingChanged(result)
        clearPremium; clearVolatility;
        if isempty(model), return; end
        model.Pricing=result; model.PricingSelection=pricingUI.Selection(); parent.UserData=model;
        model.PricingRiskPriceModel=pricingUI.RiskPriceModel.Value;
        model.StatePriceSelection=pricingUI.StateSelection(); parent.UserData=model;
        if isempty(result)
            status.Text='N-Factor | Risk-price settings changed. Refit pricing; VAR estimates are unchanged.';
            return;
        end
        premium.UserData=result;
        premiumDetail.Text=['Exact rate component: same model with all lambdas set to zero. ', ...
            'Premium = model yield minus that rate component. The observed-minus-model gap is separate. ', ...
            'With constant lambdas, this exact premium is constant over time at each maturity.'];
        if result.RollingLambda
            premiumDetail.Text=sprintf(['Rolling %d-step calibration: each window has a locally constant lambda vector. ', ...
                'The premium changes as that fitted vector changes. This is a historical decomposition, not a forecast of future lambdas.'],result.WindowWeeks);
        end
        if result.StateDependent
            premiumDetail.Text=['Both lambda0 and capital Lambda are set to zero for the physical rate component. ', ...
                'The premium can change with today''s states. By factor shows the exact contributions in handout section 3.3.'];
        end
        cla(premiumAxes); plot(premiumAxes,result.Maturities,100*mean(result.ModelYields,1),'o-','Color',theme.Model,'LineWidth',1.7);
        hold(premiumAxes,'on'); plot(premiumAxes,result.Maturities,100*mean(result.ExactRateYields,1),'s--','Color',theme.Reference,'LineWidth',1.7);
        hold(premiumAxes,'off'); grid(premiumAxes,'on'); title(premiumAxes,'Average yield and exact rate component');
        xlabel(premiumAxes,'Years to maturity'); ylabel(premiumAxes,'Annual yield (%)');
        legend(premiumAxes,'Model yield','Rate component (lambda = 0)','Location','best');
        premiumTable.Data=[result.Maturities',100*mean(result.ModelYields,1)',100*mean(result.ExactRateYields,1)', ...
            1e4*mean(result.TermPremium,1)',1e4*mean(result.ObservedModelGap,1)'];
        componentDate.ItemsData=[]; componentDate.Items=[{'Sample average'},cellstr(string(result.Dates,'dd-MMM-yyyy'))'];
        componentDate.ItemsData=0:numel(result.Dates); componentDate.Value=0;
        componentMaturity.ItemsData=[]; componentMaturity.Items=cellstr(compose('%g-year maturity',result.Maturities));
        componentMaturity.ItemsData=1:numel(result.Maturities); componentMaturity.Value=numel(result.Maturities);
        drawFactorBreakdown([],[]);
        updateVolatility(result.BondB,result.Omega,result.Maturities,result.Delta);
        status.Text=sprintf('N-Factor | Free lambdas: %d | yield RMSE %.3f bp',sum(result.FreeMask),result.YieldRMSE);
    end

    function drawFactorBreakdown(~,~)
        f=premium.UserData; if isempty(f), return; end
        j=componentMaturity.Value; T=numel(f.Dates); K=numel(f.StateNames);
        rates=reshape(f.RateByState(:,j,:),T,K); premiums=reshape(f.PremiumByState(:,j,:),T,K);
        if componentDate.Value==0
            rate=[f.RateConstant(j),mean(rates,1)]; term=[mean(f.PremiumConstant(:,j)),mean(premiums,1)];
        else
            row=componentDate.Value; rate=[f.RateConstant(j),rates(row,:)]; term=[f.PremiumConstant(row,j),premiums(row,:)];
        end
        labels=[{'Constant'},f.StateNames]; rate=rate*1e4; term=term*1e4;
        componentValues=[rate(:),term(:),rate(:)+term(:)]; componentValues=[componentValues;sum(componentValues,1)];
        componentTable.Data=[[labels,{'Total'}]',num2cell(componentValues)];
        cla(componentAxes); bar(componentAxes,[rate(:),term(:)],'grouped');
        componentAxes.XTick=1:numel(labels); componentAxes.XTickLabel=labels;
        ylabel(componentAxes,'Annual contribution (bp)'); grid(componentAxes,'on');
        legend(componentAxes,'Rate component','Term premium','Location','best');
        title(componentAxes,sprintf('%g-year yield: rate %.2f%% + premium %.2f%%',f.Maturities(j),sum(rate)/100,sum(term)/100));
        componentNote.Text=['Handout 3.3: Cq,0 = -alpha/tau; Cq,i = -beta_i X_i/tau. ', ...
            'C0 = (alpha-a)/tau; Ci = (beta_i-b_i) X_i/tau. ', ...
            'This is a state breakdown, separate from attribution by priced shocks.'];
    end

    function clearPremium
        premium.UserData=[]; premiumTable.Data={}; componentTable.Data={}; cla(componentAxes); legend(componentAxes,'off');
        cla(premiumAxes); legend(premiumAxes,'off');
        title(premiumAxes,'Fit risk prices to show the decomposition');
        premiumDetail.Text='Fit risk prices first. The rate component uses the same states and covariance with all risk prices set to zero.';
    end

    function clearTransition
        model=[]; originalTransition=[]; dirty=true; parent.UserData=[]; estimation.UserData=[];
        pricingUI.Clear(); clearPremium;
        saveButton.Enable='off'; transitionTable.Data={}; transitionTable.Visible='off';
        clearTables={summaryTable,bTable,omegaTable,vTable,dTable,dateTable};
        for tableIndex=1:numel(clearTables), clearTables{tableIndex}.Data={}; end
        summaryTable.RowName={};
        clearMatrices={bTable,omegaTable,vTable,dTable};
        for matrixIndex=1:numel(clearMatrices)
            clearMatrices{matrixIndex}.RowName={}; clearMatrices{matrixIndex}.ColumnName={};
        end
        for chart={rootAx,fitAx,residualAx,loadAx,scoreAx}
            cla(chart{1}); legend(chart{1},'off'); title(chart{1},'Run estimation to show results');
        end
        stateChoice.ItemsData=[]; stateChoice.Items={'Run estimation first'}; stateChoice.ItemsData=1; stateChoice.Value=1;
        coefficientDetail.Text='Estimate A, B and Omega from PCA factors and, if selected, the 1-month short rate. All matrix values will come from the selected data.';
        transitionDetail.Text='No fitted B yet. Original and applied eigenvalues will be shown after estimation.';
        pcaDetail.Text='PCA will be recalculated after matching the observations used in this VAR.';
        sampleDetail.Text=['Start with the 1-month short rate and PC1. Add PC2 and PC3 with the component selector. ', ...
            'One lag means one time step, regardless of how many states are included.'];
        clearVolatility; status.Text='N-Factor | Choose the sample and press Estimate PCA + VAR.';
    end

    function updateVolatility(bondLoadings,innovationCovariance,maturityYears,Delta)
        validateattributes(Delta,{'numeric'},{'scalar','real','finite','positive'});
        curve=nFactorYieldVolatility(bondLoadings,innovationCovariance,maturityYears);
        step='model step';
        if abs(Delta-1/52)<1e-12, step='week'; elseif abs(Delta-1/12)<1e-12, step='month'; end
        cla(ax); plot(ax,curve.Years,curve.YieldStdPerStep_bp,'o-','Color',theme.Lambda,'LineWidth',1.8,'MarkerSize',6);
        ax.XTickMode='auto'; ax.YTickMode='auto'; grid(ax,'on'); xlabel(ax,'Years to maturity');
        ylabel(ax,sprintf('Yield shock per %s (bp)',step)); title(ax,'Fixed-maturity yield volatility');
        values.Data=[num2cell(curve.Years),cellstr(compose('%.3f',curve.YieldStdPerStep_bp))]; values.Visible='on';
        values.ColumnName={'Years',sprintf('Yield shock (bp/%s)',step)};
        detail.Text=sprintf(['Curve from %d factor states and %d maturity loadings. Step: %.8g year. ', ...
            'Values are shocks in annual yield decimals, converted to bp per %s.'],size(bondLoadings,1),height(curve),Delta,step);
        status.Text='N-Factor | Volatility curve loaded from pricing coefficients and innovation covariance.';
        volatility.UserData=struct('Curve',curve,'Delta',Delta,'BondLoadings',bondLoadings, ...
            'InnovationCovariance',innovationCovariance,'MaturityYears',maturityYears);
        weeklyVasicekTheme(fig);
    end

    function clearVolatility
        cla(ax); ax.XTick=[]; ax.YTick=[]; xlabel(ax,'Years to maturity'); ylabel(ax,'Yield shock per model step (bp)');
        title(ax,'No fitted volatility curve yet'); values.Data={}; values.Visible='off'; volatility.UserData=[];
        detail.Text='Awaiting fitted bond loadings and the VAR innovation covariance. No N-Factor volatility values have been estimated yet.';
    end
end

function grid=twoFields(parent,first,second)
grid=uigridlayout(parent,[2 2]); grid.Padding=[0 0 0 0]; grid.RowHeight={18,28}; grid.RowSpacing=4;
uilabel(grid,'Text',first); uilabel(grid,'Text',second);
end

function matrixData(control,values,names)
control.Data=values; control.RowName=names; control.ColumnName=names;
end

function [layout,descriptionLabel]=stage(parent,title,formulas,description)
layout=uigridlayout(parent,[4 1]); layout.RowHeight={36,148,90,'1x'}; layout.Padding=[24 20 24 20];
uilabel(layout,'Text',title,'FontSize',20,'Tag','vasicek-heading');
equations=uigridlayout(layout,[numel(formulas) 1]); equations.Padding=[0 0 0 0];
for k=1:numel(formulas)
    uilabel(equations,'Text',formulas{k},'Interpreter','latex','FontSize',22,'Tag','vasicek-formula');
end
descriptionLabel=uilabel(layout,'Text',description,'WordWrap','on','FontSize',14,'VerticalAlignment','top');
end

function text=rootText(values)
text=cell(numel(values),1);
for k=1:numel(values)
    if abs(imag(values(k)))<1e-12
        text{k}=sprintf('%.6f',real(values(k)));
    else
        text{k}=sprintf('%.6f%+.6fi',real(values(k)),imag(values(k)));
    end
end
end

function cells=complexCells(values)
cells=reshape(rootText(values(:)),size(values));
end

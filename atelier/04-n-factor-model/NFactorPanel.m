function ui = NFactorPanel(parent)
% Four course stages. Fitted values are shown only when supplied by a model fit.
theme=weeklyVasicekTheme;
root=uigridlayout(parent,[2 1]); root.Padding=[12 12 12 12]; root.RowHeight={32,'1x'};
status=uilabel(root,'Text','N-Factor | No fitted model yet. Start with VAR estimation.','FontSize',14,'Tag','vasicek-heading');
tabs=uitabgroup(root);
estimation=uitab(tabs,'Title','Estimation'); pricing=uitab(tabs,'Title','Pricing');
premium=uitab(tabs,'Title','Term premium'); volatility=uitab(tabs,'Title','Volatility');
[estimationLayout,estimationDescription]=stage(estimation,'1. Estimate the factor dynamics', ...
    {'$X_{t+1}=A+B X_t+u_{t+1}$';'$u_{t+1}\sim\mathcal{N}(0,\Omega)$'}, ...
    ['Awaiting a VAR fit. Estimate A, B and the shock covariance, then inspect B''s eigenvalues, decomposition and stability. ', ...
    'Work with the first principal component, then add the second and third as the class progresses.']);
waitingDescription=estimationDescription.Text;
transitionControls=uigridlayout(estimationLayout,[3 1]); transitionControls.Layout.Row=4;
transitionControls.RowHeight={32,64,'1x'}; transitionControls.Padding=[0 0 0 0];
capCheck=uicheckbox(transitionControls,'Text','Post-fit cap: move eigenvalues with magnitude > 1 to 0.95', ...
    'Value',true,'ValueChangedFcn',@capChanged);
transitionDetail=uilabel(transitionControls,'WordWrap','on');
transitionTable=uitable(transitionControls,'ColumnName', ...
    {'Original eigenvalue','Original magnitude','Applied eigenvalue','Applied magnitude','Changed'}, ...
    'ColumnWidth',{170,160,170,160,90},'ColumnEditable',false,'RowName',{},'Visible','off');
originalTransition=[];
stage(pricing,'2. Fit bond prices and yields', ...
    {'$\log P_t(n)=a_n+B_n^{\top}X_t$';'$y_t(n)=-\frac{a_n+B_n^{\top}X_t}{n\Delta}$'}, ...
    ['Awaiting the factor estimates and pricing fit. B_n is the bond-loading vector for maturity n; ', ...
    'B in Estimation is the VAR transition matrix. No N-Factor yield curve has been fitted yet.']);
stage(premium,'3. Separate the rate component and term premium', ...
    {'$TP_t(n)=y_t^{\mathrm{model}}(n)-q_t(n)$';'$q_t(n)=-\frac{\alpha_n+\beta_n^{\top}X_t}{n\Delta}$'}, ...
    ['Awaiting the pricing fit. The rate component q uses zero risk pricing with the same factor dynamics and shock covariance. ', ...
    'Any gap between the observed yield and model yield is reported separately.']);

layout=uigridlayout(volatility,[1 2]); layout.ColumnWidth={420,'1x'}; layout.ColumnSpacing=20;
left=uigridlayout(layout,[5 1]); left.RowHeight={28,64,136,64,'1x'}; left.Padding=[0 0 0 0];
uilabel(left,'Text','4. Volatility across maturities','FontSize',18,'Tag','vasicek-heading');
uilabel(left,'WordWrap','on','Text', ...
    ['A curve across maturities can exist. With fixed parameters in this Gaussian model, ', ...
    'each maturity''s conditional volatility stays constant over time.']);
formulas=uigridlayout(left,[3 1]); formulas.Padding=[0 0 0 0]; formulas.RowHeight={30,64,30}; formulas.RowSpacing=2;
for formula={'$\log P_t(n)=a_n+B_n^{\top}X_t$', ...
        '$\sigma_y(n)=\frac{\sqrt{B_n^{\top}\Omega B_n}}{n\Delta}$', ...
        '$\tau=n\Delta,\quad\Omega=\mathrm{Cov}(u_{t+1})$'}
    uilabel(formulas,'Text',formula{1},'Interpreter','latex','FontSize',18,'Tag','vasicek-formula');
end
detail=uilabel(left,'WordWrap','on');
values=uitable(left,'ColumnName',{'Years','Yield shock (bp/step)'},'ColumnWidth',{80,170},'ColumnEditable',false,'RowName',{});
right=uigridlayout(layout,[2 1]); right.RowHeight={'1x',64}; right.Padding=[0 0 0 0];
ax=uiaxes(right);
uilabel(right,'WordWrap','on','Text', ...
    ['Each point measures the next model-step shock in the annual yield for a fixed maturity. ', ...
    'The number of factors alone does not determine whether volatility changes over time; the constant-covariance assumption does.']);
ui=struct('Tabs',tabs,'EstimationTab',estimation,'PricingTab',pricing,'PremiumTab',premium, ...
    'VolatilityTab',volatility,'Status',status,'VolatilityAxes',ax,'VolatilityTable',values, ...
    'VolatilityDetail',detail,'UpdateVolatility',@updateVolatility,'ClearVolatility',@clearVolatility, ...
    'CapEigenvalues',capCheck,'TransitionDetail',transitionDetail,'TransitionTable',transitionTable, ...
    'PrepareTransition',@prepareTransition,'ClearTransition',@clearTransition);
clearTransition;

    function result=prepareTransition(B)
        % The fitting step uses result.B; retain the supplied estimate separately.
        candidate=capVAR1Eigenvalues(B,.95,capCheck.Value);
        originalTransition=candidate.OriginalB;
        clearVolatility;
        estimation.UserData=candidate; result=candidate;
        estimationDescription.Text='Transition matrix supplied. The original and applied matrices are retained separately; compare their eigenvalues and stability below.';
        changes=candidate.EigenvalueChanges;
        transitionTable.Data=[rootText(changes.OriginalEigenvalue),cellstr(compose('%.6f',changes.OriginalModulus)), ...
            rootText(changes.AppliedEigenvalue),cellstr(compose('%.6f',changes.AppliedModulus)),num2cell(changes.Changed)];
        transitionTable.Visible='on';
        transitionDetail.Text=sprintf('Original: %s (radius %.6f) | Applied: %s (radius %.6f) | %d roots changed.\n%s', ...
            candidate.Original.Stability,candidate.Original.SpectralRadius,candidate.Applied.Stability, ...
            candidate.Applied.SpectralRadius,candidate.ChangedCount,candidate.Note);
        status.Text='N-Factor | Transition matrix prepared. Refit pricing for the applied matrix.';
    end

    function capChanged(~,~)
        if isempty(originalTransition)
            transitionDetail.Text='No fitted B yet. This setting applies after VAR estimation; the original matrix will be retained.';
        else
            prepareTransition(originalTransition);
        end
    end

    function clearTransition
        originalTransition=[]; estimation.UserData=[]; transitionTable.Data={}; transitionTable.Visible='off';
        estimationDescription.Text=waitingDescription;
        transitionDetail.Text='No fitted B yet. The cap setting applies to the next VAR fit. Original and applied eigenvalues will be shown here.';
        clearVolatility;
    end

    function updateVolatility(bondLoadings,innovationCovariance,maturityYears,Delta)
        validateattributes(Delta,{'numeric'},{'scalar','real','finite','positive'});
        curve=nFactorYieldVolatility(bondLoadings,innovationCovariance,maturityYears);
        step='model step';
        if abs(Delta-1/52)<1e-12, step='week'; elseif abs(Delta-1/12)<1e-12, step='month'; end
        cla(ax); plot(ax,curve.Years,curve.YieldStdPerStep_bp,'o-','Color',theme.Lambda,'LineWidth',1.8,'MarkerSize',6);
        ax.XTickMode='auto'; ax.YTickMode='auto'; grid(ax,'on'); xlabel(ax,'Years to maturity');
        ylabel(ax,sprintf('Yield shock per %s (bp)',step)); title(ax,'Fixed-maturity yield volatility');
        values.Data=[num2cell(curve.Years),cellstr(compose('%.3f',curve.YieldStdPerStep_bp))];
        values.Visible='on';
        values.ColumnName={'Years',sprintf('Yield shock (bp/%s)',step)};
        detail.Text=sprintf(['Curve from %d factor states and %d maturity loadings. Step: %.8g year. ', ...
            'Values are shocks in annual yield decimals, converted to bp per %s.'],size(bondLoadings,1),height(curve),Delta,step);
        status.Text='N-Factor | Volatility curve loaded from pricing coefficients and innovation covariance.';
        volatility.UserData=struct('Curve',curve,'Delta',Delta,'BondLoadings',bondLoadings, ...
            'InnovationCovariance',innovationCovariance,'MaturityYears',maturityYears);
        weeklyVasicekTheme(ancestor(parent,'figure'));
    end

    function clearVolatility
        cla(ax); ax.XTick=[]; ax.YTick=[]; xlabel(ax,'Years to maturity'); ylabel(ax,'Yield shock per model step (bp)');
        title(ax,'No fitted volatility curve yet'); values.Data={}; values.Visible='off'; volatility.UserData=[];
        detail.Text='Awaiting fitted bond loadings and the VAR innovation covariance. No N-Factor volatility values have been estimated yet.';
        status.Text='N-Factor | No fitted model yet. Start with VAR estimation.';
    end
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

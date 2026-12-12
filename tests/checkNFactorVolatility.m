function checkNFactorVolatility
% Known conditional variances check covariance, maturity scaling and state units.
root=fileparts(fileparts(mfilename('fullpath'))); initialPath=path;
addpath(fullfile(root,'atelier','04-n-factor-model'),fullfile(root,'atelier','03-vasicek-model'));
restorePath=onCleanup(@() path(initialPath));
omega=[4 1;1 9]*1e-6; loadings=[-1 -2;0 -1]; years=[1 2];
curve=nFactorYieldVolatility(loadings,omega,years);
assert(max(abs(curve.LogPriceVariancePerStep-[4;29]*1e-6))<1e-15);
assert(max(abs(curve.YieldStdPerStep_decimal-[.002;sqrt(29e-6)/2]))<1e-12);
assert(abs(curve.YieldStdPerStep_bp(1)-20)<1e-12);
assert(curve.YieldStdPerStep_bp(2)>curve.YieldStdPerStep_bp(1), ...
    'Constant factor covariance need not give a flat curve across maturities.');
H=[2 1;0 3]; transformed=nFactorYieldVolatility(H'\loadings,H*omega*H',years);
assert(max(abs(transformed.YieldStdPerStep_decimal-curve.YieldStdPerStep_decimal))<1e-12);
sorted=nFactorYieldVolatility(loadings(:,[2 1]),omega,years([2 1]));
assert(isequal(sorted.Years,curve.Years) && max(abs(sorted.YieldStdPerStep_decimal-curve.YieldStdPerStep_decimal))<1e-12);
theta=.04; sigma=.002; Delta=1/52; n=[1 13 52 260 520];
beta=-(Delta/theta)*(1-(1-theta).^n);
single=nFactorYieldVolatility(beta,sigma^2,n*Delta);
assert(max(abs(single.YieldStdPerStep_decimal-sigma*abs(beta(:))./(n(:)*Delta)))<1e-12);
assert(abs(single.YieldStdPerStep_decimal(1)-sigma)<1e-12);
zero=nFactorYieldVolatility(loadings,zeros(2),years); assert(all(zero.YieldStdPerStep_bp==0));
for covariance={[1 2;2 1],[1 .3;.1 1],eye(3),[NaN 0;0 1]}
    rejected=false;
    try
        nFactorYieldVolatility(loadings,covariance{1},years);
    catch
        rejected=true;
    end
    assert(rejected,'An invalid innovation covariance was accepted.');
end
fig=uifigure('Name','N-Factor panel check','Position',[100 100 1200 760]); closeUI=onCleanup(@() delete(fig));
layout=uigridlayout(fig,[1 1]); group=uitabgroup(layout); tab=uitab(group,'Title','N-Factor');
ui=NFactorPanel(tab); useOriginalModelSetup(ui); weeklyVasicekTheme(fig);
assert(isequal({ui.Tabs.Children.Title},{'Estimation','Pricing','Term premium','Volatility'}));
assert(isempty(ui.VolatilityAxes.Children) && isempty(ui.VolatilityTab.UserData));
assert(contains(ui.VolatilityDetail.Text,'No N-Factor volatility values'));
ui.UpdateVolatility(loadings,omega,years,Delta);
actual=ui.VolatilityTab.UserData.Curve;
assert(isequal(actual,curve));
line=findobj(ui.VolatilityAxes,'Type','line');
assert(isscalar(line) && isequal(line.XData(:),curve.Years));
assert(max(abs(line.YData(:)-curve.YieldStdPerStep_bp))<1e-12);
assert(contains(ui.VolatilityAxes.YLabel.String,'week') && contains(ui.VolatilityTable.ColumnName{2},'bp/week'));
ui.ClearVolatility(); assert(isempty(ui.VolatilityAxes.Children) && isempty(ui.VolatilityTab.UserData));
fprintf('PASS: conditional yield volatility, full covariance, one-step limit, maturity scaling, state-basis invariance, covariance guards, four tabs and live plot updates\n');
end

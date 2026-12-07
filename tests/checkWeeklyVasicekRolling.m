function checkWeeklyVasicekRolling
% Known curves check window alignment, future-data isolation, and the walkthrough.
root=fileparts(fileparts(mfilename('fullpath'))); modelDir=fullfile(root,'atelier','03-vasicek-model');
addpath(modelDir); cleanup=onCleanup(@() rmpath(modelDir));
N=80; W=26; tau=[1 2 5]; Delta=1/52;
dates=datetime(2020,1,3)+calweeks((0:N-1)');
theta=0.004; rbar=0.025; sigma=0.001; r=0.02+0.005*sin((1:N)'/10);
[A0,B]=weeklyVasicekCoefficients(theta,rbar,sigma,0,Delta,260);
[A1,~]=weeklyVasicekCoefficients(theta,rbar,sigma,1,Delta,260);
pick=52*tau+1; base=A0(pick)+r*B(pick); sensitivity=A1(pick)-A0(pick);
trueLambda=-0.05+0.02*sin((1:N)'/8);
yields=-(base+trueLambda*sensitivity)./tau;
rolling=rollingWeeklyVasicekLambda(dates,base,sensitivity,tau,yields,'Yield errors',W);
assert(all(isnan(rolling.Lambda(1:W-1))));
% With identical sensitivity at each date, the yield fit recovers the window mean.
for k=W:N
    assert(abs(rolling.Lambda(k)-mean(trueLambda(k-W+1:k)))<1e-12);
    assert(rolling.WindowStart(k)==dates(k-W+1));
end
% The full-length window must reproduce the full-sample fit under either objective.
for objective={'Yield errors','Price errors'}
    full=fitWeeklyVasicekLambda(base,sensitivity,tau,yields,objective{1});
    one=rollingWeeklyVasicekLambda(dates,base,sensitivity,tau,yields,objective{1},N);
    assert(abs(one.Lambda(end)-full.Lambda)<1e-10);
    % The minimum window is ten weeks, including under price fitting.
    rows=1:10;
    ten=rollingWeeklyVasicekLambda(dates(rows),base(rows,:),sensitivity,tau,yields(rows,:),objective{1},10);
    direct=fitWeeklyVasicekLambda(base(rows,:),sensitivity,tau,yields(rows,:),objective{1});
    assert(all(isnan(ten.Lambda(1:9))) && abs(ten.Lambda(10)-direct.Lambda)<1e-10);
    assert(ten.WindowStart(10)==dates(1));
end
priceWindows=rollingWeeklyVasicekLambda(dates,base,sensitivity,tau,yields,'Price errors',W);
for last=[W N]
    rows=last-W+1:last;
    manual=fitWeeklyVasicekLambda(base(rows,:),sensitivity,tau,yields(rows,:),'Price errors');
    assert(abs(priceWindows.Lambda(last)-manual.Lambda)<1e-10);
end
% Changing observations after a window ends cannot change its lambda.
changed=yields; changed(51:end,:)=changed(51:end,:)+0.01;
other=rollingWeeklyVasicekLambda(dates,base,sensitivity,tau,changed,'Yield errors',W);
assert(max(abs(other.Lambda(W:50)-rolling.Lambda(W:50)))<1e-12);
% A missing calendar week breaks windows until W consecutive weeks are available again.
keep=true(N,1); keep(40)=false;
gap=rollingWeeklyVasicekLambda(dates(keep),base(keep,:),sensitivity,tau,yields(keep,:),'Yield errors',W);
blocked=gap.WindowEnd>=dates(41) & gap.WindowEnd<=dates(65);
assert(all(isnan(gap.Lambda(blocked))));
assert(isfinite(gap.Lambda(gap.WindowEnd==dates(66))));

settings=struct('StartDate',datetime(2001,7,31),'EndDate',datetime(2026,11,6), ...
    'Sampling','Friday values','Objective','Yield errors','Maturities',[1 2 5 10], ...
    'RollingLambda',true,'WindowWeeks',260);
m=fitWeeklyVasicekDashboard(fullfile(root,'data','raw'),settings);
assert(m.PricingDates(1)==m.CalibrationDates(260));
assert(numel(m.PricingDates)==numel(m.CalibrationDates)-259);
for index=[1 numel(m.PricingDates)]
    for years=m.Maturities
        j=find(m.Maturities==years,1);
        example=weeklyVasicekCalculation(m,'Pricing',index,years,52*years);
        n=example.Numbers;
        assert(abs(n.Price-m.ModelPrices(index,j))<1e-12);
        assert(abs(n.Yield-m.ModelYields(index,j))<1e-12);
        assert(abs(n.RecursionA-(n.PreviousA+n.Drift+n.Variance+n.Risk))<1e-12);
    end
end
first=weeklyVasicekCalculation(m,'Pricing',1,10,1);
assert(first.Numbers.RecursionA==0 && abs(first.Numbers.RecursionB+Delta)<1e-14);
e=weeklyVasicekCalculation(m,'Estimation',1,10,1);
assert(e.Numbers.N==numel(m.Residual) && abs(e.Numbers.SSE/(e.Numbers.N-2)-m.sigma^2)<1e-15);
fprintf('PASS: rolling window means, full-window equivalence, no future yields, calendar gaps, and numerical formula examples\n');
end

function checkVAR1Estimation
% Compare OLS with an independent solve, then check dates and capped refits.
root=fileparts(fileparts(mfilename('fullpath'))); initialPath=path;
addpath(fullfile(root,'atelier','04-n-factor-model'));
restorePath=onCleanup(@() path(initialPath)); initialRNG=rng;
restoreRNG=onCleanup(@() rng(initialRNG)); rng(421,'twister');
dates=datetime(2020,1,3)+calweeks((0:319)');
for K=1:3
    trueB=diag(linspace(.55,.82,K));
    if K>1, trueB(1,K)=.12; end
    trueA=(1:K)'*.0004; shockLoading=tril(ones(K))*.0005;
    states=zeros(numel(dates),K); states(1,:)=(1:K)*.01;
    for t=2:numel(dates)
        states(t,:)=(trueA+trueB*states(t-1,:)'+shockLoading*randn(K,1))';
    end
    fit=estimateVAR1(dates,states,1/52,false);
    lagged=states(1:end-1,:); target=states(2:end,:); Z=[ones(size(lagged,1),1),lagged];
    reference=(Z'*Z)\(Z'*target);
    assert(norm(fit.A-reference(1,:)')<1e-10);
    assert(norm(fit.B-reference(2:end,:)','fro')<1e-10,'The transition matrix is transposed incorrectly.');
    residual=target-Z*reference;
    assert(norm(fit.Omega-(residual'*residual)/fit.N,'fro')<1e-15);
    assert(norm(fit.OmegaDF-(residual'*residual)/(fit.N-K-1),'fro')<1e-15);
    assert(norm(fit.Sigma-sqrt(diag(fit.Omega)))<1e-15);
    assert(norm(fit.RMSE-sqrt(mean(residual.^2,1))')<1e-12);
    assert(fit.N==319 && fit.DegreesOfFreedom==319-K-1 && fit.SkippedPairs==0);
    assert(fit.DesignRank==K+1 && fit.CoefficientsPerEquation==K+1);
    assert(abs(fit.DesignCondition-cond(Z))<1e-10);
    assert(isequal(fit.PairStart,dates(1:end-1)) && isequal(fit.PairDates,dates(2:end)));
    assert(norm(fit.Fitted-(fit.Current*fit.B'+fit.A'),'fro')<1e-15);
    assert(isequaln(fit.Original,fit.Applied) && fit.Applied.Diagnostics.IsStable);
    assert(fit.LongRunMeanAvailable && norm((eye(K)-fit.B)*fit.LongRunMean-fit.A)<1e-15);
    if K>1, assert(abs(fit.Omega(1,K))>1e-8,'The residual covariance must keep cross-state shocks.'); end
end

% State scaling and shifts must transform the coefficients and covariance.
base=estimateVAR1(dates,states,1/52,false); S=[2 .3 0;0 .5 .1;0 0 1.2]; offset=[.01;-.02;.005];
transformed=estimateVAR1(dates,states*S'+offset',1/52,false);
expectedB=(S*base.B)/S; expectedA=S*base.A+offset-expectedB*offset;
assert(norm(transformed.B-expectedB,'fro')<1e-10 && norm(transformed.A-expectedA)<1e-12);
assert(norm(transformed.Omega-S*base.Omega*S','fro')<1e-15);

keep=true(numel(dates),1); keep(17)=false;
gap=estimateVAR1(dates(keep),states(keep,:),1/52,false);
assert(gap.SkippedPairs==1 && gap.N==317);
assert(~any(gap.PairStart==dates(16)) && ~any(gap.PairDates==dates(18)));
months=datetime(2020,1,1)+calmonths((0:34)'); monthlyStates=states(1:35,:);
monthKeep=true(35,1); monthKeep(8)=false;
monthly=estimateVAR1(months(monthKeep),monthlyStates(monthKeep,:),1/12,false);
assert(monthly.SkippedPairs==1 && monthly.N==32);
assert(all(monthly.PairDates==monthly.PairStart+calmonths(1)));

% An explosive fitted slope exercises the actual refit, not just the cap helper.
explosive=zeros(120,1); explosive(1)=.004;
for t=2:numel(explosive), explosive(t)=.0001+1.03*explosive(t-1)+.00002*sin(t); end
capped=estimateVAR1(dates(1:120),explosive,1/52,true);
assert(capped.Original.B>1 && capped.Transition.WasAdjusted && abs(capped.B-.95)<1e-12);
expectedIntercept=mean(capped.Next)'-capped.B*mean(capped.Current)';
assert(abs(capped.A-expectedIntercept)<1e-14 && norm(mean(capped.Residual,1))<1e-14);
assert(abs(capped.Omega-sum(capped.Residual.^2)/capped.N)<1e-18);
assert(capped.RMSE>10*capped.Original.RMSE && capped.Applied.Diagnostics.IsStable);
assert(capped.LongRunMeanAvailable && ~capped.Original.Diagnostics.IsStable);
uncapped=estimateVAR1(dates(1:120),explosive,1/52,false);
assert(isequaln(uncapped.Original,capped.Original) && ~uncapped.Transition.WasAdjusted);
assert(~uncapped.LongRunMeanAvailable && all(isnan(uncapped.LongRunMean)));
unit=estimateVAR1(dates(1:64),(0:63)'/1024,1/52,false);
assert(abs(unit.B-1)<1e-12 && unit.Applied.Diagnostics.NearUnitBoundary);
assert(~unit.LongRunMeanAvailable,'A numerical unit-boundary fit must not report a reliable stationary mean.');

reject(@() estimateVAR1(dates,[states(:,1),states(:,1)],1/52));
reject(@() estimateVAR1(dates(1:4),states(1:4,:),1/52));
reject(@() estimateVAR1(dates,states(1:end-1,:),1/52));
bad=dates; bad(3)=bad(2); reject(@() estimateVAR1(bad,states,1/52));
bad=dates; bad(3)=NaT; reject(@() estimateVAR1(bad,states,1/52));
reject(@() estimateVAR1(flipud(dates),states,1/52));
badStates=states; badStates(5,2)=NaN; reject(@() estimateVAR1(dates,badStates,1/52));
reject(@() estimateVAR1(dates,states,1/365));
reject(@() estimateVAR1(months+caldays(1),monthlyStates,1/12));
reject(@() estimateVAR1(dates,states,1/52,1));
fprintf('PASS: VAR OLS orientation, scalar/two/three states, covariance, date gaps, state-basis changes, capped intercept/covariance refits and invalid inputs\n');
end

function reject(action)
rejected=false;
try
    action();
catch
    rejected=true;
end
assert(rejected,'An invalid VAR input was accepted.');
end

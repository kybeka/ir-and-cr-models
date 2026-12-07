function rolling = rollingWeeklyVasicekLambda(dates,base,sensitivity,tau,yields,objective,windowWeeks,estimator)
% Each fit uses W consecutive weekly dates, including the labelled end date.
% A missing week invalidates a window; it never becomes a longer window silently.
if nargin<8, estimator='Plain LS'; end
validateattributes(windowWeeks,{'double'},{'scalar','finite','integer','>=',10});
assert(numel(dates)>=windowWeeks,'The window is longer than the available pricing sample. Choose fewer weeks.');
assert(all(days(diff(dates))>0),'Pricing dates must be distinct and increasing.');
assert(all(mod(days(diff(dates)),7)==0),'Pricing dates must be aligned weekly labels.');
count=numel(dates); lambda=nan(count,1); loss=nan(count,1); rmse=nan(count,1); starts=NaT(count,1);
weights=nan(count,numel(tau));
for last=windowWeeks:count
    first=last-windowWeeks+1;
    if days(dates(last)-dates(first))~=7*(windowWeeks-1), continue; end
    rows=first:last;
    fit=fitWeeklyVasicekLambda(base(rows,:),sensitivity,tau,yields(rows,:),objective,false,estimator);
    lambda(last)=fit.Lambda; loss(last)=fit.Loss; rmse(last)=fit.YieldRMSE; starts(last)=dates(first);
    weights(last,:)=fit.Weights;
end
assert(any(isfinite(lambda)),'No complete rolling window. Choose fewer weeks or another date range.');
rolling=table(dates,starts,lambda,loss,rmse,weights,'VariableNames', ...
    {'WindowEnd','WindowStart','Lambda','MeanSquaredError','WindowYieldRMSE_bp','MaturityWeights'});
end

function history = weeklyVasicekRMSE(pairDates,residual,windowWeeks)
% Complete trailing windows only; a missing calendar week breaks the window.
validateattributes(windowWeeks,{'numeric'},{'scalar','integer','>=',2});
pairDates=pairDates(:); residual=residual(:);
assert(numel(pairDates)==numel(residual),'Each rate error needs an observation date.');
n=numel(residual); starts=NaT(n,1); counts=zeros(n,1); rmse=nan(n,1);
for k=windowWeeks:n
    rows=k-windowWeeks+1:k;
    if any(days(diff(pairDates(rows)))~=7), continue; end
    starts(k)=pairDates(rows(1)); counts(k)=windowWeeks;
    rmse(k)=1e4*sqrt(mean(residual(rows).^2));
end
history=table(pairDates,starts,counts,rmse, ...
    'VariableNames',{'Week','WindowStart','ErrorsInWindow','RMSE_bp'});
end

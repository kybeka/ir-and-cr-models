function event = projectPCAEvent(dates,levels,pca,first,last,offsetMonths)
% Describe a before/after curve move using the already selected PCA weights.
if nargin<6, offsetMonths=0; end
validateattributes(offsetMonths,{'numeric'},{'scalar','integer','>=',0,'<=',12});
assert(isdatetime(dates) && size(levels,1)==numel(dates),'Each curve needs a date.');
dates=dates(:);
assert(all(dates(2:end)>dates(1:end-1)) && all(isfinite(levels),'all'),'Event curves need increasing dates and finite yields.');
assert(size(levels,2)==size(pca.Loadings,1) && size(pca.Loadings,2)>=3,'The event and PCA must use the same maturities.');
assert(first<=last,'The event end must not precede its start.');
requestedEnd=last+calmonths(offsetMonths);
assert(dates(1)<first && dates(end)>=requestedEnd,'The selected sample does not cover this event window.');
before=find(dates<first,1,'last'); after=find(dates<=requestedEnd,1,'last');
assert(~isempty(before) && ~isempty(after) && after>before && dates(after)>=first,'No observed curves bracket this event.');
W=pca.Loadings(:,1:3); change=100*(levels(after,:)-levels(before,:));
factorChange=change*W; contribution=W.*factorChange;
other=change'-sum(contribution,2);
near=dates>=dates(before)-caldays(45) & dates<=dates(after)+caldays(45);
event=struct('BeforeDate',dates(before),'AfterDate',dates(after), ...
    'RequestedFirst',first,'RequestedLast',last,'WindowMonths',offsetMonths, ...
    'TradingDays',after-before,'Maturities',pca.Maturities,'Before',levels(before,:), ...
    'After',levels(after,:),'ChangeBP',change,'FactorChangeBP',factorChange, ...
    'ContributionBP',contribution,'OtherBP',other,'Weights',W, ...
    'PathDates',dates(near),'FactorPathBP',100*(levels(near,:)-levels(before,:))*W, ...
    'PCAFrequency',pca.Frequency,'PCAUseChanges',pca.Settings.UseChanges, ...
    'Interpretation',"A descriptive before/after comparison; it does not isolate the event's causal effect");
end

function settings = courseComparisonSettings(overrides)
% One explicit baseline for the presentation and its exported results.
settings=struct('Source','FRED daily','StartDate',datetime(2001,8,3), ...
    'EndDate',datetime(2026,11,6),'Sampling','Friday values', ...
    'Frequency','Weekly Friday','RateEstimator','Plain OLS', ...
    'Components',2,'IncludeShortRate',true,'MaxMaturity',10, ...
    'RiskSelection','Level shock only','RiskPriceModel','Constant', ...
    'RollingLambda',false,'WindowWeeks',10);
if nargin>0
    names=fieldnames(overrides);
    for k=1:numel(names), settings.(names{k})=overrides.(names{k}); end
end
assert(ismember(settings.Source,{'FRED daily','GSW'}),'Choose the daily FRED comparison or GSW zero-coupon data.');
assert(strcmp(settings.Frequency,'Weekly Friday') && strcmp(settings.Sampling,'Friday values'), ...
    'The shared comparison uses Friday end-of-period observations.');
assert(ismember(settings.RiskSelection,{'Level shock only','All shocks'}),'Choose level-shock pricing or all shocks.');
assert(ismember(settings.RiskPriceModel,{'Constant','State dependent'}),'Choose constant or state-dependent risk prices.');
assert(settings.StartDate<settings.EndDate,'From must be earlier than To.');
settings.Components=2; settings.IncludeShortRate=true;
settings.ReferenceCalculation=strcmp(settings.Source,'FRED daily');
settings.RootCap=.95; settings.RootThreshold=1; settings.MaxRoot=Inf;
if settings.ReferenceCalculation
    settings.RootCap=.999; settings.RootThreshold=.999; settings.MaxRoot=.999;
end
end

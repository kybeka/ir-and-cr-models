function parts = decomposeWeeklyVasicek(model)
% Step 3 uses the fitted pricing weeks and applied lambdas, with no new fit.
assert(model.PricingComplete,'Fit pricing before extracting the term premium.');
lambda=model.AppliedLambda;
parts=weeklyVasicekDecomposition(model.PricingRate,model.theta,model.rbar,model.sigma, ...
    lambda,model.Delta,round(model.Maturities/model.Delta));
assert(max(abs(parts.modelYield-model.ModelYields),[],'all')<1e-10,'The decomposition must use the same pricing fit.');
parts.referenceYield=model.ObservedYields;
parts.referenceGap=parts.referenceYield-parts.modelYield;
parts.identityError=parts.exactRate+parts.exactPremium+parts.referenceGap-parts.referenceYield;
parts.approxIdentityError=parts.averageRate+parts.approxPremium+parts.referenceGap-parts.referenceYield;
parts.Summary=summaryTable(parts,model.Maturities,[]);
parts.Latest=summaryTable(parts,model.Maturities,numel(model.PricingDates));
N=numel(model.PricingDates); M=numel(model.Maturities);
parts.History=table(repmat(model.PricingDates,M,1),repmat(model.PricingSourceDates,M,1), ...
    repelem(model.Maturities(:),N),repmat(lambda,M,1),parts.referenceYield(:),parts.modelYield(:), ...
    parts.exactRate(:),parts.exactPremium(:),parts.averageRate(:),parts.approxPremium(:), ...
    parts.convexity(:),parts.referenceGap(:), ...
    'VariableNames',{'Week','LastSourceDate','Years','AppliedLambda','GSWYield_decimal','ModelYield_decimal', ...
    'ExactRate_decimal','ExactPremium_decimal','AverageExpectedRate_decimal','ApproxPremium_decimal', ...
    'Convexity_decimal','GSWMinusModel_decimal'});
if isfield(model.Settings,'Source') && strcmp(model.Settings.Source,'FRED daily')
    parts.History.Properties.VariableNames=strrep(parts.History.Properties.VariableNames,'GSW','Observed');
    parts.Summary.Properties.VariableNames=strrep(parts.Summary.Properties.VariableNames,'GSW','Observed');
    parts.Latest.Properties.VariableNames=strrep(parts.Latest.Properties.VariableNames,'GSW','Observed');
end
end

function result=summaryTable(parts,years,row)
names={'modelYield','exactRate','exactPremium','averageRate','approxPremium','convexity','referenceGap','referenceYield'};
values=zeros(numel(years),numel(names));
for k=1:numel(names)
    data=parts.(names{k});
    if isempty(row), values(:,k)=mean(data,1)'; else, values(:,k)=data(row,:)'; end
end
values=values.*[100 100 1e4 100 1e4 1e4 1e4 100];
result=[table(years(:),'VariableNames',{'Years'}),array2table(values,'VariableNames', ...
    {'ModelYield_pct','ExactRate_pct','ExactPremium_bp','AverageExpectedRate_pct','ApproxPremium_bp', ...
    'Convexity_bp','GSWMinusModel_bp','GSWYield_pct'})];
end

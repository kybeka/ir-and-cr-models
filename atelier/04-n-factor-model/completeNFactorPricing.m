function fit = completeNFactorPricing(A,B,states,fit)
% Handout sections 1 and 3.3: prices, forwards and contributions of each state.
K=numel(A); rows=fit.Rows; X=states(rows,:); tau=fit.Maturities; Delta=fit.Delta;
n=round(tau/Delta); pick=n+1;
if ~isfield(fit,'StatePriceMatrix'), fit.StatePriceMatrix=zeros(K); end
if ~isfield(fit,'StateFreeMask'), fit.StateFreeMask=false(K,1); end
if ~isfield(fit,'AppliedLambda0'), fit.AppliedLambda0=fit.AppliedLambda; end
Lambda=fit.StatePriceMatrix;
q=nFactorAffineCoefficients(A,B,fit.Sigma,Delta,max(n),Lambda);
p=nFactorConstantCoefficients(A,B,fit.Sigma,Delta,max(n));
bondA=q.BaseA+fit.AppliedLambda0*q.RiskSensitivity;
fit.Lambda0=fit.Lambda; fit.MeanLambda0=mean(fit.AppliedLambda0,1)';
fit.MeanLambda0(~fit.FreeMask)=fit.FixedValues(~fit.FreeMask);
fit.AppliedLambda=fit.AppliedLambda0+X*Lambda';
fit.MeanLambda=mean(fit.AppliedLambda,1)'; fit.LatestLambda=fit.AppliedLambda(end,:)';
if ~any(Lambda(:)), fit.MeanLambda(~fit.FreeMask)=fit.FixedValues(~fit.FreeMask); end
fit.BondA=q.BaseA(pick)+fit.Lambda0'*q.RiskSensitivity(:,pick);
fit.BondB=q.B(:,pick); fit.AppliedBondA=bondA(:,pick);
fit.A_Q=A-fit.Sigma*fit.Lambda0; fit.B_Q=q.PricingTransition;
fit.PricingSpectralRadius=max(abs(eig(fit.B_Q)));
fit.PhysicalBondA=p.ZeroRiskA(pick); fit.PhysicalBondB=p.B(:,pick);
fit.RateConstant=-p.ZeroRiskA(pick)./tau;
fit.RateByState=zeros(size(X,1),numel(tau),K); fit.PremiumByState=fit.RateByState;
for j=1:K
    fit.RateByState(:,:,j)=-X(:,j)*(p.B(j,pick)./tau);
    fit.PremiumByState(:,:,j)=X(:,j)*((p.B(j,pick)-q.B(j,pick))./tau);
end
fit.PremiumConstant=(p.ZeroRiskA(pick)-bondA(:,pick))./tau;
fit.LogPrices=bondA(:,pick)+X*q.B(:,pick);
fit.BondPrices=exp(fit.LogPrices);
fit.ForwardRates=-(bondA(:,pick)-bondA(:,pick-1)+X*(q.B(:,pick)-q.B(:,pick-1)))/Delta;
fit.ForwardStartYears=tau-Delta;
fit.StateDependent=any(Lambda(:)~=0) || any(fit.StateFreeMask);
fit.PremiumByShock=shockAttribution(A,B,X,fit,q,p,pick);
assert(max(abs(fit.ModelYields+fit.LogPrices./tau),[],'all')<1e-9, ...
    'The saved prices and yields do not agree.');
assert(max(abs(fit.RateConstant+sum(fit.RateByState,3)-fit.ExactRateYields),[],'all')<1e-10);
assert(max(abs(fit.PremiumConstant+sum(fit.PremiumByState,3)-fit.TermPremium),[],'all')<1e-10);
if fit.StateDependent
    fit.PremiumAttributionMethod="Shapley contributions of priced shocks; averaged across all inclusion orders";
else
    fit.PremiumAttributionMethod="Linear contributions of constant shock prices";
end
end

function parts=shockAttribution(A,B,X,f,q,p,pick)
K=numel(A); tau=f.Maturities; parts=zeros(size(X,1),numel(tau),K);
if ~any(f.StatePriceMatrix(:))
    exposure=-q.RiskSensitivity(:,pick)'./tau';
    for j=1:K, parts(:,:,j)=f.AppliedLambda0(:,j)*exposure(:,j)'; end
    return;
end
% Changing a state-price slope also changes bond loadings. Averaging every
% inclusion order avoids assigning the interaction to an arbitrary last shock.
curves=cell(2^K,1); physical=-(p.ZeroRiskA(pick)+X*p.B(:,pick))./tau;
for mask=0:2^K-1
    keep=logical(bitget(mask,1:K)); L=f.StatePriceMatrix; L(~keep,:)=0;
    c=nFactorAffineCoefficients(A,B,f.Sigma,f.Delta,max(pick)-1,L);
    intercept=f.AppliedLambda0; intercept(:,~keep)=0;
    logPrice=c.BaseA(pick)+intercept*c.RiskSensitivity(:,pick)+X*c.B(:,pick);
    curves{mask+1}=-logPrice./tau-physical;
end
for j=1:K
    for mask=0:2^K-1
        if bitget(mask,j), continue; end
        count=sum(bitget(mask,1:K)); weight=factorial(count)*factorial(K-count-1)/factorial(K);
        parts(:,:,j)=parts(:,:,j)+weight*(curves{bitset(mask,j)+1}-curves{mask+1});
    end
end
end

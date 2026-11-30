function parts = weeklyVasicekDecomposition(r,theta,rbar,sigma,lambda,Delta,nWeeks)
% Section 2.2.2: split fitted yields using both definitions in the handout.
% Each row is an observation; each column is a maturity in weeks.
r = r(:);
lambda = lambda(:);
validateattributes(lambda,{'double'},{'real','finite','nonempty'});
assert(isscalar(lambda) || numel(lambda)==numel(r),'Use one lambda or one lambda for each rate observation.');
nWeeks = nWeeks(:)';
validateattributes(r,{'double'},{'real','finite','nonempty'});
validateattributes(nWeeks,{'double'},{'integer','positive','nonempty'});
tau = nWeeks*Delta;
[alpha,beta] = weeklyVasicekCoefficients(theta,rbar,sigma,0,Delta,max(nWeeks));
[atOne,B] = weeklyVasicekCoefficients(theta,rbar,sigma,1,Delta,max(nWeeks));
pick = nWeeks+1; % array position 1 stores maturity zero
% A is affine in lambda. In rolling mode each row uses that week's lambda,
% held fixed across the bond's maturity, just as in the pricing step.
parts.modelYield = -(alpha(pick)+lambda*(atOne(pick)-alpha(pick))+r*B(pick))./tau;

% Exact version: set lambda to zero but keep the random rate movements.
% This is -log(E_P[exp(-Delta*sum(rates))])/tau, not the average expected rate.
parts.exactRate = -(alpha(pick)+r*beta(pick))./tau;
% The independent premium expression in the handout sums B_0 through
% B_(n-1). B_0 is zero; array index n in cumsum(B) ends at B_(n-1).
sumB = cumsum(B);
parts.premiumFormula = (sigma*lambda)*sumB(nWeeks)./tau;
% This expression avoids round-off changes with r when lambda is constant.
parts.exactPremium = parts.premiumFormula+zeros(numel(r),numel(nWeeks));

% Simple version: average E_P[r_(t+i)] over i=0,...,n-1. It starts with
% today's known rate, not next week's rate. The geometric sum avoids a loop.
weight = (1-(1-theta).^nWeeks)./(nWeeks*theta);
parts.averageRate = rbar+(r-rbar)*weight;

% The exact component includes uncertainty inside the exponential. This gap
% is often called the convexity adjustment. It is nonnegative in this model.
parts.convexity = parts.averageRate-parts.exactRate;
parts.approxPremium = parts.exactPremium-parts.convexity;

end

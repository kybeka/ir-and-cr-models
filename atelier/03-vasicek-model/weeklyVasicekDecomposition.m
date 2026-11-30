function parts = weeklyVasicekDecomposition(r,theta,rbar,sigma,lambda,Delta,nWeeks)
% Section 2.2.2: split fitted yields using both definitions in the handout.
% Each row is an observation; each column is a maturity in weeks.
r = r(:);
nWeeks = nWeeks(:)';
validateattributes(r,{'double'},{'real','finite','nonempty'});
validateattributes(nWeeks,{'double'},{'integer','positive','nonempty'});
tau = nWeeks*Delta;
[A,B] = weeklyVasicekCoefficients(theta,rbar,sigma,lambda,Delta,max(nWeeks));
[alpha,beta] = weeklyVasicekCoefficients(theta,rbar,sigma,0,Delta,max(nWeeks));
pick = nWeeks+1; % array position 1 stores maturity zero
parts.modelYield = -(A(pick)+r*B(pick))./tau;

% Exact version: set lambda to zero but keep the random rate movements.
% This is -log(E_P[exp(-Delta*sum(rates))])/tau, not the average expected rate.
parts.exactRate = -(alpha(pick)+r*beta(pick))./tau;
parts.exactPremium = parts.modelYield-parts.exactRate;

% Simple version: average E_P[r_(t+i)] over i=0,...,n-1. It starts with
% today's known rate, not next week's rate. The geometric sum avoids a loop.
weight = (1-(1-theta).^nWeeks)./(nWeeks*theta);
parts.averageRate = rbar+(r-rbar)*weight;
parts.approxPremium = parts.modelYield-parts.averageRate;

% The exact component includes uncertainty inside the exponential. This gap
% is often called the convexity adjustment. It is nonnegative in this model.
parts.convexity = parts.averageRate-parts.exactRate;

% Independent expression printed in the handout. Index n in cumsum(B) sums
% B_0 through B_(n-1); B_0=0, so this is sum(B_k), k=1,...,n-1.
sumB = cumsum(B);
parts.premiumFormula = sigma*lambda*sumB(nWeeks)./tau;
end

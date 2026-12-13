function coefficients = nFactorAffineCoefficients(A,B,Sigma,Delta,maxSteps,Lambda)
% Handout (12). Column n+1 holds the n-period coefficients, including n=0.
K=numel(A);
validateattributes(A,{'numeric'},{'column','real','finite','nonempty'});
validateattributes(B,{'numeric'},{'size',[K K],'real','finite'});
validateattributes(Sigma,{'numeric'},{'size',[K K],'real','finite'});
validateattributes(Lambda,{'numeric'},{'size',[K K],'real','finite'});
validateattributes(Delta,{'numeric'},{'scalar','real','finite','positive'});
validateattributes(maxSteps,{'numeric'},{'scalar','integer','positive','finite'});
transition=B-Sigma*Lambda; Omega=Sigma*Sigma';
base=zeros(1,maxSteps+1); loading=zeros(K,maxSteps+1); sensitivity=zeros(K,maxSteps+1);
short=zeros(K,1); short(1)=Delta;
for n=1:maxSteps
    previous=loading(:,n);
    loading(:,n+1)=transition'*previous-short;
    base(n+1)=base(n)+previous'*A+.5*previous'*Omega*previous;
    sensitivity(:,n+1)=sensitivity(:,n)-Sigma'*previous;
end
assert(all(isfinite([base;loading;sensitivity]),'all'), ...
    'The bond recursion overflowed. Check the pricing dynamics and maturities.');
coefficients=struct('BaseA',base,'B',loading,'RiskSensitivity',sensitivity, ...
    'PricingTransition',transition,'Delta',Delta);
end

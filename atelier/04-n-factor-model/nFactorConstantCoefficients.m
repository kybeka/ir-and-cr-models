function coefficients = nFactorConstantCoefficients(A,B,Sigma,Delta,maxSteps)
% Handout (12), with constant lambda and r = first state. Column 1 is n = 0.
validateattributes(A,{'numeric'},{'column','real','finite','nonempty'});
K=numel(A);
validateattributes(B,{'numeric'},{'size',[K K],'real','finite'});
validateattributes(Sigma,{'numeric'},{'size',[K K],'real','finite'});
validateattributes(Delta,{'numeric'},{'scalar','real','finite','positive'});
validateattributes(maxSteps,{'numeric'},{'scalar','integer','positive','finite'});
Omega=Sigma*Sigma'; intercept=zeros(1,maxSteps+1); loading=zeros(K,maxSteps+1);
sensitivity=zeros(K,maxSteps+1); short=zeros(K,1); short(1)=Delta;
for n=1:maxSteps
    previous=loading(:,n);
    loading(:,n+1)=B'*previous-short;
    intercept(n+1)=intercept(n)+previous'*A+.5*previous'*Omega*previous;
    sensitivity(:,n+1)=sensitivity(:,n)-Sigma'*previous;
end
assert(all(isfinite([intercept;loading;sensitivity]),'all'),'The bond recursion overflowed. Check the fitted dynamics and maturities.');
coefficients=struct('ZeroRiskA',intercept,'B',loading,'RiskSensitivity',sensitivity,'Delta',Delta);
end

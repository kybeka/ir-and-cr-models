function curve = vasicekTheoryCurve(tau,shortRates,parameters)
% Continuous-time Vasicek illustration; inputs are chosen, not fitted to data.
if nargin<3, parameters=struct('Kappa',.2,'Rbar',.06,'Sigma',.03,'Lambda',-.015); end
validateattributes(tau,{'numeric'},{'vector','real','finite','nonnegative','nonempty'});
validateattributes(shortRates,{'numeric'},{'vector','real','finite','nonempty'});
k=parameters.Kappa; rb=parameters.Rbar; sg=parameters.Sigma; lm=parameters.Lambda;
validateattributes(k,{'numeric'},{'scalar','real','finite','positive'});
validateattributes(rb,{'numeric'},{'scalar','real','finite'});
validateattributes(sg,{'numeric'},{'scalar','real','finite','nonnegative'});
validateattributes(lm,{'numeric'},{'scalar','real','finite'});
tau=tau(:)'; r=shortRates(:);
qMean=rb-lm*sg/k; longYield=qMean-sg^2/(2*k^2);
B=-expm1(-k*tau)/k;
A=(B-tau)*longYield-sg^2*B.^2/(4*k);
yields=(r*B-A)./max(tau,realmin);
yields(:,tau==0)=repmat(r,1,sum(tau==0));
curve=struct('Tau',tau,'ShortRates',r,'Parameters',parameters,'Yields',yields, ...
    'A',A,'B',B,'RiskNeutralMean',qMean,'LongYield',longYield, ...
    'RiskAdjustment',-lm*sg/k,'ConvexityAdjustment',-sg^2/(2*k^2), ...
    'HalfLifeYears',log(2)/k,'Meaning',"Theoretical curves with chosen continuous-time parameters");
end

function fit = estimateRateAR1(x,y,sampleMean,options)
% Fit the weekly rate equation; the reference anchors rbar only when selected.
if ~isfield(options,'RateEstimator'), options.RateEstimator='Plain OLS'; end
if ~isfield(options,'ReferenceCalculation'), options.ReferenceCalculation=false; end
if ~isfield(options,'MaxRoot'), options.MaxRoot=Inf; end
validateattributes(options.MaxRoot,{'numeric'},{'scalar','real','positive'});
assert(options.MaxRoot<1 || isinf(options.MaxRoot),'A finite persistence cap must be below one.');
assert(ismember(options.RateEstimator,{'Plain OLS','Anchored OLS'}),'Choose Plain OLS or Anchored OLS.');
anchored=strcmp(options.RateEstimator,'Anchored OLS'); x=x(:); y=y(:); n=numel(x);
assert(n>2 && all(isfinite([x;y])),'At least three finite rate pairs are needed.');
assert(numel(y)==n,'Current and next-week rates must have matching lengths.');
Z=[ones(n,1),x];
assert(rank(Z)==2,'The lagged rates do not vary enough to estimate this equation.');
if anchored
    gap=sampleMean-x; change=y-x;
    assert(gap'*gap>0,'The rate has no variation around the sample mean.');
    b=1-(gap'*change)/(gap'*gap);
else
    coefficients=Z\y; b=coefficients(2);
end
rawB=b;
if abs(b)>options.MaxRoot, b=sign(b)*options.MaxRoot; end
if anchored, a=(1-b)*sampleMean; else, a=mean(y)-b*mean(x); end
fitted=a+b*x; residual=y-fitted; theta=1-b;
df=n-2+anchored;
sigma=sqrt(sum(residual.^2)/df);
if options.ReferenceCalculation
    if anchored, sigma=sqrt(sum(residual.^2)/(n-1)); else, sigma=std(residual); end
end
rbar=NaN; if abs(theta)>eps, rbar=a/theta; end
if anchored, rbar=sampleMean; end
seRbar=NaN;
if anchored
    seTheta=sigma/sqrt(gap'*gap);
    if theta>0, seRbar=sigma/(theta*sqrt(n)); end
else
    V=(residual'*residual)/(n-2)*((Z'*Z)\eye(2));
    seTheta=sqrt(V(2,2));
    if abs(theta)>eps
        gradient=[1;rbar]/theta; seRbar=sqrt(max(0,gradient'*V*gradient));
    end
end
halfLife=NaN; if b>0 && b<1, halfLife=log(.5)/log(b)/52; end
fit=struct('a',a,'b',b,'theta',theta,'rbar',rbar,'sigma',sigma,'Fitted',fitted,'Residual',residual, ...
    'RawPersistence',rawB,'WasCapped',b~=rawB,'MaxRoot',options.MaxRoot,'Estimator',options.RateEstimator, ...
    'HalfLifeYears',halfLife,'StandardErrors',struct('theta',seTheta,'rbar',seRbar,'sigma',sigma/sqrt(2*(n-1))), ...
    'MeanReverting',b>0 && b<1,'Stable',abs(b)<1,'ReferenceCalculation',options.ReferenceCalculation);
end

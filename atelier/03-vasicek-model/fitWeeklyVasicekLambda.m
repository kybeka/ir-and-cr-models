function fit = fitWeeklyVasicekLambda(base,sensitivity,tau,yields,objective,makeCurve,estimator)
% For fixed step 1 parameters, log prices are base + lambda * sensitivity.
if nargin<6, makeCurve=true; end
if nargin<7, estimator='Plain LS'; end
assert(ismember(objective,{'Yield errors','Price errors'}),'Unknown pricing objective.');
assert(ismember(estimator,{'Plain LS','Weighted LS'}),'Unknown pricing estimator.');
weights=ones(size(tau));
if strcmp(objective,'Yield errors'), target=yields; else, target=exp(-yields.*tau); end
if strcmp(estimator,'Weighted LS')
    initial=fitWeeklyVasicekLambda(base,sensitivity,tau,yields,objective,false,'Plain LS');
    if strcmp(objective,'Yield errors')
        residual=-((base+initial.Lambda*sensitivity)./tau)-target;
    else
        residual=exp(base+initial.Lambda*sensitivity)-target;
    end
    variance=var(residual,0,1);
    % A small floor keeps an almost noiseless maturity from dominating the fit.
    floorVariance=max(max(variance)*1e-6,eps(max(1,max(abs(target),[],'all')))^2);
    weights=1./max(variance,floorVariance); weights=weights/mean(weights);
end
if strcmp(objective,'Yield errors')
    y0=-base./tau; dy=-sensitivity./tau;
    lambda=sum((yields-y0).*dy.*weights,'all')/(size(base,1)*sum(dy.^2.*weights));
    loss=@(candidate) mean((-((base+candidate*sensitivity)./tau)-yields).^2.*weights,'all');
    method='OLS'; if strcmp(estimator,'Weighted LS'), method='WLS'; end
else
    loss=@(candidate) priceLoss(candidate,base,sensitivity,target,weights);
    [lambda,~,flag]=fminsearch(loss,0,optimset('Display','off','TolX',1e-10,'TolFun',1e-14));
    assert(flag>0,'The lambda fit did not converge.');
    method='NLS'; if strcmp(estimator,'Weighted LS'), method='Weighted NLS'; end
end
assert(isfinite(lambda),'The lambda fit is not finite.');
fit=struct('Lambda',lambda,'Loss',loss(lambda),'LossAtZero',loss(0),'Weights',weights,'Method',method);
fit.YieldRMSE=1e4*sqrt(mean((-((base+lambda*sensitivity)./tau)-yields).^2,'all'));
if makeCurve
    width=max(0.05,2*abs(lambda));
    fit.Grid=sort(unique([linspace(lambda-width,lambda+width,101),lambda]));
    fit.LossGrid=arrayfun(loss,fit.Grid);
end
end

function value=priceLoss(lambda,base,sensitivity,target,weights)
value=mean((exp(base+lambda*sensitivity)-target).^2.*weights,'all');
if ~isfinite(value), value=realmax; end
end

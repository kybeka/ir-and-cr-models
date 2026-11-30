function fit = fitWeeklyVasicekLambda(base,sensitivity,tau,yields,objective,makeCurve)
% For fixed step 1 parameters, log prices are base + lambda * sensitivity.
if nargin<6, makeCurve=true; end
assert(ismember(objective,{'Yield errors','Price errors'}),'Unknown pricing objective.');
if strcmp(objective,'Yield errors')
    y0=-base./tau; dy=-sensitivity./tau;
    lambda=sum((yields-y0).*dy,'all')/(size(base,1)*sum(dy.^2));
    loss=@(candidate) mean((-((base+candidate*sensitivity)./tau)-yields).^2,'all');
else
    prices=exp(-yields.*tau);
    loss=@(candidate) priceLoss(candidate,base,sensitivity,prices);
    [lambda,~,flag]=fminsearch(loss,0,optimset('Display','off','TolX',1e-10,'TolFun',1e-14));
    assert(flag>0,'The lambda fit did not converge.');
end
assert(isfinite(lambda),'The lambda fit is not finite.');
fit=struct('Lambda',lambda,'Loss',loss(lambda),'LossAtZero',loss(0));
fit.YieldRMSE=1e4*sqrt(mean((-((base+lambda*sensitivity)./tau)-yields).^2,'all'));
if makeCurve
    width=max(0.05,2*abs(lambda));
    fit.Grid=sort(unique([linspace(lambda-width,lambda+width,101),lambda]));
    fit.LossGrid=arrayfun(loss,fit.Grid);
end
end

function value=priceLoss(lambda,base,sensitivity,target)
value=mean((exp(base+lambda*sensitivity)-target).^2,'all');
if ~isfinite(value), value=realmax; end
end

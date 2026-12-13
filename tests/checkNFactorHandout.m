function checkNFactorHandout
% Check (9)-(12), section 3.3, and forwards against separate calculations.
root=fileparts(fileparts(mfilename('fullpath'))); addpath(genpath(fullfile(root,'atelier')));
rng(11); A=[.0002;.00001]; B=[.99 .003;0 .97]; Sigma=[.001 0;.0003 .0008];
Omega=Sigma*Sigma'; X=.01*randn(240,2)+[.02 .001]; D=1/52; tau=[D .25 .5 1 2 5 10];
lambda=[-.03;.02]; slopes=[3;-5]; Lambda=diag(slopes);
c=nFactorAffineCoefficients(A,B,Sigma,D,520,Lambda); pick=round(tau/D)+1;
bondA=c.BaseA+lambda'*c.RiskSensitivity;
Y=-(bondA(pick)+X*c.B(:,pick))./tau;
f=fitNFactorRiskPrices(A,B,Omega,X,tau,Y,D,true(2,1),zeros(2,1),struct('StateDependent',true));
assert(f.YieldRMSE<1e-4 && max(abs(f.Lambda0-lambda))<1e-5);
assert(max(abs(diag(f.StatePriceMatrix)-slopes))<1e-3);
ignored=fitNFactorRiskPrices(A,B,Omega,X,tau,Y,D,true(2,1),zeros(2,1), ...
    struct('StateDependent',true,'FixedStatePrices',[123;-70]));
assert(norm(ignored.StatePriceMatrix-f.StatePriceMatrix)<1e-10,'A checked slope used the stored fixed coefficient.');
assert(max(abs(f.AppliedLambda-lambda'-X*Lambda'),[],'all')<1e-5);
assert(max(abs(sum(f.PremiumByShock,3)-f.TermPremium),[],'all')<1e-10);
assert(max(abs(f.RateConstant+sum(f.RateByState,3)-f.ExactRateYields),[],'all')<1e-10);
assert(max(abs(f.PremiumConstant+sum(f.PremiumByState,3)-f.TermPremium),[],'all')<1e-10);
fixed=struct('StateDependent',true,'StateFreeMask',[false;true],'FixedStatePrices',[slopes(1);0]);
g=fitNFactorRiskPrices(A,B,Omega,X,tau,Y,D,[false;true],[lambda(1);0],fixed);
assert(g.YieldRMSE<1e-4 && g.Lambda0(1)==lambda(1) && g.StatePriceMatrix(1,1)==slopes(1));
assert(max(abs(f.ForwardRates(:,1)-X(:,1)))<1e-10,'The first forward must be the short rate.');
for n=[1 13 52 520]
    x=X(7,:)'; aq=A-Sigma*lambda; bq=B-Sigma*Lambda;
    % Accumulate the short-rate sum as an extra Gaussian state. This uses
    % conditional means and variances, independently of the bond recursion.
    F=[bq,zeros(2,1);1,0,1]; drift=[aq;0]; noise=[Sigma;zeros(1,2)];
    meanState=[x;0]; covariance=zeros(3);
    for step=1:n
        meanState=F*meanState+drift; covariance=F*covariance*F'+noise*noise';
    end
    logPrice=-D*meanState(3)+.5*D^2*covariance(3,3);
    assert(abs(logPrice-(bondA(n+1)+c.B(:,n+1)'*x))<1e-11);
    ell=lambda+Lambda*x; previousA=bondA(n); previousB=c.B(:,n);
    kernelLog=-x(1)*D-.5*(ell'*ell)+previousA+previousB'*(A+B*x) ...
        +.5*sum((Sigma'*previousB-ell).^2);
    assert(abs(kernelLog-logPrice)<1e-11,'The state-dependent pricing kernel and recursion disagree.');
end
forward=-(bondA(pick)-bondA(pick-1)+X*(c.B(:,pick)-c.B(:,pick-1)))/D;
assert(max(abs(forward-f.ForwardRates),[],'all')<1e-7);
zero=struct('StateDependent',true,'StateFreeMask',false(2,1));
z=fitNFactorRiskPrices(A,B,Omega,X,tau,Y,D,true(2,1),zeros(2,1),zero);
baseline=fitNFactorRiskPrices(A,B,Omega,X,tau,Y,D,true(2,1));
assert(max(abs(z.ModelYields-baseline.ModelYields),[],'all')<1e-12);
assert(~any(z.PremiumByState(:)),'Constant risk prices must give zero state-dependent premium contributions.');
dates=datetime(2010,1,1)+calweeks((0:size(X,1)-1)');
rolling=fixed; rolling.RollingLambda=true; rolling.WindowWeeks=10; rolling.Dates=dates;
r=fitNFactorRiskPrices(A,B,Omega,X,tau,Y,D,[false;true],[lambda(1);0],rolling);
assert(r.Rows(1)==10 && max(abs(r.ModelYields-Y(r.Rows,:)),[],'all')<1e-7);
fprintf('PASS: full handout pricing kernel, diagonal state prices, fixed controls, Gaussian bond prices, state and shock decompositions, forwards and rolling intercepts\n');
end

function checkNFactorRiskPrices
% Known prices and a separate stacked LS solve check the selected risk terms.
root=fileparts(fileparts(mfilename('fullpath'))); initialPath=path;
restorePath=onCleanup(@() path(initialPath));
addpath(fullfile(root,'atelier','04-n-factor-model'),fullfile(root,'atelier','03-vasicek-model'));
theta=.03; rbar=.025; sigma=.001; Delta=1/52; lambda=-.08; nMax=520;
c=nFactorConstantCoefficients(theta*rbar,1-theta,sigma,Delta,nMax);
[a,b]=weeklyVasicekCoefficients(theta,rbar,sigma,lambda,Delta,nMax);
assert(max(abs(c.ZeroRiskA+lambda*c.RiskSensitivity-a))<1e-12);
assert(max(abs(c.B-b))<1e-12 && c.ZeroRiskA(2)==0 && c.B(2)==-Delta);
zero=nFactorConstantCoefficients(theta*rbar,1-theta,0,Delta,52);
assert(all(zero.RiskSensitivity==0,'all'));
A=[.0001;-.00002]; B=[.93 .02;.01 .98]; Sigma=[.001 0;.0004 .002]; Omega=Sigma*Sigma';
t=(1:120)'; states=[.02+.006*sin(t/7),.01*cos(t/11)]; tau=[1/52 .25 1 2 5 10];
truth=[-.04;-.12]; yields=directYields(A,B,Sigma,truth,states,tau,Delta);
both=fitNFactorRiskPrices(A,B,Omega,states,tau,yields,Delta,[true true]);
assert(max(abs(both.Lambda-truth))<1e-8 && both.YieldRMSE<1e-8);
assert(norm(both.Sigma*both.Sigma'-Omega,'fro')<1e-15 && istril(both.Sigma));
assert(norm(both.A_Q-(A-Sigma*truth))<1e-12 && isequal(both.B_Q,B));
assert(max(abs(both.ModelYields(:,1)-states(:,1)))<1e-12);
level=fitNFactorRiskPrices(A,B,Omega,states,tau,yields,Delta,[false true]);
assert(level.Lambda(1)==0 && level.FreeMask(2));
stacked=repelem(level.Exposure(:,2),size(states,1),1); target=yields-level.ExactRateYields;
independent=stacked\target(:);
assert(abs(level.Lambda(2)-independent)<1e-10);
shortOnly=fitNFactorRiskPrices(A,B,Omega,states,tau,yields,Delta,[true false]);
shortDesign=repelem(shortOnly.Exposure(:,1),size(states,1),1);
assert(shortOnly.Lambda(2)==0 && abs(shortOnly.Lambda(1)-shortDesign\target(:))<1e-10);
none=fitNFactorRiskPrices(A,B,Omega,states,tau,yields,Delta,[false false]);
assert(all(none.Lambda==0) && isempty(none.ProfileIndices));
assert(isequal(none.ModelYields,none.ExactRateYields) && none.Loss==none.LossAtZero);
assert(both.Loss<=level.Loss+1e-16 && level.Loss<=none.Loss+1e-16);
assert(max(abs(level.TermPremium+level.ExactRateYields-level.ModelYields),[],'all')<1e-14);
assert(max(abs(level.ObservedModelGap+level.ModelYields-yields),[],'all')<1e-14);
assert(max(max(level.TermPremium,[],1)-min(level.TermPremium,[],1))<1e-12);
assert(abs(level.ProfileRMSE(51)-level.YieldRMSE)<1e-8);
levelTruth=directYields(A,B,Sigma,[0;-.15],states,tau,Delta);
recovered=fitNFactorRiskPrices(A,B,Omega,states,tau,levelTruth,Delta,[false true]);
assert(abs(recovered.Lambda(2)+.15)<1e-10 && recovered.Lambda(1)==0);
fixed=fitNFactorRiskPrices(A,B,Omega,states,tau,yields,Delta,[false true],[truth(1);99]);
assert(fixed.Lambda(1)==truth(1) && abs(fixed.Lambda(2)-truth(2))<1e-10);
assert(fixed.FixedValues(2)==99,'A free coefficient must ignore its stored fixed input.');
fixedTarget=yields-fixed.ExactRateYields-truth(1)*fixed.Exposure(:,1)';
assert(abs(fixed.Lambda(2)-stacked\fixedTarget(:))<1e-10);
allFixed=fitNFactorRiskPrices(A,B,Omega,states,tau,yields,Delta,[false false],truth);
assert(isequal(allFixed.Lambda,truth) && allFixed.YieldRMSE<1e-8);
assert(allFixed.Method=="Fixed risk prices" && isempty(allFixed.ProfileIndices));
assert(max(abs(allFixed.TermPremium+allFixed.ExactRateYields-allFixed.ModelYields),[],'all')<1e-14);
for K=[3 4]
    transition=diag(linspace(.85,.99,K)); transition(1,2)=.025;
    drift=ones(K,1)*1e-5; shock=diag(linspace(.001,.003,K)); x=repmat(states(:,1),1,K);
    risk=zeros(K,1); risk(2)=-.1; mask=false(K,1); mask(2)=true;
    target=directYields(drift,transition,shock,risk,x,tau,Delta);
    fitted=fitNFactorRiskPrices(drift,transition,shock*shock',x,tau,target,Delta,mask);
    assert(abs(fitted.Lambda(2)+.1)<1e-10 && all(fitted.Lambda(~mask)==0));
end
bad={@() fitNFactorRiskPrices(A,B,Omega,states,tau,yields,Delta,true), ...
    @() fitNFactorRiskPrices(A,B,Omega,states,tau,yields,Delta,[false true],[0 NaN]), ...
    @() fitNFactorRiskPrices(A,B,Omega,states,tau,yields,Delta,[false true],0), ...
    @() fitNFactorRiskPrices(A,B,[1 2;2 1],states,tau,yields,Delta,[true true]), ...
    @() fitNFactorRiskPrices(A,B,[1 .2;0 1],states,tau,yields,Delta,[true true]), ...
    @() fitNFactorRiskPrices(A,B,Omega,states,.01,states(:,1),Delta,[true true]), ...
    @() fitNFactorRiskPrices(A,B,Omega,states,Delta,states(:,1),Delta,[true true])};
for k=1:numel(bad)
    rejected=false;
    try
        bad{k}();
    catch
        rejected=true;
    end
    assert(rejected,'Invalid or unidentified pricing inputs were accepted.');
end
fprintf('PASS: scalar Vasicek limit, independent bond recursions, selected/full/zero lambda LS, covariance, factor expansion, premium identities and input guards\n');
end

function yields=directYields(A,B,Sigma,lambda,states,tau,Delta)
K=numel(A); b=zeros(K,1); a=0; steps=round(tau/Delta); yields=zeros(size(states,1),numel(tau));
short=zeros(K,1); short(1)=1;
for n=1:max(steps)
    old=b; a=a+old'*(A-Sigma*lambda)+.5*old'*(Sigma*Sigma')*old;
    b=B'*old-Delta*short;
    pick=find(steps==n);
    for j=pick, yields(:,j)=-(a+states*b)/tau(j); end
end
end

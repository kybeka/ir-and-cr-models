function fit = fitNFactorRiskPrices(A,B,Omega,states,maturities,yields,Delta,freeMask,fixedValues)
% Fit checked risk prices, holding the other coefficients at supplied values.
K=numel(A); validateattributes(states,{'numeric'},{'2d','real','finite','nonempty'});
assert(size(states,2)==K,'The state columns must match the VAR coefficients.');
validateattributes(maturities,{'numeric'},{'vector','real','finite','positive','nonempty'});
tau=maturities(:)'; validateattributes(yields,{'numeric'},{'size',[size(states,1),numel(tau)],'real','finite'});
validateattributes(freeMask,{'logical'},{'vector','numel',K}); freeMask=freeMask(:);
if nargin<9, fixedValues=zeros(K,1); end
validateattributes(fixedValues,{'numeric'},{'vector','numel',K,'real','finite'}); fixedValues=fixedValues(:);
validateattributes(Omega,{'numeric'},{'size',[K K],'real','finite'});
scale=max(norm(Omega,'fro'),eps);
assert(norm(Omega-Omega','fro')<=1e-10*scale,'The shock covariance must be symmetric.');
[Sigma,flag]=chol((Omega+Omega')/2,'lower');
assert(flag==0,'Pricing needs a positive-definite shock covariance to assign the lambdas in state order.');
steps=round(tau/Delta);
assert(all(steps>=1) && all(abs(tau/Delta-steps)<1e-8),'Each maturity must be an exact number of model steps.');
coefficients=nFactorConstantCoefficients(A,B,Sigma,Delta,max(steps)); pick=steps+1;
loadings=coefficients.B(:,pick); a0=coefficients.ZeroRiskA(pick);
sensitivity=coefficients.RiskSensitivity(:,pick);
zeroRiskYields=-(a0+states*loadings)./tau;
exposure=-sensitivity'./tau'; design=exposure(:,freeMask);
lambda=fixedValues; lambda(freeMask)=0; condition=NaN; designRank=0;
fixedBase=zeroRiskYields+(exposure*lambda)';
method="Fixed risk prices";
if any(freeMask)
    designRank=rank(design);
    assert(designRank==sum(freeMask),'These maturities cannot distinguish the selected lambdas. Select fewer lambdas or more maturities.');
    % The exposures are constant across dates; averaging is the full-sample LS solve.
    lambda(freeMask)=design\mean(yields-fixedBase,1)';
    condition=cond(design);
    method="OLS on yield errors";
end
pricedA=a0+lambda'*sensitivity;
modelYields=-(pricedA+states*loadings)./tau;
assert(all(isfinite(modelYields),'all'),'The pricing fit did not produce finite yields.');
residual=modelYields-yields; loss=mean(residual.^2,'all');
termPremium=modelYields-zeroRiskYields; observedGap=yields-modelYields;
fitTable=table(tau',100*mean(yields,1)',100*mean(modelYields,1)', ...
    1e4*sqrt(mean(residual.^2,1))',1e4*mean(residual,1)', ...
    'VariableNames',{'Years','Observed_pct','Model_pct','RMSE_bp','Bias_bp'});
indices=find(freeMask); grids=zeros(101,numel(indices)); profiles=grids;
for j=1:numel(indices)
    k=indices(j); width=max(.05,2*abs(lambda(k)));
    grids(:,j)=linspace(lambda(k)-width,lambda(k)+width,101)';
    shift=grids(:,j)-lambda(k);
    gradient=2*mean(residual.*exposure(:,k)','all'); curvature=mean(exposure(:,k).^2);
    profiles(:,j)=1e4*sqrt(max(0,loss+gradient*shift+curvature*shift.^2));
end
fit=struct('Lambda',lambda,'FreeMask',freeMask,'FixedValues',fixedValues,'StateCount',K,'Sigma',Sigma,'Omega',Omega, ...
    'ShockConvention',"Lower-triangular Cholesky in state order; Omega = Sigma * Sigma'", ...
    'Delta',Delta,'Maturities',tau,'ModelYields',modelYields,'ObservedYields',yields, ...
    'ExactRateYields',zeroRiskYields,'TermPremium',termPremium,'ObservedModelGap',observedGap, ...
    'A_Q',A-Sigma*lambda,'B_Q',B,'BondA',pricedA,'BondB',loadings,'Exposure',exposure, ...
    'FitTable',fitTable,'YieldRMSE',1e4*sqrt(loss),'Loss',loss, ...
    'LossAtZero',mean((zeroRiskYields-yields).^2,'all'),'DesignCondition',condition,'DesignRank',designRank, ...
    'ProfileIndices',indices,'ProfileGrids',grids,'ProfileRMSE',profiles,'Method',method, ...
    'Specification',"Constant lambda vector; state-dependent Lambda matrix fixed at zero");
end

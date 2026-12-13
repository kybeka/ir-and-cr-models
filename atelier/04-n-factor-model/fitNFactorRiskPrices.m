function fit = fitNFactorRiskPrices(A,B,Omega,states,maturities,yields,Delta,freeMask,fixedValues,options)
% Fit constant shock prices or the handout's diagonal state-dependent prices.
if nargin<9, fixedValues=zeros(numel(A),1); end
if nargin<10, options=struct(); end
if isfield(options,'StateDependent') && options.StateDependent
    fit=fitNFactorStateRiskPrices(A,B,Omega,states,maturities,yields,Delta,freeMask,fixedValues,options);
else
    fit=fitConstantRiskPrices(A,B,Omega,states,maturities,yields,Delta,freeMask,fixedValues,options);
end
fit=completeNFactorPricing(A,B,states,fit);
end

function fit = fitConstantRiskPrices(A,B,Omega,states,maturities,yields,Delta,freeMask,fixedValues,options)
% Fit checked risk prices, holding the other coefficients at supplied values.
K=numel(A); validateattributes(states,{'numeric'},{'2d','real','finite','nonempty'});
assert(size(states,2)==K,'The state columns must match the VAR coefficients.');
validateattributes(maturities,{'numeric'},{'vector','real','finite','positive','nonempty'});
tau=maturities(:)'; validateattributes(yields,{'numeric'},{'size',[size(states,1),numel(tau)],'real','finite'});
validateattributes(freeMask,{'logical'},{'vector','numel',K}); freeMask=freeMask(:);
if nargin<9, fixedValues=zeros(K,1); end
if nargin<10, options=struct(); end
if ~isfield(options,'RollingLambda'), options.RollingLambda=false; end
if ~isfield(options,'WindowWeeks'), options.WindowWeeks=10; end
if ~isfield(options,'CalibrationMask'), options.CalibrationMask=true(size(tau)); end
calibrationMask=logical(options.CalibrationMask(:)');
assert(numel(calibrationMask)==numel(tau) && any(calibrationMask),'Choose at least one maturity to fit.');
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
exposure=-sensitivity'./tau'; design=exposure(calibrationMask,freeMask);
lambda=fixedValues; lambda(freeMask)=0; condition=NaN; designRank=0;
fixedBase=zeroRiskYields+(exposure*lambda)';
method="Fixed risk prices";
if any(freeMask)
    designRank=rank(design);
    assert(designRank==sum(freeMask),'These maturities cannot distinguish the selected lambdas. Select fewer lambdas or more maturities.');
    % The exposures are constant across dates; averaging is the full-sample LS solve.
    lambda(freeMask)=design\mean(yields(:,calibrationMask)-fixedBase(:,calibrationMask),1)';
    condition=cond(design);
    method="OLS on yield errors";
end
pricedA=a0+lambda'*sensitivity;
rows=(1:size(states,1))'; appliedLambda=repmat(lambda',numel(rows),1);
if options.RollingLambda
    W=options.WindowWeeks;
    validateattributes(W,{'numeric'},{'scalar','integer','>=',10,'<=',size(states,1)});
    rows=(W:size(states,1))';
    if isfield(options,'Dates')
        assert(numel(options.Dates)==size(states,1),'Pricing dates must match the state sample.');
        consecutive=options.Dates(2:end)==options.Dates(1:end-1)+caldays(7);
        if abs(Delta-1/12)<1e-12
            consecutive=options.Dates(2:end)==options.Dates(1:end-1)+calmonths(1);
        end
        valid=arrayfun(@(last) all(consecutive(last-W+1:last-1)),rows);
        rows=rows(valid);
    end
    assert(~isempty(rows),'No complete consecutive rolling windows are available.');
    appliedLambda=repmat(fixedValues',size(states,1),1); appliedLambda(:,freeMask)=0;
    if any(freeMask)
        residualMean=movmean(yields-fixedBase,[W-1 0],1);
        appliedLambda(rows,freeMask)=(design\residualMean(rows,calibrationMask)')';
    end
    method="Rolling OLS on yield errors";
end
appliedLambda=appliedLambda(rows,:);
zeroRiskYields=zeroRiskYields(rows,:); yields=yields(rows,:);
modelYields=zeroRiskYields+appliedLambda*exposure';
assert(all(isfinite(modelYields),'all'),'The pricing fit did not produce finite yields.');
residual=modelYields-yields; loss=mean(residual(:,calibrationMask).^2,'all');
termPremium=modelYields-zeroRiskYields; observedGap=yields-modelYields;
fitTable=table(tau',100*mean(yields,1)',100*mean(modelYields,1)', ...
    1e4*sqrt(mean(residual.^2,1))',1e4*mean(residual,1)', ...
    'VariableNames',{'Years','Observed_pct','Model_pct','RMSE_bp','Bias_bp'});
fitTable.Fitted=calibrationMask';
meanLambda=mean(appliedLambda,1)'; meanLambda(~freeMask)=fixedValues(~freeMask);
indices=find(freeMask);
if options.RollingLambda, indices=[]; end
grids=zeros(101,numel(indices)); profiles=grids;
for j=1:numel(indices)
    k=indices(j); width=max(.05,2*abs(lambda(k)));
    grids(:,j)=linspace(lambda(k)-width,lambda(k)+width,101)';
    shift=grids(:,j)-lambda(k);
    gradient=2*mean(residual(:,calibrationMask).*exposure(calibrationMask,k)','all');
    curvature=mean(exposure(calibrationMask,k).^2);
    profiles(:,j)=1e4*sqrt(max(0,loss+gradient*shift+curvature*shift.^2));
end
fit=struct('Lambda',lambda,'FreeMask',freeMask,'FixedValues',fixedValues,'StateCount',K,'Sigma',Sigma,'Omega',Omega, ...
    'ShockConvention',"Lower-triangular Cholesky in state order; Omega = Sigma * Sigma'", ...
    'Delta',Delta,'Maturities',tau,'ModelYields',modelYields,'ObservedYields',yields, ...
    'ExactRateYields',zeroRiskYields,'TermPremium',termPremium,'ObservedModelGap',observedGap, ...
    'A_Q',A-Sigma*lambda,'B_Q',B,'BondA',pricedA,'BondB',loadings,'Exposure',exposure, ...
    'FitTable',fitTable,'YieldRMSE',1e4*sqrt(loss),'Loss',loss, ...
    'LossAtZero',mean((zeroRiskYields(:,calibrationMask)-yields(:,calibrationMask)).^2,'all'), ...
    'Rows',rows,'AppliedLambda',appliedLambda,'FullSampleLambda',lambda,'MeanLambda',meanLambda, ...
    'LatestLambda',appliedLambda(end,:)','RollingLambda',options.RollingLambda,'WindowWeeks',options.WindowWeeks, ...
    'CalibrationMask',calibrationMask,'AppliedBondA',a0+appliedLambda*sensitivity, ...
    'DesignCondition',condition,'DesignRank',designRank, ...
    'ProfileIndices',indices,'ProfileGrids',grids,'ProfileRMSE',profiles,'Method',method, ...
    'Specification',"Constant lambda vector; state-dependent Lambda matrix fixed at zero");
end

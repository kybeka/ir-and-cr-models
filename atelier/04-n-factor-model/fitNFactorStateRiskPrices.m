function fit = fitNFactorStateRiskPrices(A,B,Omega,states,maturities,yields,Delta,freeMask,fixedValues,options)
% Fit lambda_t = lambda0 + diag(slopes)*X_t, with physical dynamics held fixed.
% For each proposed diagonal Lambda, lambda0 has an exact least-squares solve.
if ~isfield(options,'WindowWeeks'), options.WindowWeeks=10; end
constantOptions=options; constantOptions.StateDependent=false; constantOptions.RollingLambda=false;
fit=fitNFactorRiskPrices(A,B,Omega,states,maturities,yields,Delta,freeMask,fixedValues,constantOptions);
K=numel(A); tau=fit.Maturities; n=round(tau/Delta); selected=fit.CalibrationMask;
if ~isfield(options,'StateFreeMask'), options.StateFreeMask=freeMask; end
if ~isfield(options,'FixedStatePrices'), options.FixedStatePrices=zeros(K,1); end
if ~isfield(options,'InitialStatePrices'), options.InitialStatePrices=zeros(K,1); end
validateattributes(options.StateFreeMask,{'logical'},{'vector','numel',K});
validateattributes(options.FixedStatePrices,{'numeric'},{'vector','numel',K,'real','finite'});
validateattributes(options.InitialStatePrices,{'numeric'},{'vector','numel',K,'real','finite'});
stateFree=options.StateFreeMask(:); fixedSlopes=options.FixedStatePrices(:);
scale=diag(fit.Sigma); initial=options.InitialStatePrices(:).*scale;
indices=find(stateFree); starts=initial(indices)';
if numel(indices)>1, starts=[starts;starts+.001;starts-.001]; end
bestLoss=Inf; best=[]; bestExit=1; attempts=struct([]);
search=optimset('Display','off','MaxIter',900,'MaxFunEvals',1800,'TolX',1e-9,'TolFun',1e-7);
if isempty(indices)
    [bestLoss,best]=evaluate([]);
else
    for attempt=1:size(starts,1)
        [z,loss,flag,info]=fminsearch(@objective,starts(attempt,:),search);
        [checked,candidate]=evaluate(z);
        item=struct('LossBP2',loss,'ExitFlag',flag,'Iterations',info.iterations,'Evaluations',info.funcCount);
        if isempty(attempts), attempts=item; else, attempts(attempt)=item; end
        if checked<bestLoss && ~isempty(candidate), bestLoss=checked; best=candidate; bestExit=flag; end
    end
end
assert(~isempty(best) && isfinite(bestLoss),'State-price calibration did not find finite bond prices.');
assert(bestExit>0,'State-price calibration did not converge. Try fewer estimated slopes or another sample.');
fit.Lambda=best.Lambda0; fit.FullSampleLambda=best.Lambda0;
fit.StatePriceMatrix=diag(best.Slopes); fit.StateFreeMask=stateFree;
fit.FixedStatePrices=fixedSlopes; fit.StatePriceOptimization=struct('Attempts',attempts,'LossBP2',bestLoss,'Converged',bestExit>0);
lambda0=repmat(best.Lambda0',size(states,1),1); rows=(1:size(states,1))';
if isfield(options,'RollingLambda') && options.RollingLambda
    W=options.WindowWeeks; validateattributes(W,{'numeric'},{'scalar','integer','>=',10,'<=',size(states,1)});
    rows=(W:size(states,1))';
    if isfield(options,'Dates')
        assert(numel(options.Dates)==size(states,1),'Pricing dates must match the state sample.');
        consecutive=options.Dates(2:end)==options.Dates(1:end-1)+caldays(7);
        if abs(Delta-1/12)<1e-12, consecutive=options.Dates(2:end)==options.Dates(1:end-1)+calmonths(1); end
        rows=rows(arrayfun(@(last) all(consecutive(last-W+1:last-1)),rows));
    end
    assert(~isempty(rows),'No complete consecutive rolling windows are available.');
    lambda0=repmat(fixedValues(:)',size(states,1),1); lambda0(:,freeMask)=0;
    residualMean=movmean(yields-best.FixedBase,[W-1 0],1);
    lambda0(rows,freeMask)=(best.Design\residualMean(rows,selected)')';
    fit.Method="Diagonal state prices; rolling lambda0, full-sample Lambda held fixed";
else
    fit.Method="Diagonal state prices; profiled least squares on yield errors";
end
fit.Rows=rows; fit.AppliedLambda0=lambda0(rows,:); fit.AppliedLambda=fit.AppliedLambda0;
fit.ModelYields=best.BaseYields(rows,:)+fit.AppliedLambda0*best.Exposure';
fit.ObservedYields=yields(rows,:); fit.ExactRateYields=fit.ExactRateYields(rows,:);
residual=fit.ModelYields-fit.ObservedYields; fit.TermPremium=fit.ModelYields-fit.ExactRateYields;
fit.ObservedModelGap=-residual; fit.Exposure=best.Exposure;
fit.FitTable.Observed_pct=100*mean(fit.ObservedYields,1)'; fit.FitTable.Model_pct=100*mean(fit.ModelYields,1)';
fit.FitTable.RMSE_bp=1e4*sqrt(mean(residual.^2,1))'; fit.FitTable.Bias_bp=1e4*mean(residual,1)';
fit.Loss=mean(residual(:,selected).^2,'all'); fit.YieldRMSE=1e4*sqrt(fit.Loss);
fit.DesignCondition=NaN; fit.DesignRank=rank(best.Design);
if any(freeMask), fit.DesignCondition=cond(best.Design); end
fit.ProfileIndices=[]; fit.ProfileGrids=[]; fit.ProfileRMSE=[];
fit.RollingLambda=isfield(options,'RollingLambda') && options.RollingLambda;
if isfield(options,'WindowWeeks'), fit.WindowWeeks=options.WindowWeeks; end
fit.Specification="Handout (10)-(12): lambda_t = lambda0 + diagonal Lambda * X_t";
if ~fit.RollingLambda
    fit.ProfileIndices=find(freeMask); fit.ProfileGrids=zeros(101,sum(freeMask)); fit.ProfileRMSE=fit.ProfileGrids;
    for j=1:numel(fit.ProfileIndices)
        index=fit.ProfileIndices(j); width=max(.05,2*abs(fit.Lambda(index)));
        fit.ProfileGrids(:,j)=linspace(fit.Lambda(index)-width,fit.Lambda(index)+width,101)';
        shift=fit.ProfileGrids(:,j)-fit.Lambda(index);
        gradient=2*mean(residual(:,selected).*best.Exposure(selected,index)','all');
        curvature=mean(best.Exposure(selected,index).^2);
        fit.ProfileRMSE(:,j)=1e4*sqrt(max(0,fit.Loss+gradient*shift+curvature*shift.^2));
    end
end

    function loss=objective(z)
        [loss,~]=evaluate(z);
        if ~isfinite(loss), loss=1e20+sum(z.^2); end
    end

    function [loss,candidate]=evaluate(z)
        loss=Inf; candidate=[]; slopes=fixedSlopes;
        slopes(indices)=z(:)./scale(indices);
        try
            coefficients=nFactorAffineCoefficients(A,B,fit.Sigma,Delta,max(n),diag(slopes)); pick=n+1;
            base=-(coefficients.BaseA(pick)+states*coefficients.B(:,pick))./tau;
            exposure=-coefficients.RiskSensitivity(:,pick)'./tau'; design=exposure(selected,freeMask);
            if rank(design)<sum(freeMask), return; end
            lambda=fixedValues(:); lambda(freeMask)=0; fixedBase=base+(exposure*lambda)';
            if any(freeMask), lambda(freeMask)=design\mean(yields(:,selected)-fixedBase(:,selected),1)'; end
            residual=base+lambda'*exposure'-yields; loss=1e8*mean(residual(:,selected).^2,'all');
            if ~isfinite(loss), return; end
            candidate=struct('Lambda0',lambda,'Slopes',slopes,'BaseYields',base, ...
                'Exposure',exposure,'Design',design,'FixedBase',fixedBase);
        catch error
            if ~contains(error.message,'overflowed'), rethrow(error); end
        end
    end
end

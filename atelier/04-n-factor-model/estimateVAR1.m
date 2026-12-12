function model = estimateVAR1(dates,states,Delta,capEnabled,options)
% OLS for column states: X_next = A + B*X_now + u. Rows are observations.
if nargin<4, capEnabled=true; end
if nargin<5, options=struct(); end
if ~isfield(options,'RateEstimator'), options.RateEstimator='Plain OLS'; end
if ~isfield(options,'ReferenceCalculation'), options.ReferenceCalculation=false; end
if ~isfield(options,'RootCap'), options.RootCap=.95; end
if ~isfield(options,'RootThreshold'), options.RootThreshold=1; end
anchored=strcmp(options.RateEstimator,'Anchored OLS');
assert(anchored || strcmp(options.RateEstimator,'Plain OLS'),'Choose Plain OLS or Anchored OLS.');
assert(isdatetime(dates) && isvector(dates) && ~isempty(dates),'Dates must be a nonempty datetime vector.');
dates=dates(:);
assert(~any(isnat(dates)) && all(dates(2:end)>dates(1:end-1)),'Dates must be unique and increasing, without missing values.');
validateattributes(states,{'numeric'},{'2d','nonempty','real','finite'},mfilename,'states');
assert(size(states,1)==numel(dates),'Each state row must have a matching date.');
validateattributes(Delta,{'numeric'},{'scalar','real','finite','positive'},mfilename,'Delta');
validateattributes(capEnabled,{'logical'},{'scalar'},mfilename,'capEnabled');
states=full(double(states));
if abs(Delta-1/52)<1e-12
    pair=dates(2:end)==dates(1:end-1)+caldays(7);
elseif abs(Delta-1/12)<1e-12
    assert(all(dates==dateshift(dates,'start','month')),'Monthly dates must label the start of each month.');
    pair=dates(2:end)==dates(1:end-1)+calmonths(1);
else
    error('Use a weekly step of 1/52 or a monthly step of 1/12.');
end
current=states(1:end-1,:); current=current(pair,:);
next=states(2:end,:); next=next(pair,:);
pairStart=dates(1:end-1); pairStart=pairStart(pair);
pairDates=dates(2:end); pairDates=pairDates(pair);
N=size(current,1); K=size(states,2); coefficientsPerEquation=K+1-anchored; df=N-coefficientsPerEquation;
sampleMean=mean(states,1)';
if anchored
    design=current-sampleMean'; target=next-sampleMean';
else
    design=[ones(N,1),current]; target=next;
end
assert(df>0,'Choose more consecutive observations than the number of coefficients per equation.');
designRank=rank(design);
assert(designRank==coefficientsPerEquation,'The lagged states do not have enough independent variation to fit this VAR.');
coefficients=design\target; B=coefficients(end-K+1:end,:)';
if anchored, A=(eye(K)-B)*sampleMean; else, A=coefficients(1,:)'; end
transition=capVAR1Eigenvalues(B,options.RootCap,capEnabled,options.RootThreshold);
denominator=N; if options.ReferenceCalculation, denominator=N-1; end
original=summarize(A,B,current,next,df,denominator,transition.Original);
applied=original; note="Unrestricted OLS; no eigenvalues were changed.";
if anchored, note="Anchored OLS; sample means are held fixed."; end
if transition.WasAdjusted
    % With B fixed by the cap, this is the least-squares intercept for that B.
    B=transition.B;
    if anchored, A=(eye(K)-B)*sampleMean; else, A=mean(next,1)'-B*mean(current,1)'; end
    applied=summarize(A,B,current,next,df,denominator,transition.Applied);
    note="B was capped after OLS. The intercept, residuals and covariance were recalculated for the applied B.";
end
standardErrors=sqrt(diag((design'*design)\eye(size(design,2)))*diag((applied.Residual'*applied.Residual)/df)');
standardErrorsB=standardErrors(end-K+1:end,:)'; standardErrorsMean=nan(K,1); longRunStd=nan(K,1);
longRunMean=nan(K,1); longRunAvailable=false;
meanNote="No reliable stationary mean: the applied dynamics are unstable or near the unit boundary.";
meanSystem=eye(K)-applied.B;
if applied.Diagnostics.IsStable && ~applied.Diagnostics.NearUnitBoundary && rcond(meanSystem)>sqrt(eps)
    candidate=meanSystem\applied.A;
    if all(isfinite(candidate))
        longRunMean=candidate; longRunAvailable=true;
        if anchored, longRunMean=sampleMean; end
        meanNote="Stationary mean of the applied dynamics, (I-B)\\A.";
        M=meanSystem\eye(K);
        if anchored
            standardErrorsMean=sqrt(max(0,diag(M*applied.Omega*M')/N));
        else
            g=[1;longRunMean]; variance=(applied.Residual'*applied.Residual)/df;
            meanVariance=(g'*((design'*design)\g))*(M*variance*M');
            standardErrorsMean=sqrt(max(0,diag(meanVariance)));
        end
        P=reshape((eye(K^2)-kron(applied.B,applied.B))\applied.Omega(:),K,K);
        longRunStd=sqrt(max(0,diag(P)));
    end
end
model=struct('Dates',dates,'States',states,'Delta',Delta,'PairStart',pairStart,'PairDates',pairDates, ...
    'Current',current,'Next',next,'Fitted',applied.Fitted,'Residual',applied.Residual, ...
    'A',applied.A,'B',applied.B,'Omega',applied.Omega,'OmegaDF',applied.OmegaDF, ...
    'Sigma',applied.Sigma,'RMSE',applied.RMSE,'N',N,'DegreesOfFreedom',df,'SkippedPairs',sum(~pair), ...
    'DesignCondition',cond(design),'DesignRank',designRank,'CoefficientsPerEquation',coefficientsPerEquation, ...
    'Original',original,'Applied',applied,'Transition',transition,'LongRunMean',longRunMean, ...
    'LongRunMeanAvailable',longRunAvailable,'LongRunMeanNote',meanNote,'AdjustmentNote',note, ...
    'Estimator',string(options.RateEstimator),'ReferenceCalculation',options.ReferenceCalculation, ...
    'StandardErrorsB',standardErrorsB,'StandardErrorsMean',standardErrorsMean,'LongRunStd',longRunStd, ...
    'CovarianceDenominator',denominator,'CovarianceNormalization',"Residual cross-products divided by "+denominator, ...
    'OmegaDFNote',"Uses N minus coefficients per equation; after a cap this is a descriptive scaling, not an unbiasedness claim.");
end

function result=summarize(A,B,current,next,df,denominator,diagnostics)
fitted=current*B'+A'; residual=next-fitted; crossProducts=residual'*residual;
Omega=crossProducts/denominator;
result=struct('A',A,'B',B,'Fitted',fitted,'Residual',residual,'Omega',Omega, ...
    'OmegaDF',crossProducts/df,'Sigma',sqrt(diag(Omega)),'RMSE',sqrt(mean(residual.^2,1))', ...
    'Diagnostics',diagnostics);
end

function model = estimateVAR1(dates,states,Delta,capEnabled)
% OLS for column states: X_next = A + B*X_now + u. Rows are observations.
if nargin<4, capEnabled=true; end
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
N=size(current,1); K=size(states,2); df=N-K-1;
design=[ones(N,1),current];
assert(df>0,'Choose more consecutive observations than the number of coefficients per equation.');
designRank=rank(design);
assert(designRank==K+1,'The lagged states do not have enough independent variation to fit this VAR.');
coefficients=design\next;
A=coefficients(1,:)'; B=coefficients(2:end,:)';
transition=capVAR1Eigenvalues(B,.95,capEnabled);
original=summarize(A,B,current,next,df,transition.Original);
applied=original; note="Unrestricted OLS; no eigenvalues were changed.";
if transition.WasAdjusted
    % With B fixed by the cap, this is the least-squares intercept for that B.
    B=transition.B; A=mean(next,1)'-B*mean(current,1)';
    applied=summarize(A,B,current,next,df,transition.Applied);
    note="B was capped after OLS. The intercept, residuals and covariance were recalculated for the applied B.";
end
longRunMean=nan(K,1); longRunAvailable=false;
meanNote="No reliable stationary mean: the applied dynamics are unstable or near the unit boundary.";
meanSystem=eye(K)-applied.B;
if applied.Diagnostics.IsStable && ~applied.Diagnostics.NearUnitBoundary && rcond(meanSystem)>sqrt(eps)
    candidate=meanSystem\applied.A;
    if all(isfinite(candidate))
        longRunMean=candidate; longRunAvailable=true;
        meanNote="Stationary mean of the applied dynamics, (I-B)\\A.";
    end
end
model=struct('Dates',dates,'States',states,'Delta',Delta,'PairStart',pairStart,'PairDates',pairDates, ...
    'Current',current,'Next',next,'Fitted',applied.Fitted,'Residual',applied.Residual, ...
    'A',applied.A,'B',applied.B,'Omega',applied.Omega,'OmegaDF',applied.OmegaDF, ...
    'Sigma',applied.Sigma,'RMSE',applied.RMSE,'N',N,'DegreesOfFreedom',df,'SkippedPairs',sum(~pair), ...
    'DesignCondition',cond(design),'DesignRank',designRank,'CoefficientsPerEquation',K+1, ...
    'Original',original,'Applied',applied,'Transition',transition,'LongRunMean',longRunMean, ...
    'LongRunMeanAvailable',longRunAvailable,'LongRunMeanNote',meanNote,'AdjustmentNote',note, ...
    'CovarianceNormalization',"ML: residual cross-products divided by the number of pairs", ...
    'OmegaDFNote',"Uses N-K-1 from the unrestricted fit; after a cap this is a descriptive correction, not an unbiasedness claim.");
end

function result=summarize(A,B,current,next,df,diagnostics)
fitted=current*B'+A'; residual=next-fitted; crossProducts=residual'*residual;
Omega=crossProducts/size(current,1);
result=struct('A',A,'B',B,'Fitted',fitted,'Residual',residual,'Omega',Omega, ...
    'OmegaDF',crossProducts/df,'Sigma',sqrt(diag(Omega)),'RMSE',sqrt(mean(residual.^2,1))', ...
    'Diagnostics',diagnostics);
end

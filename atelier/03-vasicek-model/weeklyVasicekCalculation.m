function example = weeklyVasicekCalculation(model,stage,index,years,recursionStep)
% Text and numbers for the formula view, taken from the fitted model itself.
blocks=repmat(struct('Title','','Formula',{{}},'Values','','Note',''),4,1);
if strcmp(stage,'Estimation')
    index=min(index,numel(model.Residual));
    N=numel(model.Residual); sse=sum(model.Residual.^2);
    blocks(1).Title='1. Fit next week''s rate';
    blocks(1).Formula={'$r_{t+1}=a+b r_t+e_{t+1}$';'$\widehat{r}_{t+1}=\widehat{a}+\widehat{b}r_t$'};
    blocks(1).Values=sprintf('%.8f + %.8f x %.8f = %.8f\nObserved next rate: %.8f\nError: %.8f = %.2f bp', ...
        model.a,model.b,model.CurrentRate(index),model.Fitted(index),model.NextRate(index), ...
        model.Residual(index),1e4*model.Residual(index));
    blocks(1).Note='Choose a week to see one regression pair. The coefficients use all one-week pairs in the chosen sample.';
    blocks(2).Title='2. Find the weekly adjustment';
    blocks(2).Formula={'$\widehat{\theta}=1-\widehat{b}$'};
    blocks(2).Values=sprintf('1 - %.8f = %.8f\nThat closes %.3f%% of the gap each week.',model.b,model.theta,100*model.theta);
    blocks(2).Note='A small theta means slow movement toward the long-run rate. Theta is a weekly fraction, not an interest rate.';
    blocks(3).Title='3. Find the long-run rate';
    blocks(3).Formula={'$\widehat{a}=\widehat{\theta}\,\widehat{\bar r}$';'$\widehat{\bar r}=\frac{\widehat{a}}{\widehat{\theta}}$'};
    blocks(3).Values=sprintf('%.8f / %.8f = %.8f\nLong-run annual rate: %.4f%%\nPlain sample average: %.4f%%', ...
        model.a,model.theta,model.rbar,100*model.rbar,100*model.SampleMean);
    blocks(3).Note='Rbar is the regression-based long-run rate, not the plain sample average. It is already annualized. Small theta makes this ratio sensitive.';
    anchored=isfield(model.Settings,'RateEstimator') && strcmp(model.Settings.RateEstimator,'Anchored OLS');
    reference=isfield(model.Settings,'ReferenceCalculation') && model.Settings.ReferenceCalculation;
    if anchored
        blocks(2).Formula={'$g_t=\bar r-r_t$';'$\widehat\theta=\frac{\sum_t g_t(r_{t+1}-r_t)}{\sum_t g_t^2}$'};
        blocks(2).Values=sprintf('Anchored weekly mean: %.8f\nApplied theta: %.8f',model.SampleMean,model.theta);
        blocks(3).Formula={'$\widehat{\bar r}=\frac{1}{T}\sum_{t=1}^{T}r_t$';'$\widehat a=\widehat\theta\widehat{\bar r}$'};
        blocks(3).Values=sprintf('Mean of %d weekly rates: %.8f = %.4f%%\na = %.8f x %.8f = %.8f', ...
            numel(model.Rates),model.SampleMean,100*model.rbar,model.theta,model.rbar,model.a);
        blocks(3).Note='Anchored OLS holds this sample mean fixed while fitting theta. It is a different estimator from plain OLS.';
    end
    if isfield(model,'WasCapped') && model.WasCapped
        blocks(2).Note=sprintf('Unrestricted persistence %.8f was capped at %.8f. Theta is 1 minus the capped value; uncertainty figures are descriptive after this constraint.',model.RawPersistence,model.b);
    end
    blocks(4).Title='4. Measure shocks and fitting errors';
    blocks(4).Formula={'$e_{t+1}=r_{t+1}-\widehat{r}_{t+1}$';'$\widehat{\sigma}=\sqrt{\frac{\sum e_{t+1}^{\,2}}{N-2}}$'; ...
        '$\mathrm{RMSE}=\sqrt{\frac{\sum e_{t+1}^{\,2}}{N}}$'};
    blocks(4).Values=sprintf('Sum of squared errors: %.9g | N = %d\nSigma: %.2f bp (divide by N - 2)\nRate RMSE: %.2f bp (divide by N)',sse,N,1e4*model.sigma,model.RateRMSE);
    blocks(4).Note='Sigma adjusts for two estimated coefficients. RMSE measures the fit error without that adjustment. Both use the same weekly errors.';
    if reference || anchored
        blocks(4).Formula{2}='$\widehat\sigma=\sqrt{\frac{\sum e_{t+1}^{\,2}}{N-1}}$';
        blocks(4).Values=sprintf('Sum of squared errors: %.9g | N = %d\nSigma: %.2f bp (divide by N - 1)\nRate RMSE: %.2f bp (divide by N)',sse,N,1e4*model.sigma,model.RateRMSE);
        blocks(4).Note='This setup uses N-1 for sigma, matching the supplied reference. RMSE uses N. Sigma is a standard deviation, not a variance.';
        if reference && ~anchored
            blocks(4).Formula{2}='$\widehat\sigma=\sqrt{\frac{\sum(e_{t+1}-\bar e)^2}{N-1}}$';
        end
    end
    example.Context=sprintf('Equation (3) | example pair: %s to %s | rates in the arithmetic are decimals (0.01 = 1%%).', ...
        string(model.PairStart(index),'dd-MMM-yyyy'),string(model.PairDates(index),'dd-MMM-yyyy'));
    example.Numbers=struct('SSE',sse,'N',N,'PredictedRate',model.Fitted(index),'Residual',model.Residual(index));
elseif strcmp(stage,'Pricing')
    assert(model.PricingComplete,'Fit pricing before opening its calculation.');
    j=find(model.Maturities==years,1); assert(~isempty(j),'Choose a fitted maturity.');
    n=round(years/model.Delta); k=min(n,recursionStep);
    r=model.PricingRate(index); lambda=model.AppliedLambda(index);
    [A,B]=weeklyVasicekCoefficients(model.theta,model.rbar,model.sigma,lambda,model.Delta,n);
    previousA=A(k); previousB=B(k);
    drift=model.theta*model.rbar*previousB;
    variance=0.5*model.sigma^2*previousB^2;
    risk=-model.sigma*lambda*previousB;
    logPrice=A(end)+B(end)*r; price=exp(logPrice); yield=-logPrice/years;
    start=model.CalibrationDates(1); finish=model.CalibrationDates(end); count=numel(model.CalibrationDates);
    if model.Settings.RollingLambda
        row=find(model.Rolling.WindowEnd==model.PricingDates(index),1);
        start=model.Rolling.WindowStart(row); finish=model.Rolling.WindowEnd(row); count=model.Settings.WindowWeeks;
    end
    symbol='y'; if strcmp(model.Settings.Objective,'Price errors'), symbol='p'; end
    objective=['$\widehat{\lambda}=\arg\min_{\lambda}\frac{1}{KM}\sum_{t\in W}\sum_{j=1}^{M}(', ...
        symbol,'_{t,j}^{\mathrm{model}}(\lambda)-',symbol,'_{t,j}^{\mathrm{obs}})^2$'];
    if strcmp(model.Settings.PricingEstimator,'Weighted LS')
        objective=strrep(objective,'\sum_{j=1}^{M}(','\sum_{j=1}^{M}w_j(');
    end
    blocks(1).Title='1. Fit lambda, then discount for risk';
    blocks(1).Formula={objective;'$p_t(n)=E_P[m_{t+1}p_{t+1}(n-1)]$'; ...
        '$m_{t+1}=\exp(-r_t\Delta-\frac{1}{2}\lambda^2-\lambda\epsilon_{t+1})$'};
    blocks(1).Values=sprintf('lambda = %.8f | K = %d weeks | M = %d\nWindow: %s to %s', ...
        lambda,count,numel(model.Maturities),string(start,'dd-MMM-yyyy'),string(finish,'dd-MMM-yyyy'));
    blocks(1).Note=sprintf('Equations (4)-(5). %s pricing fit; step 1 stays fixed. The recursion averages over the normal shock analytically.',model.EstimatorMethod);
    if strcmp(model.Settings.PricingEstimator,'Weighted LS')
        weights=model.AppliedPricingWeights(index,:);
        blocks(1).Values=sprintf('%s\nMaturity weights: %.3g to %.3g (mean 1)',blocks(1).Values,min(weights),max(weights));
        blocks(1).Note='Provisional WLS alternative. Weights are inverse residual variances from this same window, estimated after an initial plain fit. This is not confirmed as the professor''s second estimator.';
    end
    blocks(2).Title=sprintf('2. Inspect recursion step %d of %d',k,n);
    blocks(2).Formula={'$B_k=(1-\theta)B_{k-1}-\Delta$'; ...
        '$A_k=A_{k-1}+\theta\bar r B_{k-1}+\frac{1}{2}\sigma^2 B_{k-1}^2-\sigma\lambda B_{k-1}$'};
    blocks(2).Values=sprintf('B: %.8g x %.8g - 1/52 = %.8g\nA: %.8g + %.8g + %.8g + %.8g\nA at this step = %.8g', ...
        1-model.theta,previousB,B(k+1),previousA,drift,variance,risk,A(k+1));
    blocks(2).Note=sprintf('Start with A_0 = B_0 = 0. Both updates use the previous step. The final bond below uses all %d steps.',n);
    blocks(3).Title='3. Turn the final coefficients into a price';
    blocks(3).Formula={'$\log p_t(n)=A_n+B_n r_t$';'$p_t(n)=\exp(A_n+B_n r_t)$'};
    blocks(3).Values=sprintf('%.8g + %.8g x %.8g = %.8g\nexp(%.8g) = %.8f per $1 paid at maturity', ...
        A(end),B(end),r,logPrice,logPrice,price);
    blocks(3).Note='Equation (6). This is a zero-coupon bond: no payments before maturity. Its model price need not match the data-implied pricing proxy.';
    blocks(4).Title='4. Convert the price into an annual yield';
    blocks(4).Formula={'$\tau=n\Delta$';'$y_t(\tau)=-\frac{\log p_t(n)}{n\Delta}$'};
    blocks(4).Values=sprintf('%d x 1/52 = %.4g years\n- (%.8g) / %.4g = %.8f = %.4f%%\nObserved: %.4f%% | model minus data: %.2f bp', ...
        n,years,logPrice,years,yield,100*yield,100*model.ObservedYields(index,j),model.YieldErrorsBP(index,j));
    blocks(4).Note='The yield uses continuous compounding and is already an annual rate. Here n counts weeks to maturity, not the data-window length.';
    example.Context=sprintf('Pricing week: %s | maturity: %g years = %d weeks | lambda = %.6f | arithmetic uses annual rate decimals.', ...
        string(model.PricingDates(index),'dd-MMM-yyyy'),years,n,lambda);
    example.Numbers=struct('A',A(end),'B',B(end),'LogPrice',logPrice,'Price',price,'Yield',yield, ...
        'RecursionA',A(k+1),'RecursionB',B(k+1),'PreviousA',previousA,'Drift',drift,'Variance',variance,'Risk',risk);
else
    assert(strcmp(stage,'Term premium'),'Unknown calculation stage.');
    assert(model.PricingComplete,'Fit pricing before extracting the term premium.');
    j=find(model.Maturities==years,1); assert(~isempty(j),'Choose a fitted maturity.');
    p=model.TermPremium; n=round(years/model.Delta); r=model.PricingRate(index);
    lambda=model.AppliedLambda(index);
    [alpha,beta]=weeklyVasicekCoefficients(model.theta,model.rbar,model.sigma,0,model.Delta,n);
    expected=p.averageRate(index,j); rate=p.exactRate(index,j); premium=p.exactPremium(index,j);
    approx=p.approxPremium(index,j); convexity=p.convexity(index,j);
    fitted=p.modelYield(index,j); reference=p.referenceYield(index,j); gap=p.referenceGap(index,j);
    blocks(1).Title='1. Average the expected short rates';
    blocks(1).Formula={'$E_P[r_{t+i}]=\bar r+(r_t-\bar r)(1-\theta)^i$'; ...
        '$\widehat q_t(n)=\bar r+(r_t-\bar r)\frac{1-(1-\theta)^n}{n\theta}$'};
    blocks(1).Values=sprintf('Today: %.4f%% | long-run rate: %.4f%%\nAverage weeks 0 to %d\nExpected-rate average = %.8f = %.4f%%', ...
        100*r,100*model.rbar,n-1,expected,100*expected);
    blocks(1).Note='Use the real-world rate dynamics estimated in step 1. Start with today''s known rate. The result is already annualized.';
    blocks(2).Title='2. Remove risk pricing, keep rate uncertainty';
    blocks(2).Formula={'$q_t(n)=-\frac{\log E_P[\exp(-\Delta\sum_{i=0}^{n-1}r_{t+i})]}{n\Delta}$'; ...
        '$q_t(n)=-\frac{\alpha_n+\beta_n r_t}{n\Delta}$'};
    blocks(2).Values=sprintf('Set lambda = 0; keep the same sigma.\n- (%.8g + %.8g x %.8g) / %g\nExact rate part = %.4f%%', ...
        alpha(end),beta(end),r,years,100*rate);
    blocks(2).Note='Alpha and beta come from the same weekly recursion with lambda zero. This averages discounted prices before taking the log.';
    blocks(3).Title='3. Extract the term premium';
    blocks(3).Formula={'$TP_t(n)=y_t^{\mathrm{model}}(n)-q_t(n)$'; ...
        '$TP_t(n)=\frac{\sigma\lambda_t}{n\Delta}\sum_{k=1}^{n-1} B_k$'; ...
        '$\widehat{TP}_t(n)=y_t^{\mathrm{model}}(n)-\widehat q_t(n)$'};
    blocks(3).Values=sprintf('Exact: %.4f%% - %.4f%% = %.2f bp\nApproximate: %.2f bp\nConvexity gap: %.2f bp', ...
        100*fitted,100*rate,1e4*premium,1e4*approx,1e4*convexity);
    blocks(3).Note='Convexity = expected-rate average minus exact rate part. Approximate premium = exact premium minus this gap. No sign is forced.';
    blocks(4).Title='4. Keep the remaining fit error separate';
    blocks(4).Formula={'$y_t^{\mathrm{obs}}=q_t+TP_t+g_t$'; ...
        '$g_t=y_t^{\mathrm{obs}}-y_t^{\mathrm{model}}$'};
    blocks(4).Values=sprintf('%.4f%% + (%.2f bp) + (%+.2f bp) = %.4f%%\nModel yield: %.4f%% | Observed: %.4f%%\nIdentity error: %.6f bp', ...
        100*rate,1e4*premium,1e4*gap,100*reference,100*fitted,100*reference,1e4*abs(p.identityError(index,j)));
    blocks(4).Note='100 bp equals one percentage point. The Observed-minus-model gap is a pricing error, not an extra term premium.';
    example.Context=sprintf('Section 2.2.2 | %s | %g-year bond (%d weeks) | applied lambda = %.6f | same fit as Pricing.', ...
        string(model.PricingDates(index),'dd-MMM-yyyy'),years,n,lambda);
    example.Numbers=struct('AverageExpectedRate',expected,'ExactRate',rate,'ExactPremium',premium, ...
        'ApproxPremium',approx,'Convexity',convexity,'ModelYield',fitted,'ReferenceYield',reference, ...
        'ReferenceGap',gap,'IdentityError',p.identityError(index,j));
end
example.Blocks=blocks;
end

function [models,rate] = fitCourseSample(data,settings)
% Estimate the three models from this sample only, including its own PCA basis.
pair=data.Dates(2:end)==data.Dates(1:end-1)+caldays(7);
current=data.ShortRate(1:end-1); next=data.ShortRate(2:end);
rate=estimateRateAR1(current(pair),next(pair),mean(data.ShortRate),settings);
assert(rate.MeanReverting,'The matched short-rate sample needs positive, stable persistence for bond pricing.');
rate.N=sum(pair); rate.Dates=data.Dates; rate.Rates=data.ShortRate;
rate.PairDates=data.Dates([false;pair]); rate.SkippedPairs=sum(~pair);
rate.RateRMSE=1e4*sqrt(mean(rate.Residual.^2)); rate.A=rate.a; rate.B=rate.b;
names={'Vasicek','Short rate + PC1','Short rate + PC1 + PC2'};
keys={'vasicek','two-factor','three-factor'};
observed=data.PCA.Levels/100; maturities=data.PCA.Maturities;
options=struct('RollingLambda',settings.RollingLambda,'WindowWeeks',settings.WindowWeeks,'Dates',data.Dates);
models=struct([]);
for k=1:3
    if k==1
        A=rate.a; B=rate.b; Omega=rate.sigma^2; dynamics=rate;
        roots=rate.b; originalRoots=rate.RawPersistence; capped=rate.WasCapped;
    else
        dynamics=estimateVAR1(data.Dates,data.States(:,1:k),data.Delta,true,settings);
        A=dynamics.A; B=dynamics.B; Omega=dynamics.Omega;
        roots=eig(B); originalRoots=eig(dynamics.Original.B); capped=dynamics.Transition.WasAdjusted;
    end
    free=true(k,1);
    if k>1 && strcmp(settings.RiskSelection,'Level shock only'), free=false(k,1); free(2)=true; end
    options.StateDependent=k>1 && strcmp(settings.RiskPriceModel,'State dependent');
    fit=fitNFactorRiskPrices(A,B,Omega,data.States(:,1:k),maturities,observed,data.Delta,free,zeros(k,1),options);
    fit.Dates=data.Dates(fit.Rows);
    expected=averageExpectedRate(A,B,data.States(fit.Rows,1:k),round(maturities/data.Delta));
    volatility=nFactorYieldVolatility(fit.BondB,Omega,maturities);
    item=struct('Key',keys{k},'Name',names{k},'StateNames',{data.StateNames(1:k)}, ...
        'Dynamics',dynamics,'Fit',fit,'Eigenvalues',roots,'OriginalEigenvalues',originalRoots, ...
        'WasCapped',capped,'SpectralRadius',max(abs(roots)), ...
        'AverageExpectedRate',expected,'Convexity',expected-fit.ExactRateYields, ...
        'PremiumByShock',fit.PremiumByShock,'Volatility',volatility);
    if k==1, models=item; else, models(k)=item; end
end
end

function average=averageExpectedRate(A,B,states,steps)
K=numel(A); power=eye(K); offset=zeros(K,1); weights=zeros(1,K); constant=0;
average=zeros(size(states,1),numel(steps));
for n=1:max(steps)
    weights=weights+power(1,:); constant=constant+offset(1);
    selected=find(steps==n);
    for j=selected, average(:,j)=(constant+states*weights')/n; end
    power=B*power; offset=A+B*offset;
end
end

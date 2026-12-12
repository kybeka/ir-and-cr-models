function comparison = buildCourseComparison(dataDir,overrides)
% Fit all three models to one matched set of source days and yield maturities.
root=fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(genpath(fullfile(root,'atelier')));
if nargin<1 || isempty(dataDir), dataDir=fullfile(root,'data','raw'); end
if nargin<2, overrides=struct(); end
settings=courseComparisonSettings(overrides);
data=prepareNFactorData(dataDir,settings);
pair=data.Dates(2:end)==data.Dates(1:end-1)+caldays(7);
current=data.ShortRate(1:end-1); next=data.ShortRate(2:end);
rate=estimateRateAR1(current(pair),next(pair),mean(data.ShortRate),settings);
assert(rate.MeanReverting,'The matched short-rate sample needs positive, stable persistence for bond pricing.');
rate.N=sum(pair); rate.Dates=data.Dates; rate.Rates=data.ShortRate;
rate.PairDates=data.Dates([false;pair]); rate.SkippedPairs=sum(~pair);
rate.RateRMSE=1e4*sqrt(mean(rate.Residual.^2));
rate.A=rate.a; rate.B=rate.b;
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
    fit=fitNFactorRiskPrices(A,B,Omega,data.States(:,1:k),maturities,observed,data.Delta,free,zeros(k,1),options);
    fit.Dates=data.Dates(fit.Rows);
    expected=averageExpectedRate(A,B,data.States(fit.Rows,1:k),round(maturities/data.Delta));
    contributions=zeros(numel(fit.Rows),numel(maturities),k);
    for shock=1:k
        contributions(:,:,shock)=fit.AppliedLambda(:,shock)*fit.Exposure(:,shock)';
    end
    volatility=nFactorYieldVolatility(fit.BondB,Omega,maturities);
    item=struct('Key',keys{k},'Name',names{k},'StateNames',{data.StateNames(1:k)}, ...
        'Dynamics',dynamics,'Fit',fit,'Eigenvalues',roots,'OriginalEigenvalues',originalRoots, ...
        'WasCapped',capped,'SpectralRadius',max(abs(roots)), ...
        'AverageExpectedRate',expected,'Convexity',expected-fit.ExactRateYields, ...
        'PremiumByShock',contributions,'Volatility',volatility);
    if k==1, models=item; else, models(k)=item; end
end
assert(all(arrayfun(@(m) isequal(m.Fit.Dates,models(1).Fit.Dates),models)), ...
    'All models must be evaluated on exactly the same dates.');
summary=table(string(names)',arrayfun(@(m) m.Fit.YieldRMSE,models)', ...
    arrayfun(@(m) sqrt(mean((m.Fit.ModelYields(:,end)-m.Fit.ObservedYields(:,end)).^2))*1e4,models)', ...
    arrayfun(@(m) sum(m.Fit.FreeMask),models)',arrayfun(@(m) m.SpectralRadius,models)', ...
    arrayfun(@(m) m.WasCapped,models)', ...
    'VariableNames',{'Model','YieldRMSE_bp','LongestMaturityRMSE_bp','EstimatedRiskPrices','SpectralRadius','Capped'});
pcaSettings=settings; pcaSettings.Frequency='Daily'; pcaSettings.Components=3; pcaSettings.UseChanges=true;
pca=fitYieldCurvePCA(dataDir,pcaSettings);
comparison=struct('Version',1,'Settings',settings,'Data',data,'Rate',rate,'PCA',pca, ...
    'Models',models,'Summary',summary,'Dates',models(1).Fit.Dates,'Maturities',maturities, ...
    'InputFiles',courseInputFingerprint(dataDir,settings.Source), ...
    'SourceConvention',data.YieldConvention,'FitMeaning',"Historical yield fit; not a forecast test", ...
    'RiskSpecification',"Constant risk-price vector within each calibration; state-dependent Lambda is zero");
end

function average=averageExpectedRate(A,B,states,steps)
% Include today's rate, then advance the physical dynamics one week at a time.
K=numel(A); power=eye(K); offset=zeros(K,1); weights=zeros(1,K); constant=0;
average=zeros(size(states,1),numel(steps));
for n=1:max(steps)
    weights=weights+power(1,:); constant=constant+offset(1);
    selected=find(steps==n);
    for j=selected, average(:,j)=(constant+states*weights')/n; end
    power=B*power; offset=A+B*offset;
end
end

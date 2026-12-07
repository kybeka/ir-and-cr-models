function curve = nFactorYieldVolatility(bondLoadings,innovationCovariance,maturityYears)
% Columns of bondLoadings are B_n in log P_t(n) = A_n + B_n'*X_t.
% Covariance is per model step; maturities are in years and yields in decimals.
validateattributes(bondLoadings,{'numeric'},{'2d','nonempty','real','finite'});
validateattributes(innovationCovariance,{'numeric'},{'2d','square','nonempty','real','finite'});
validateattributes(maturityYears,{'numeric'},{'vector','nonempty','real','finite','positive'});
loadings=double(bondLoadings); omega=double(innovationCovariance); years=double(maturityYears(:));
assert(size(loadings,1)==size(omega,1),'Each state needs a matching covariance row and loading row.');
assert(size(loadings,2)==numel(years),'Each maturity needs one bond-loading column.');
assert(numel(unique(years))==numel(years),'Maturities must be distinct.');
scale=max(norm(omega,'fro'),realmin);
assert(norm(omega-omega','fro')<=1e-10*scale,'The innovation covariance must be symmetric.');
omega=(omega+omega')/2;
assert(min(eig(omega))>=-1e-10*scale,'The innovation covariance must be positive semidefinite.');
[years,order]=sort(years); loadings=loadings(:,order);
logPriceVariance=sum(loadings.*(omega*loadings),1)';
% Sample covariance matrices can have tiny negative roundoff in zero directions.
logPriceVariance=max(logPriceVariance,0);
yieldVariance=logPriceVariance./years.^2;
assert(all(isfinite(yieldVariance)),'The supplied inputs produced nonfinite yield variances.');
yieldStd=sqrt(yieldVariance);
curve=table(years,logPriceVariance,yieldVariance,yieldStd,1e4*yieldStd,'VariableNames', ...
    {'Years','LogPriceVariancePerStep','YieldVariancePerStep','YieldStdPerStep_decimal','YieldStdPerStep_bp'});
end

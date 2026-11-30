% Step 2: keep theta, rbar, and sigma from step 1, then fit lambda to bond prices.
% Rates are annualized decimals, time steps are weeks, and prices are per $1
% paid at maturity. The bonds have no payments before maturity.

%% 1. Get fresh step 1 estimates from weekly observations of the 1-month rate
run(fullfile(fileparts(mfilename('fullpath')), 'WeeklyVasicek.m'));
close all;                     % replace the step 1 charts with the pricing charts
modelDir = fileparts(mfilename('fullpath'));
projectDir = fileparts(fileparts(modelDir));
outputDir = fullfile(projectDir, 'results', 'generated', 'vasicek-weekly-pricing');
if ~isfolder(outputDir), mkdir(outputDir); end
tau = 1:10;                    % maturities in years
nWeeks = round(tau/Delta);      % 10 years = 520 weekly recursion steps
assert(all(abs(nWeeks*Delta-tau)<1e-12), 'Maturities must be whole weeks.');

%% 2. Match each weekly short rate with GSW yields from the exact same source day
gswFile = fullfile(projectDir, 'data', 'raw', 'feds200628.csv');
lines = splitlines(fileread(gswFile));
% The download starts with notes. Find the table header before reading numbers.
header = find(startsWith(strtrim(lines), 'Date,'), 1);
assert(~isempty(header), 'Cannot find the GSW Date header.');
G = readtable(gswFile, 'NumHeaderLines', header-1, 'TreatAsMissing', {'NA',''});
G.Date = datetime(G.Date);
yieldNames = cellstr(compose('SVENY%02d', tau)); % SVENY01 is the 1-year zero-coupon yield
assert(all(ismember(yieldNames,G.Properties.VariableNames)), 'Missing GSW yield columns.');
% Use the actual observation day, not the Friday label. This matters when
% Friday is a holiday and step 1 uses Thursday's short rate.
[found, row] = ismember(Weekly.SourceDate, G.Date);
weeklyRow = find(found);
yData = G{row(found),yieldNames}/100;
complete = all(isfinite(yData),2);
% Use a week only if all ten yields are present, so every maturity gets
% compared over the same dates. Step 1 estimates stay fixed if dates drop out.
weeklyRow = weeklyRow(complete);
yData = yData(complete,:);
pricingDates = Weekly.Properties.RowTimes(weeklyRow);
sourceDates = Weekly.SourceDate(weeklyRow);
rPricing = Weekly.Rate(weeklyRow);
assert(numel(rPricing)>1, 'Need overlapping weekly rates and GSW yields.');

% A continuously compounded yield y implies price exp(-y*tau).
% These reference prices come from GSW estimates, not individual bond quotes.
pData = exp(-yData .* tau);

%% 3. Apply the weekly recursion, then fit lambda to prices as on the board
% Equation (4): p_t(n) = E_P[m_(t+1) * p_(t+1)(n-1)].
% Equation (5): m_(t+1) = exp(-r_t*Delta - 0.5*lambda^2 - lambda*epsilon_(t+1)).
% E_P means an average under the estimated rate model. The kernel m discounts
% next week's price and adjusts for risk. epsilon is a standard normal shock.
% Taking this average mathematically gives (6)-(7), used by the helper below.
% There is no need to generate random shocks to calculate these prices.
%
% Only A changes with lambda, and it changes linearly. Calculate A at 0 and 1
% once, then use their difference to try other lambdas without repeating the loop.
[A0, B] = weeklyVasicekCoefficients(theta,rbar,sigma,0,Delta,max(nWeeks));
[A1, ~] = weeklyVasicekCoefficients(theta,rbar,sigma,1,Delta,max(nWeeks));
pick = nWeeks+1;                % helper arrays also include n=0
logP0 = A0(pick) + rPricing*B(pick);
logPSensitivity = A1(pick)-A0(pick);
% Each row is one week; each column is a maturity. Give every entry equal
% weight and minimize price errors, as on the board, rather than yield errors.
priceMSE = @(candidate) priceLoss(candidate,logP0,logPSensitivity,pData);
options = optimset('Display','off','TolX',1e-10,'TolFun',1e-14);
[lambda, fittedMSE, exitFlag] = fminsearch(priceMSE,0,options);
assert(exitFlag>0 && isfinite(fittedMSE), 'The lambda fit did not converge.');
% Rebuild the recursion at the chosen lambda, then convert log prices back
% to prices and annualized yields. Do not divide the yield by 52 again.
[A, B] = weeklyVasicekCoefficients(theta,rbar,sigma,lambda,Delta,max(nWeeks));
logPHat = A(pick) + rPricing*B(pick);
pHat = exp(logPHat);
yHat = -logPHat ./ tau;
assert(all(isfinite(pHat),'all') && all(pHat>0,'all'), 'Invalid fitted bond prices.');

%% 4. Compare the fitted model with the GSW reference prices and yields
% Positive errors mean the model is above the reference value. Multiplying
% a decimal yield error by 10,000 expresses it in basis points.
priceError = pHat-pData;
yieldErrorBP = (yHat-yData)*1e4;
Fit = table(tau',nWeeks',sqrt(mean(priceError.^2,1))', ...
    sqrt(mean(yieldErrorBP.^2,1))',mean(yieldErrorBP,1)', ...
    'VariableNames',{'Years','Weeks','PriceRMSE_per1','YieldRMSE_bp','YieldBias_bp'});
PricingParameters = table(theta,rbar,sigma,Delta,lambda,numel(rPricing),fittedMSE,priceMSE(0), ...
    'VariableNames',{'theta','rbar','sigma','Delta','lambda','WeeksUsed','PriceMSE','PriceMSE_lambda0'});
% Keep the annual reporting values beside the original weekly parameters.
% lambda/sqrt(Delta) is the usual time-scale conversion, not a new calibration
% of a continuous-time pricing model. The fitted weekly lambda stays unchanged.
lambdaYearApprox = lambda/sqrt(Delta);
PricingParameters.rbar_pct = 100*rbar;
PricingParameters.theta_year_approx = thetaYearApprox;
PricingParameters.sigma_year_approx = sigmaYearApprox;
PricingParameters.kappa_year_exact = kappaYearExact;
PricingParameters.sigma_year_OU = sigmaYearOU;
PricingParameters.theta_one_year = thetaOneYear;
PricingParameters.sigma_one_year = sigmaOneYear;
PricingParameters.lambda_year_approx = lambdaYearApprox;
AnnualComparison = [AnnualComparison; table("lambda",lambda,lambdaYearApprox, ...
    "Weekly risk parameter / sqrt(Delta); reporting only", ...
    'VariableNames',AnnualComparison.Properties.VariableNames)];
Latest = table(tau',nWeeks',pData(end,:)',pHat(end,:)',100*yData(end,:)',100*yHat(end,:)', ...
    'VariableNames',{'Years','Weeks','GSWPrice_per1','ModelPrice_per1','GSWYield_pct','ModelYield_pct'});
fprintf('\nSTEP 2: weekly bond pricing and lambda fit\n');
fprintf('%d matched weeks, %s to %s; maturities 1 to 10 years.\n',numel(rPricing), ...
    datestr(pricingDates(1),'yyyy-mm-dd'),datestr(pricingDates(end),'yyyy-mm-dd'));
fprintf('lambda = %.8f (weekly convention)\n',lambda);
disp(AnnualComparison);
fprintf('Price MSE: %.8g before fitting -> %.8g after fitting\n',priceMSE(0),fittedMSE);
fprintf('Prices are per $1 at maturity. Reference prices come from GSW yields, not individual bond quotes.\n');
disp(Fit); disp(Latest);
writetable(PricingParameters,fullfile(outputDir,'pricing_parameters.csv'));
writetable(AnnualComparison,fullfile(outputDir,'parameter_units.csv'));
writetable(Fit,fullfile(outputDir,'pricing_errors.csv'));
writetable(Latest,fullfile(outputDir,'latest_curve.csv'));
% Flatten the week-by-maturity matrices into a CSV with one row per bond/date.
% All columns use the same order: every week for year 1, then every week for year 2, etc.
[weekGrid, maturityGrid] = ndgrid(1:numel(pricingDates),1:numel(tau));
History = table(pricingDates(weekGrid(:)),sourceDates(weekGrid(:)), ...
    reshape(tau(maturityGrid),[],1),pData(:),pHat(:),yData(:),yHat(:), ...
    'VariableNames',{'Week','SourceDate','Years','GSWPrice','ModelPrice','GSWYield','ModelYield'});
writetable(History,fullfile(outputDir,'pricing_history.csv'));

%% 5. Plot the average and most recent curves
% A close fit to the average curve can hide big errors in particular weeks.
% Compare the last-date charts and the saved error table as well.
figure('Name','Weekly Vasicek: bond prices and yields','Color',[0.12 0.12 0.12]);
tiledlayout(2,2);
nexttile; plot(tau,mean(pData,1),'o-',tau,mean(pHat,1),'s--'); grid on;
xlabel('Years to maturity'); ylabel('Price per $1'); title('Average bond prices');
legend('GSW reference','Model','Location','best');
nexttile; plot(tau,100*mean(yData,1),'o-',tau,100*mean(yHat,1),'s--'); grid on;
xlabel('Years to maturity'); ylabel('Annual yield (%)'); title('Average yields');
nexttile; plot(tau,pData(end,:),'o-',tau,pHat(end,:),'s--'); grid on;
xlabel('Years to maturity'); ylabel('Price per $1'); title(['Prices: ',datestr(sourceDates(end),'yyyy-mm-dd')]);
nexttile; plot(tau,100*yData(end,:),'o-',tau,100*yHat(end,:),'s--'); grid on;
xlabel('Years to maturity'); ylabel('Annual yield (%)'); title('Yields on the same day');
exportgraphics(gcf,fullfile(outputDir,'pricing_curves.png'),'Resolution',120, ...
    'BackgroundColor',[0.12 0.12 0.12]);

function loss = priceLoss(lambda,base,sensitivity,target)
% Change lambda while keeping the short-rate estimates fixed.
prediction = exp(base+lambda*sensitivity);
loss = mean((prediction-target).^2,'all');
% A very large trial lambda can overflow exp(). Treat it as a bad fit so the
% optimizer can move back to sensible values instead of stopping on NaN or Inf.
if ~isfinite(loss), loss = realmax; end
end

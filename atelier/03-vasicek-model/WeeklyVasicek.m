% Step 1: fit next week's rate = a + b * this week's rate + error.
% Then use theta = 1-b and rbar = a/theta to match equation (3).
% The rate has a 1-month maturity, but we observe it once a week.

%% 0. Choose the data and where to save the results
clear; clc; close all;
projectDir = fileparts(fileparts(fileparts(mfilename('fullpath'))));
dataFile = fullfile(projectDir, 'data', 'raw', 'DGS1MO.csv');
outputDir = fullfile(projectDir, 'results', 'generated', 'vasicek-weekly');
if ~isfolder(outputDir), mkdir(outputDir); end
startDate = datetime(2001,7,31); % first date available for this 1-month series
Delta = 1/52;                  % one observation step is one week

%% 1. Read the 1-month Treasury rate and take one observation per week
T = readtable(dataFile, 'TreatAsMissing', {'.', 'NA', ''});
assert(ismember('DGS1MO', T.Properties.VariableNames), 'The CSV must contain DGS1MO.');
T.Properties.VariableNames{1} = 'Date';
T.Date = datetime(T.Date);
T = sortrows(T(:, {'Date', 'DGS1MO'}), 'Date');
T = rmmissing(T);
T = T(T.Date >= startDate, :);
assert(height(T)>2 && numel(unique(T.Date))==height(T), 'Need distinct daily observations.');
Daily = table2timetable(T);
Daily.Rate = Daily.DGS1MO / 100; % 4% becomes 0.04; the rates are still annualized
Daily.DGS1MO = [];
Daily.SourceDate = Daily.Properties.RowTimes;

% Use Friday's value, or the latest earlier value in that same week on holidays.
firstFriday = dateshift(T.Date(1), 'start', 'week') + caldays(5);
lastFriday = dateshift(T.Date(end), 'start', 'week') + caldays(5);
if lastFriday > T.Date(end), lastFriday = lastFriday - calweeks(1); end
weekDates = (firstFriday:calweeks(1):lastFriday)';
Weekly = retime(Daily, weekDates, 'previous');
% Keep the actual source date as well as the Friday label. Reject old values
% carried from a previous week: Friday minus Monday is at most four days.
ageDays = days(Weekly.Properties.RowTimes - Weekly.SourceDate);
Weekly = Weekly(ageDays >= 0 & ageDays <= 4, :);
assert(height(Weekly)>3, 'Need at least four weekly observations.');

%% 2. Regress next week's rate on this week's rate
dates = Weekly.Properties.RowTimes;
r = Weekly.Rate;
validPair = days(diff(dates)) == 7; % do not treat a missing week as a one-week step
pairStart = dates(1:end-1); pairStart = pairStart(validPair);
pairEnd = dates(2:end); pairEnd = pairEnd(validPair);
rt = r(1:end-1); rt = rt(validPair);
rNext = r(2:end); rNext = rNext(validPair);
% Each row pairs this week's rate with next week's rate. The column of ones
% lets the regression estimate an intercept, a, as well as the slope, b.
X = [ones(size(rt)), rt];
nPairs = numel(rt);
assert(nPairs>2 && rank(X)==2, 'Not enough variation to estimate the regression.');
coefficients = X \ rNext;       % least squares: choose a and b to minimize squared errors
a = coefficients(1);
b = coefficients(2);
fitted = X * coefficients;
residual = rNext - fitted;
% Subtract two because we estimated two coefficients, a and b.
sigma2 = sum(residual.^2) / (nPairs - 2);
sigma = sqrt(sigma2);           % weekly shock size, in annualized rate units
% Usual regression standard errors. These assume independent errors with
% constant variance; they are not a check that those assumptions hold.
coefficientCovariance = sigma2 * ((X' * X) \ eye(2));
standardErrors = sqrt(diag(coefficientCovariance));

%% 3. Match the regression to equation (3) in factor_yields.pdf
% r_next = theta*rbar + (1-theta)*r_t + sigma*epsilon
% Therefore a = theta*rbar and b = 1-theta.
% This theta is a weekly adjustment speed, not the pricing rate called theta
% in the older monthly script, VasicekCalibration.m.
theta = 1 - b;
if theta <= 0 || theta >= 1
    error('theta=%.6f is outside (0,1). This sample does not give the assumed positive, stable persistence.', theta);
end
rbar = a / theta;              % long-run rate; sensitive to errors when theta is small
% A gap from rbar shrinks by a factor b each week. Solve b^weeks = 0.5.
halfLifeWeeks = log(0.5) / log(b);
halfLifeYears = halfLifeWeeks * Delta;

% These are reporting conversions only. Keep theta and sigma in weekly units
% for the bond recursion. rbar is already an annualized rate and stays unchanged.
thetaYearApprox = theta/Delta;
sigmaYearApprox = sigma/sqrt(Delta);
% Exact continuous-time Vasicek parameters that reproduce the weekly AR(1).
kappaYearExact = -log(b)/Delta;
sigmaYearOU = sigma*sqrt(2*kappaYearExact/(1-b^2));
% A full year's change is different from a per-year model coefficient.
% These describe the rate 52 steps ahead, conditional on today's rate.
bOneYear = b^(1/Delta);
thetaOneYear = 1-bOneYear;
sigmaOneYear = sigma*sqrt((1-bOneYear^2)/(1-b^2));
AnnualComparison = table(["rbar";"theta";"sigma"], ...
    [rbar;theta;sigma],[rbar;thetaYearApprox;sigmaYearApprox], ...
    ["Annual rate; unchanged";"Weekly speed / Delta (approx.)";"Weekly shock / sqrt(Delta)"], ...
    'VariableNames',{'Parameter','WeeklyModelValue','AnnualValue','Conversion'});

fprintf('Weekly observations of the 1-month Treasury rate (DGS1MO)\n');
fprintf('Sample: %s to %s; %d observations; %d one-week pairs\n', ...
    datestr(dates(1), 'yyyy-mm-dd'), datestr(dates(end), 'yyyy-mm-dd'), height(Weekly), nPairs);
fprintf('Delta = 1/52 year. Rates below are annualized decimals unless shown as percent.\n');
fprintf('\nr_next = %.8f + %.8f * r_t + residual\n', a, b);
fprintf('a = %.8f (standard error %.8f)\n', a, standardErrors(1));
fprintf('b = %.8f (standard error %.8f)\n', b, standardErrors(2));
fprintf('theta = 1-b = %.8f per week\n', theta);
fprintf('rbar = a/theta = %.8f = %.4f%%\n', rbar, 100*rbar);
fprintf('sigma = %.8f; sigma squared = %.10f\n', sigma, sigma2);
fprintf('Half of a gap from rbar disappears in %.1f weeks (%.2f years), on average in this model.\n', ...
    halfLifeWeeks, halfLifeYears);
fprintf('\nLambda is not estimated in this step. Equations (4)-(5) set up pricing; (6)-(7) come next.\n');
fprintf('\nWEEKLY AND ANNUAL UNITS (decimals, not percent)\n');
disp(AnnualComparison);
fprintf('rbar is %.4f%% under both headings; it was already an annual rate.\n',100*rbar);
fprintf('Exact continuous-time equivalents: kappa = %.8f/year, sigma = %.8f/sqrt(year).\n',kappaYearExact,sigmaYearOU);
fprintf('Over one whole year: fraction of gap closed = %.4f%%; conditional rate SD = %.8f.\n',100*thetaOneYear,sigmaOneYear);

%% 4. Save enough detail to follow the calculation
Estimates = table(a, b, sigma2, sigma, theta, rbar, Delta, nPairs, halfLifeWeeks, halfLifeYears);
% Append to the existing estimates sheet instead of replacing the weekly values.
Estimates.rbar_pct = 100*rbar;
Estimates.theta_year_approx = thetaYearApprox;
Estimates.sigma_year_approx = sigmaYearApprox;
Estimates.kappa_year_exact = kappaYearExact;
Estimates.sigma_year_OU = sigmaYearOU;
Estimates.theta_one_year = thetaOneYear;
Estimates.sigma_one_year = sigmaOneYear;
Regression = table(pairStart, pairEnd, rt, rNext, fitted, residual);
writetable(Estimates, fullfile(outputDir, 'weekly_estimates.csv'));
writetable(AnnualComparison, fullfile(outputDir, 'parameter_units.csv'));
writetimetable(Weekly, fullfile(outputDir, 'weekly_rates.csv'));
writetable(Regression, fullfile(outputDir, 'weekly_regression.csv'));

%% 5. Compare the rates and look at the regression errors
% These are fits to the same sample used for estimation, not new-data forecasts.
figure('Name', 'Weekly Vasicek: 1-month Treasury rate');
plot(dates, 100*r, 'LineWidth', 1.1); hold on;
yline(100*rbar, '--', 'Estimated long-run rate');
grid on; ylabel('Annualized rate (%)');
title('1-month Treasury rate, observed weekly');

figure('Name', 'Weekly Vasicek: regression checks');
subplot(2,2,1);
plot(pairEnd, 100*rNext, pairEnd, 100*fitted, '--'); grid on;
ylabel('Annualized rate (%)'); title('Next week: observed and fitted');
legend('Observed', 'Fitted', 'Location', 'best');
subplot(2,2,2);
plot(pairEnd, 100*residual); grid on; yline(0, ':');
ylabel('Error (percentage points)'); title('Errors over time');
subplot(2,2,3);
% Dividing by sigma puts the errors on the scale of a standard normal variable.
histogram(residual/sigma, 35, 'Normalization', 'pdf'); hold on;
z = linspace(-5,5,200);
plot(z, exp(-z.^2/2)/sqrt(2*pi), 'LineWidth', 1.5); grid on;
xlabel('Error divided by sigma'); title('Errors compared with a normal curve');
subplot(2,2,4);
% Compare sorted errors with normal quantiles. Curved tails mean unusually
% large errors occur more often (or less often) than the normal model predicts.
normalScores = sqrt(2) * erfinv(2*((1:nPairs)'-0.5)/nPairs - 1);
plot(normalScores, sort(residual/sigma), '.'); hold on;
plot(normalScores, normalScores, '--'); grid on;
xlabel('Normal distribution'); ylabel('Observed errors / sigma');
title('Points near the line suggest a normal shape');

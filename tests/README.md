# Checking the MATLAB scripts

## Presentation and matched comparison

```matlab
addpath('tests');
checkCourseComparison;
checkPresentationExamples;
checkCoursePresentationDashboard;
checkCourseFREDRefresh;
```

These checks cover matching samples, independent bond recursions, the premium
split, continuous-time theory limits, an independent integral, the event study's
shared PCA basis, offline export, the MATLAB/HTML action bridge, saved-run
reopening and preserving valid results after a failed run. The FRED check uses
simulated responses and does not use a real key or make a network request.

The existing course and shared-code regression checks remain applicable in
**Full workspace** mode.

`node tests/checkPresentationWeb.js` checks the browser's adjustable theory
formula against the MATLAB values embedded in the saved report. It needs Node
but no installed JavaScript packages. Browser review covered navigation, formulas,
model and maturity choices, theory controls, event windows, light/dark views and
projector-size layouts. The automated browser file-picker check was interrupted
by a tool failure; MATLAB saved-run reopening passed its integration check.

## Shared-code calculation comparison

`checkReferenceCalculations` checks the supplied snapshot's scalar estimates, weekly PCA/VAR, covariance convention, lambda calibration, 10-week windows, maturity selection and stability caps against numerical targets from the shared code. It also checks that future pricing observations do not change an earlier rolling calibration with the physical estimates held fixed.

`checkReferenceDashboard` exercises the new default setup through the full GUI, including anchored estimation, three-month maturities, independent pricing, rolling N-Factor lambdas, premium updates and saved runs.

```matlab
addpath('tests');
checkReferenceCalculations;
checkReferenceDashboard;
```

Older regression checks explicitly select the original GSW setup using `useOriginalModelSetup`, so their existing numerical baselines continue to test that option.

Run `checkNFactorRiskPrices` for selected constant risk prices. It compares the scalar recursion with Vasicek, recovers known lambda vectors from separate bond recursions, compares selected fits with a stacked least-squares solve, and checks zero prices of risk, full shock covariance, extra factors, term-premium identities and invalid inputs. Nonzero fixed coefficients are checked against a separate regression with their contribution removed; free coefficients ignore their stored fixed inputs.

Run `checkNFactorPricingDashboard` for the full course window. It checks the level-only default, fitting both lambdas, fixed-value inputs, unchanged VAR/PCA/Vasicek results, loss profiles, factor expansion, linked premium and volatility views, clearing old results, and saved checkbox choices and coefficients. Fixed values must survive factor-count and cap changes, and an all-fixed model uses the entered values without estimating them.

The fixed-coefficient checks passed in MATLAB R2026a on December 7, 2026, including the full dashboard flow and existing estimation checks. Nonzero fixed inputs, ignored inputs for free coefficients, saved values and unchanged default fits were verified. Code analysis was clean.

The pricing checks and the existing N-Factor estimation, cap and volatility checks passed in MATLAB R2026a on December 7, 2026. Code analysis was clean. Pricing, term-premium and volatility views were rendered and checked. With the original GSW 2001-2026 sample, lambda 2 alone is about -0.11090 and yield RMSE is 52.7263 bp. Fitting both gives roughly [-0.04958, -0.05887] and 51.9677 bp. These are in-sample fits using the stated Cholesky shock convention.

Run `checkVAR1Estimation` for the PCA-based model's VAR calculation. It compares A and B with a separate OLS solve for one, two and three states, checks the full residual covariance and its two normalizations, tests weekly and monthly gaps, and checks changes of state units and basis. It also checks that capping B refits the intercept, residuals and covariance, while keeping the original fit. Unstable or near-unit fits do not report a reliable stationary mean.

Run `checkNFactorData` for the observations sent into PCA. Known files check matched Friday and month-end source days, missing periods, FRED monthly averages, the optional 1-month rate, units and PC expansion. It also checks the shared PCA calculation against known results and the existing monthly wrapper. No monthly scores are interpolated into weekly observations.

The data, VAR, dashboard, cap and volatility checks passed in MATLAB R2026a on December 7, 2026. The combined-course checks also passed, including exact PCA agreement with the original script for GSW/FRED levels and changes. Code analysis reported no issues in the changed model and dashboard functions.

Run `checkNFactorDashboard` for the full **N-Factor → Estimation** flow. It uses the course files to check the default `[short rate, PC1]` fit, expansion to PC3, PCs-only estimation, original/applied results, matrix display units, fitted-sample charts, monthly FRED, saved files, copying PCA settings and keeping the PCA topic unchanged. Pricing and term-premium calibration are not part of this check. The displayed RMSE is a sample-fit error, not an out-of-sample forecast score.

Run `checkVAR1EigenvalueCap` for the optional cap on the VAR transition matrix. It checks the strict magnitude-above-1 rule, unchanged stable and exact-unit roots, negative and complex roots, rebuilding B from its eigenvectors, the Schur fallback, the original/applied audit trail, and the dashboard toggle. Changing the cap also clears stale volatility results. These checks use known matrices, not an estimated course model.

The cap checks and the existing transition and volatility checks passed in MATLAB R2026a on December 7, 2026. Code analysis reported no issues in the cap function, updated panel, or cap checks.

Run `checkNFactorVolatility` for the four N-Factor stages and the volatility calculation. Known parameters check the full covariance, maturity scaling, the one-step short-rate limit, invariance to a change of factor basis, invalid covariances, the empty initial plot, and plot/table updates when pricing coefficients are supplied. These are mathematical and UI checks, not an N-Factor fit to the course data.

These checks passed in MATLAB R2026a on December 7, 2026. MATLAB code analysis reported no issues in the new functions or the updated course launcher.

Run `checkVAR1Transition` for the N-Factor matrix diagnostics. Known matrices check one-, two- and three-variable cases, negative and complex eigenvalues, the strict unit-circle condition, the numerical boundary flag, inverse-based reconstruction for a nonsymmetric matrix, and the Schur fallback for a defective matrix. These checks use specified matrices, not an estimated course dataset.

These checks passed in MATLAB R2026a on December 7, 2026. MATLAB code analysis reported no issues in the diagnostic function or its check.

Pricing now opens with rolling lambda enabled over 10 weeks. The dashboard check expects that setting; the premium check selects a full-sample lambda explicitly before testing the constant-premium case. The fitted maturity table labels each row 1Y, 2Y, and so on.

Run `checkWeeklyVasicekForecasts` for **Estimation → Rolling forecasts**. It checks the regression against an independent calculation; known parameters and sigma; training/target dates; ten-week windows; missing weeks; unchanged forecasts when future data changes; unstable fits retained in the error score; the last-rate baseline on matching dates; and the latest unscored forecast. It also checks the embedded controls, unchanged pricing, plotted parameters, saved forecasts, older summaries and stale-input handling.

The rolling-forecast checks, existing fitted-RMSE checks and weekly-sample checks passed on December 7, 2026. With 260 training observations and the saved Friday data, there are 1,059 scored next-week forecasts. Forecast RMSE is 14.2835 bp, versus 14.1576 bp for the last-rate rule on those same dates. This comparison does not show a forecasting improvement over that baseline.

Run `checkWeeklyVasicekEstimators` for the Pricing estimator selector. It checks the WLS result against a general weighted least-squares solve, the residual-variance weights, exact-data limits, weighted nonlinear price fitting, ten-week windows without future-data use, keeping step 1 unchanged, formula and loss-plot updates, saved weights, and older runs without estimator metadata.

The estimator checks, existing rolling checks, and existing dashboard checks passed on December 7, 2026. The default Plain OLS fit is unchanged. MATLAB code analysis reported no issues in the changed functions.

Run `checkCourseDashboard` for the combined course window. It compares the new PCA calculation with the original script for GSW and FRED, on both levels and changes. It also checks that PCA and Vasicek keep separate results, that embedded ten-week pricing and both save actions work, that unfinished tabs contain no analysis, that another window stays open, and that the standalone Vasicek launcher still works. These checks passed on December 7, 2026.

Run `checkWeeklyVasicekRMSE` for the Estimation tab's rate RMSE. Known errors check units, the difference from sigma, trailing windows, missing calendar weeks, and long windows. The dashboard checks that changing the error window preserves all fitted parameters and pricing, that plotted and saved values agree, that older saves still load, and that changing the sample clears the old RMSE plot.

The RMSE, weekly sample, and rolling-lambda checks passed on December 7, 2026. MATLAB code analysis reported no issues in the changed model functions. The RMSE dashboard was rendered and visually checked. The default full-sample rate RMSE is 13.4954 bp; the final 52-week window is about 4.86 bp. These are errors within the fitted sample.

The dashboard checks also cover the three-plot Pricing view: lambda history is selected initially, 10Y yield RMSE matches the displayed maturity, and the dashed lambda line is the mean of the rolling estimates rather than the full-sample fit. The three-plot view was checked visually with a 10-week rolling window on December 7, 2026. Extra diagnostics remain available through the plot tabs.

All checks passed on November 17, 2026, using MATLAB R2026a Update 5 (26.1.0.3346908).

The weekly 1-month-rate exercise has its own shorter check:

```matlab
addpath('tests');
checkWeeklyVasicek;
```

It checks weekly dates, holiday source dates, the regression direction, the mapping to equation (3), residual variance, the saved estimates, and the half-life. It also saves the two charts. It does not estimate `lambda` or test bond-price recursions. See the [weekly guide](../atelier/03-vasicek-model/WEEKLY_EXERCISE.md).

These weekly checks passed on November 30, 2026 in MATLAB R2026a Update 5. The fitted sample contains 1,319 weekly observations and 1,318 one-week regression pairs. The residual charts show more extreme errors than a normal distribution would predict; normality is an assumption, not a passed test.

The weekly and pricing checks were also rerun after adding annual reporting columns. The tests recover the original weekly persistence and variance from the exact annual coefficients, and check the 52-week gap reduction and accumulated shock variance. The weekly estimates and fitted lambda are unchanged.

For the [dashboard](../atelier/03-vasicek-model/DASHBOARD.md), run `checkWeeklyVasicekDashboard`. It compares the Friday/price fit with the original script and recovers a known lambda from generated yields. It also checks independent estimation with no pricing file, missing weeks, readable units, pricing-error charts, individual-week curves, separate saved runs, source-file fingerprints, comparison reloads, and stale-input handling. The dashboard starts with yield fitting; the original pricing script still starts with price fitting.

The expanded dashboard checks and all three weekly-model checks passed on November 30, 2026 in MATLAB R2026a Update 5. The new dashboard functions also passed MATLAB code analysis, and reopening the dashboard loaded the two saved comparison runs correctly.

For the formula walkthrough and rolling lambda, also run `checkWeeklyVasicekRolling`. It checks known window-average lambdas, equivalence of a full-length window to the single fit under both objectives, independence from future yields, handling of missing calendar weeks, and the numerical bond-price and yield breakdowns. The dashboard checks also exercise the formula selectors, rolling checkbox and window length, per-window loss graph, rolling exports, and an unusably long window.

These formula and rolling checks passed on November 30, 2026. MATLAB code analysis reported no issues in the changed model and dashboard functions. Both formula views and the rolling-lambda chart were rendered and visually checked.

For the third dashboard stage, run `checkWeeklyVasicekPremiumDashboard`. It checks vector lambdas against direct bond recursions, both decomposition identities, negative premiums, keeping the GSW fit gap separate, the requested tab order, definition and date selectors, averaging, the formula link, rolling updates, saved CSV values, and clearing stale results. The existing `checkWeeklyTermPremium` supplies an independent mean-and-variance check of the exact rate component and checks the zero-lambda, zero-sigma, and one-week limits.

The premium dashboard checks, standalone premium checks, rolling checks, and existing dashboard checks all passed on November 30, 2026. MATLAB code analysis reported no issues in the changed functions. The single-lambda tab, rolling-lambda tab, and term-premium formula view were rendered and visually checked.

Run `checkWeeklyVasicekSample` to check the source and sample window for step 1. It verifies that a Friday From date keeps the preceding business days in the first weekly average, compares alternative start dates that select the same first week, checks the fitted-rbar identity separately from the sample mean, and preserves the default full-sample estimates.

It also compares all 1,319 fitted Friday observations with the saved FRED GUI export using **Weekly, Ending Friday → End of Period**, including 41 holiday weeks. This checks the sampling independently of our aggregation code.

The FRED export comparison and dashboard checks passed on November 30, 2026 after making the confirmed class setting explicit. The fitted weekly values and parameter estimates are unchanged.

The sample checks, existing dashboard checks, and rolling checks passed on November 30, 2026 after correcting the averaging boundary. MATLAB code analysis reported no issues in the changed functions. Friday and weekly-average sample-audit runs were saved for direct comparison.

For [step 2](../atelier/03-vasicek-model/WEEKLY_PRICING.md), run `checkWeeklyBondPricing` from the same tests folder. It checks the weekly recursion against independent one-week, two-week, and deterministic prices; the source dates; price/yield conversions; and the lambda fit from several starting values. These checks also passed on November 30, 2026. The fitted weekly lambda is approximately `-0.068381`, using price errors as the objective.

For [step 3](../atelier/03-vasicek-model/WEEKLY_TERM_PREMIUM.md), run `checkWeeklyTermPremium`. The checks passed on November 30, 2026: both splits add up to the model yield, the exact premium matches the handout's sum formula, and the exact rate component matches an independent normal-sum calculation. Tests also cover one-week bonds, zero lambda, and zero uncertainty. With this fixed-parameter model, the exact 10-year premium is about 162.47 basis points and is constant over time.

## Run the checks yourself

In MATLAB, open the repo folder and run:

```matlab
addpath('tests');
runAtelierChecks;
```

This opens and closes chart windows, tries the controls, and saves results under `results/generated/`. It also saves the full yield curve video, which takes several minutes.

The PCA checks make temporary copies with different settings, then delete them. The last check uses FRED monthly changes. Run the original PCA script afterwards if you want its default GSW results.

## What was checked?

| Script | Checks |
| --- | --- |
| PCA | Both data sources, using levels and monthly changes. Checks that the calculations return numbers, the components explain 100% in total, and using all components recovers the original data. It also checks the component weights, their relationships, and the dates in the saved table. |
| Vasicek | Checks that the estimated parameters are valid, no months are skipped, and two ways of calculating the bond formula agree. It also checks the link between model parameters and the chart using the estimated values. |
| Yield curves | Tries the date slider, axis settings, and playback. Saves and reads back the full MP4 to check its length. |

The PCA checks also confirm that the component weights are orthogonal (at right angles) and that different components have no covariance, meaning their movements do not vary together in the sample.

## Results

| Run | Months used | Maturities | Result |
| --- | --- | --- | --- |
| PCA, GSW levels | 539 | 10 | Passed |
| PCA, GSW changes | 538 | 10 | Passed |
| PCA, FRED levels | 537 | 4 | Passed |
| PCA, FRED changes | 536 | 4 | Passed |
| Vasicek | 537 | 10 | Passed |

The video contains 537 frames at 15 frames per second: 35.8 seconds in total.

For Vasicek, the direct bond formula and a separate numerical calculation agreed within `1e-10`. The estimated speed of return to the long-run rate was about `0.14609` per year.

The model's typical yield error (RMSE) was about 57 to 166 basis points, depending on maturity. In percentage points, that is about 0.57 to 1.66. The code runs correctly, but the model does not track every yield closely.

## What these checks do not tell us

They do not prove that the source data is correct or that the shared PCA results came from these scripts.

The last GSW month is incomplete because the file ends on November 6, 2026. The scripts use the last available daily GSW value for each month; the FRED files already contain monthly values. Vasicek uses the 3-month bill rate as an estimate of the short-term rate.
# Handout completion and teammate integration

Run `checkNFactorHandout` for equations (9)-(12), the section 3.3 decomposition
and one-step forwards. It recovers known risk-price intercepts and diagonal
slopes, checks independently accumulated Gaussian bond prices and the normalized
pricing kernel, tests fixed choices and rolling intercepts, and verifies that
zero Lambda returns the original baseline. The calibration uses base MATLAB's
`fminsearch`; no optimization toolbox is required.

Run `checkCourseAnalysis` for the integrated forecast and empirical diagnostics.
PCA, dynamics and risk prices are fitted on the first 80% only. Changing later
observations must not change an earlier prediction or its trained coefficients.
Checks also cover the scalar forecast formula, exact target dates, rolling
intercepts frozen at the last known value, short samples, total weekly-change
covariance and the PCA/spread interpretation.

Run `checkNFactorHandoutDashboard` for the native state-price controls, physical
estimation remaining unchanged, forward charts, date-specific component totals
and saved/reopened state-dependent results. Existing pricing, presentation,
event and workspace checks remain relevant. `checkPresentationWeb.js` verifies
that the browser's component tables reconstruct MATLAB's saved yields and rate
components, in addition to the continuous-time theory comparison.

Older schema-1 presentation runs remain readable. New calculation views explain
when a saved file predates their fields. New schema-2 exports include the
handout calculation fields and past-only curve-test results.

# Comparing the calculations

The full dashboard starts with **FRED comparison** inputs. This setup follows the code shared by the other group. The original GSW setup remains available in the data selectors.

These settings apply to the dashboard and its calculation functions. The older standalone example scripts retain their original defaults.

```matlab
addpath('atelier');
CourseDashboard;
```

## Data and PCA

The comparison uses `data/raw/us_treasury_yields.csv`. No download or API key is needed.

- The PCA tab uses quoted daily yield changes by default. Monthly changes and yield levels can also be selected.
- As in the shared code, the PCA history projects centred yield levels onto the estimated weights. Change scores used for the covariance calculation are kept separately. Monthly changes use completed, consecutive months; daily changes do not bridge gaps longer than seven days.
- N-Factor builds a separate PCA from weekly **yield levels**, on the same dates as the short rate. Its default maturities are 3M, 6M, 1Y, 2Y, 3Y, 5Y, 7Y and 10Y.
- Weekly rates are the last available one-month observation in each completed week. The curve uses the same source day. A week still under way is left out.
- The comparison applies From/To to daily dates before weekly sampling, as the shared code does. The original GSW setup selects Friday-labelled weeks after aggregation.
- The model step is one week: `Delta = 1/52` year.

The shared code converts quoted yields using `log(1 + yield*h)/h`, where `h = min(maturity, 0.5)`. The comparison uses that same convention for the rate and weekly curve. These remain par-yield pricing proxies; the conversion is not a bootstrap of zero-coupon yields. GSW mode uses the saved continuously compounded zero-coupon curve instead.

## Step 1: estimate the rate dynamics

**Plain OLS** estimates the intercept and persistence. For Vasicek, `theta = 1-b` and `rbar = a/(1-b)`.

**Anchored OLS** fixes the long-run mean to the sample average, then estimates persistence without a separate intercept. In the VAR, all state means are anchored together.

The comparison follows the shared code's shock calculation:

- Vasicek sigma is the residual standard deviation with denominator `N-1`. For anchored OLS it uses the uncentred residual sum of squares over `N-1`.
- VAR covariance is the residual cross-product matrix over `N-1`. Pricing uses its lower-triangular Cholesky factor, in short-rate/PC order.
- The comparison caps root magnitudes above **0.999** at 0.999. Original roots remain available, and the intercept and covariance are recalculated after a cap. The GSW option retains the earlier rule: only roots above one move to magnitude 0.95.

Standard errors are shown alongside the estimates. They use the reference's OLS approximations; after a cap they are descriptive, rather than constraint-adjusted confidence intervals.

## Step 2: fit risk prices

Pricing holds the Step 1 estimates fixed and minimizes squared **yield errors**. Tick the lambdas to estimate and enter fixed values for the rest. Lambda 1 prices the first, short-rate shock; lambda 2 prices the PC1 shock after accounting for that first shock. The default still estimates lambda 2 only.

In N-Factor, select the maturities that enter the fit. Unselected maturities can still be inspected. Rolling calibration uses the selected number of trailing observations, with a minimum of 10. With weekly data, these are 10-week windows.

Rolling calibration refits lambda only. PCA and the VAR stay fixed. Its errors are historical fits, not forecasts on unseen data. The separate Vasicek forecast view continues to estimate each rate model using past observations only.

Term premiums use the same fitted prices and lambdas. With rolling lambdas, each endpoint has its own premium. Saved runs include the settings, source dates, fitted maturities and `risk_prices_over_time.csv`; the full-sample lambda reference is saved separately from rolling means and latest values.

## Numerical comparison

For 3 August 2001 through 6 November 2026, using Friday observations:

| Vasicek estimator | rbar | Weekly theta | Weekly sigma |
| --- | ---: | ---: | ---: |
| Plain OLS | 1.84279064% | 0.0025016469 | 0.0013466884 |
| Anchored OLS | 1.72661818% | 0.0025017961 | 0.0013466916 |

For the two-state model `[short rate, PC1]`, fitting both lambdas gives **37.778652 bp** yield RMSE over the full sample and **12.646019 bp** with 10-week recalibration. Fitting only lambda 2 gives **38.577752 bp** over the full sample. These targets were compared directly with the supplied code on the same data and dates.

To check the calculations and GUI:

```matlab
addpath('tests');
checkReferenceCalculations;
checkReferenceDashboard;
```

# Course dashboard

From the repository folder in MATLAB:

```matlab
addpath('atelier');
CourseDashboard;
```

You can also open `atelier/CourseDashboard.m` and press **Run**. It opens one window with four topics:

| Tab | What is ready |
| --- | --- |
| PCA | Monthly yield data, component loadings, explained variation, factor histories, and reconstruction errors. |
| Vasicek | Estimation, Pricing, and Term premium, with Calculations and Saved runs after those three stages. |
| Stochastic Volatility | Empty TODO section. |
| N-Factor | A place for the equations and code from the next class work. No model is implemented there yet. |

## PCA

Choose GSW or FRED data, the month range, and yield levels or monthly changes. With GSW, choose the maximum maturity; with FRED, the inputs remain 3M, 2Y, 5Y, and 10Y. **Components to keep** controls the reconstruction and its RMSE. The loading chart always shows the first three components. Use the history selector to follow one of them over time.

Press **Run PCA** after changing settings. **Save PCA results** writes a new folder under `results/generated/pca-dashboard/runs/`, including the input settings, monthly table, loadings, explained variation, reconstruction errors, model, and chart. Hover over the saved message to see the full folder path.

The panel uses the same monthly covariance calculation and sign convention as `YieldCurvePCA.m`. The original script remains available. The first three components are labelled level, slope, and curvature as in the lecture; their actual shapes depend on the chosen data and sample.

## Vasicek

The [existing weekly dashboard guide](03-vasicek-model/DASHBOARD.md) still applies. Its controls now sit inside the Vasicek topic. The first three subtabs are **Estimation → Pricing → Term premium**. Worked **Calculations** and **Saved runs** remain available after them.

Estimation contains **Sample fit** and **Rolling forecasts**. Rolling forecasts refits rbar, theta and sigma from past weeks, predicts the following week, and compares its errors with keeping the last rate unchanged. Training windows start at 10 weeks. These controls do not change the rate parameters used for pricing.

Existing saved Vasicek runs are read from the same `results/generated/vasicek-dashboard/runs/` folder. New saves use that folder too. The ten-week minimum rolling-lambda window, yield RMSE, and premium views are unchanged.

PCA and Vasicek keep separate settings and results. PCA uses monthly observations; the weekly Vasicek exercise uses the 1-month rate sampled at Friday end of period. Changing one topic does not refit or replace the other. The new launcher does not run the old scripts that clear the workspace or close other figures.

## What has not been combined yet

The earlier interactive yield-curve animation remains a standalone script. Stochastic Volatility and N-Factor are placeholders, ready to fill in as the course work develops. This first pass combines navigation and the two working analysis sections; it does not add a common calibration or force them to use the same sample.

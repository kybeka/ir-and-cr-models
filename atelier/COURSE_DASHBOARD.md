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

## N-Factor: check B after estimation

The transition-matrix calculation is ready in `04-n-factor-model/analyzeVAR1Transition.m`. The N-Factor tab still has no fitted VAR, so there are no estimated eigenvalues to report yet. The calculation accepts any number of state variables, including PC1 alone, then PC1-PC2 and PC1-PC2-PC3, or a vector that also contains the short rate.

For the column-vector equation `x_t = A + B*x_(t-1) + u_t`, run this after fitting B:

```matlab
addpath('atelier/04-n-factor-model');
diagnostics = analyzeVAR1Transition(B);
diagnostics.EigenvalueTable
diagnostics.SpectralRadius
diagnostics.Stability
diagnostics.V
diagnostics.D
```

The eigenvalues solve `B*v_i = lambda_i*v_i`. The spectral radius is `max(abs(lambda_i))`. A VAR(1) is stable when this is strictly below one. Negative and complex eigenvalues are allowed; it is their absolute values that matter. This is a check of the fitted dynamics, separate from forecasting accuracy. See [MATLAB's VAR estimation guide](https://www.mathworks.com/help/econ/var-model-estimation.html).

When B has a usable eigenvector basis, its decomposition is `B = V*D/V`, meaning `V*D*inv(V)`, with D diagonal. The calculation uses a linear solve rather than explicitly forming an inverse. B need not be symmetric, so using `V'` instead of `inv(V)` is generally wrong. The PCA covariance decomposition is a different calculation. See [MATLAB's eigenvalue documentation](https://www.mathworks.com/help/matlab/ref/eig.html).

The helper checks the eigenvector condition number and the reconstruction error. If the condition number exceeds `1/sqrt(eps)`, it uses the Schur form `B = Q*T*Q'` instead and explains why. Q is unitary and T is upper triangular; this remains available for a matrix without enough independent eigenvectors. An unreliable eigenbasis does not by itself mean an unstable VAR. See [MATLAB's comparison of the two decompositions](https://www.mathworks.com/help/matlab/math/eigenvalues.html).

`IsStable` reports the strict computed condition `SpectralRadius < 1`. `Stability` adds a numerical flag when the radius is within `1e-8` of one, so a nearly unit-root result is labelled **Near unit boundary**. This tolerance is not a confidence interval. Both the margin to one and the tolerance are returned; an optional second argument changes the tolerance.

Use the fitted VAR transition matrix B here, not the PCA loading matrix or covariance matrix. Selecting the actual state vector and aligning its dates and frequency remain part of the VAR estimation step.

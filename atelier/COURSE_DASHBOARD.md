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
| N-Factor | Estimation, Pricing, Term premium and Volatility. Stage formulas, transition-matrix diagnostics and the volatility calculation are ready; a course-data VAR/pricing fit is still pending. |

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

The earlier interactive yield-curve animation remains a standalone script. Stochastic Volatility remains a TODO section. N-Factor now has its four stages, but no VAR or pricing fit has been estimated from the course data yet. There is no common calibration across the topics, and their samples are not forced to match.

## N-Factor: check B after estimation

The transition-matrix calculation is ready in `04-n-factor-model/analyzeVAR1Transition.m`. The N-Factor Estimation tab still has no fitted VAR, so there are no estimated eigenvalues to report yet. The calculation accepts any number of state variables, including PC1 alone, then PC1-PC2 and PC1-PC2-PC3, or a vector that also contains the short rate.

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

### Optional cap after fitting

The Estimation tab starts with **Post-fit cap** checked. It moves each eigenvalue with magnitude **strictly above 1** to magnitude **0.95**. Negative roots keep their sign; complex roots keep their angle. Roots already below 1 stay unchanged, including 0.98. A root exactly at 1 also stays unchanged and still fails the strict stability check. This rule applies to the VAR transition matrix, not the PCA covariance eigenvalues.

```matlab
adjustment = capVAR1Eigenvalues(B);
B_for_pricing = adjustment.B;
adjustment.OriginalB
adjustment.Original.Stability
adjustment.Applied.Stability
adjustment.EigenvalueChanges
```

The result keeps the original estimate, the applied matrix, and both sets of diagnostics. With a usable eigenvector basis, it replaces the selected diagonal entries in D and rebuilds B. Otherwise it adjusts real Schur blocks, keeping complex pairs together. The cap is a chosen adjustment after fitting; it does not show that the original fit was stable. It changes only B, without refitting the intercept or shock covariance. Before using it in a fitted model, recalculate residual and fit diagnostics for the adjusted coefficients.

The future VAR fit can call `adjustment = ui.NFactor.PrepareTransition(B)` and use `adjustment.B` for the next stage. The dashboard then shows the original and applied eigenvalues and stability results. Turning the checkbox off restores the original B; turning it on reapplies the rule to that original matrix. Either change clears any old volatility curve, which needs fresh pricing coefficients. `ui.NFactor.ClearTransition()` clears the supplied matrix and its downstream curve. These controls do not estimate a VAR from the course data.

## N-Factor: four stages and volatility

The nested tabs follow **Estimation → Pricing → Term premium → Volatility**. The first three show the equations for their stages and explain which fits are still needed. Volatility has a maturity-curve plot and table, initially empty because no N-Factor pricing model has been fitted. No example curve is displayed as a course-data result.

For the Gaussian model in sections 3.1-3.2 of `factor_yields.pdf`, write the state shock covariance as Omega. The handout instead writes a loading matrix Sigma multiplying standard-normal shocks, so **Omega = Sigma * Sigma'**. For bond loading B_n and maturity tau = n * Delta:

```text
log P_t(n) = a_n + B_n' * X_t
yield shock = -B_n' * u_(t+1) / tau
conditional yield variance = B_n' * Omega * B_n / tau^2
conditional yield volatility = sqrt(B_n' * Omega * B_n) / tau
```

This is the one-model-step shock in the annual yield at a fixed maturity. It can vary with maturity because the bond loadings and tau change. With fixed parameters and constant Omega, it stays constant over time at each maturity. Having N factors does not by itself imply constant volatility; the constant-covariance Gaussian specification does. Stochastic volatility is a separate extension. The Federal Reserve also describes constant yield volatility as a restriction of affine Gaussian models in [Tips from TIPS](https://www.federalreserve.gov/pubs/feds/2008/200830/index.html).

`nFactorYieldVolatility(bondLoadings, innovationCovariance, maturityYears)` performs this calculation. Loading columns correspond to maturities; the covariance and loadings must use the same state basis and units. Maturities are years, and log prices are dimensionless. The output gives annual-yield decimal shocks and basis points **per model step**, without square-root-of-time annualization. The covariance must be symmetric and positive semidefinite; only numerical roundoff below the relative tolerance is accepted in zero-variance directions.

The future pricing fit can send its coefficients to the live view with:

```matlab
ui.NFactor.UpdateVolatility(bondLoadings, innovationCovariance, maturityYears, Delta);
```

The graph and table then show the supplied model's curve, with weekly or monthly units according to Delta. `ui.NFactor.ClearVolatility()` removes an old curve when its pricing inputs change. This display hook does not estimate a VAR or calibrate risk-price parameters by itself.

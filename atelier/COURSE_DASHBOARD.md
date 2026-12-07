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
| N-Factor | PCA-based VAR estimation, coefficients, eigenvalues, fit charts, source dates and saved estimates. Pricing and Term premium still need their calibration; Volatility has the calculation and display ready for fitted bond loadings. |

## PCA

Choose GSW or FRED data, the month range, and yield levels or monthly changes. With GSW, choose the maximum maturity; with FRED, the inputs remain 3M, 2Y, 5Y, and 10Y. **Components to keep** controls the reconstruction and its RMSE. The loading chart always shows the first three components. Use the history selector to follow one of them over time.

Press **Run PCA** after changing settings. **Save PCA results** writes a new folder under `results/generated/pca-dashboard/runs/`, including the input settings, monthly table, loadings, explained variation, reconstruction errors, model, and chart. Hover over the saved message to see the full folder path.

The panel uses the same monthly covariance calculation and sign convention as `YieldCurvePCA.m`. The original script remains available. The first three components are labelled level, slope, and curvature as in the lecture; their actual shapes depend on the chosen data and sample.

## Vasicek

The [existing weekly dashboard guide](03-vasicek-model/DASHBOARD.md) still applies. Its controls now sit inside the Vasicek topic. The first three subtabs are **Estimation → Pricing → Term premium**. Worked **Calculations** and **Saved runs** remain available after them.

Estimation contains **Sample fit** and **Rolling forecasts**. Rolling forecasts refits rbar, theta and sigma from past weeks, predicts the following week, and compares its errors with keeping the last rate unchanged. Training windows start at 10 weeks. These controls do not change the rate parameters used for pricing.

Existing saved Vasicek runs are read from the same `results/generated/vasicek-dashboard/runs/` folder. New saves use that folder too. The ten-week minimum rolling-lambda window, yield RMSE, and premium views are unchanged.

PCA, Vasicek and N-Factor keep separate settings and results. The PCA topic uses monthly observations; the weekly Vasicek exercise uses the 1-month rate sampled at Friday end of period. Changing one topic does not refit or replace another. N-Factor can copy the PCA topic's settings, then recalculate its own factors on matched dates. The launcher does not run the old scripts that clear the workspace or close other figures.

## What remains

The earlier interactive yield-curve animation remains a standalone script. Stochastic Volatility remains a TODO section. N-Factor can now fit the VAR from the course data, but its bond pricing, risk-price calibration and term premium are still to do. The topics do not share a calibration or a forced common sample.

## N-Factor: estimate PCA and VAR

Open **N-Factor → Estimation** and press **Estimate PCA + VAR**. The default state is `[1-month short rate, PC1]`: two variables, with one principal component. The **Principal components** selector adds PC2 and PC3. Untick **Include 1-month short rate** to fit the principal components alone. A PCs-only VAR is enough for this estimation step; bond pricing later needs a separate formula linking those factors to the short rate.

The controls select the yield source, observation frequency, From/To periods, number of PCs, and GSW maximum maturity. **Use PCA tab settings** copies the source, dates, maximum maturity and component count from the PCA topic. It keeps the N-Factor frequency and short-rate choice. N-Factor always recalculates PCA on yield levels after matching the data; it does not copy monthly scores or the PCA topic's changes mode.

### Matching the observations

The default uses **GSW yields**, **Weekly Friday**, the **1-month DGS1MO rate**, and a step of **1/52 year**. Within each Friday-labelled week, it takes the last business day with complete yields and a short rate on that same day. A holiday or missing value can move that source day earlier in the week. If there is no complete common day, the week is omitted. **Sample dates** lists the dates actually used.

**Monthly** uses a step of **1/12 year**. With GSW, it takes the last common complete business-day row in each month. With FRED, it uses the supplied monthly-average Treasury series (3M, 2Y, 5Y and 10Y), matched to the average of available daily DGS1MO observations in that month. The supplied FRED yield files cannot provide weekly observations: choose GSW for weekly work, or select Monthly. Monthly scores are never interpolated into weekly factors.

PCA is centred and fitted on the selected matched yield rows. Its signs follow the existing PCA script. The model stores rates and PC scores in annual-rate decimals; the PCA plots show scores in percentage points. Changing the short-rate choice can change the matched sample and therefore the PCA results. Missing weeks or months are not joined across a gap when fitting the VAR.

### Reading A, B and Omega

The fitted equation uses a column of K states:

```text
X_next = A + B * X_now + u
A: K by 1
B: K by K
Omega = residual' * residual / N
```

Rows of B are the states being predicted; columns are the current states used to predict them. OLS fits all equations from the same one-period pairs. Omega keeps both the residual variances on its diagonal and the cross-state covariances off the diagonal. N is the number of usable lag pairs. The saved `OmegaDF` also divides the residual cross-products by `N-K-1`; after an eigenvalue cap, this is a descriptive scaling rather than an unbiasedness claim.

Use **Results to display** to switch between **Original OLS** and **Applied fit**. **Coefficients** shows A, B, Omega, shock sizes, stationary means and sample RMSE with their units. **Eigenvalues** shows the original and applied roots, the unit-circle plot, and the decomposition. **Fit diagnostics** compares each observed next-period state with its fitted value and plots the residual. **PCA factors** shows the loadings and scores used in this particular VAR.

The stationary mean is `(I-B)\A`. It is shown only when the displayed dynamics are stable, away from the numerical unit boundary, and the calculation is well conditioned. It is a model mean, not the same calculation as averaging the sample. The fit chart and RMSE use the same sample that estimated the PCA and VAR. They are not a test of forecasts on unseen data.

### Saving estimates

**Save estimates** writes a separate run under `results/generated/n-factor/runs/`. The full model is saved so the PCA basis, state order, units and VAR coefficients stay together. Hover over the saved message for the folder path.

| Files | Contents |
| --- | --- |
| `settings.csv`, `sample_summary.csv`, `source_dates.csv` | Choices, sample counts and source-date audit. |
| `states_annual_decimals.csv` | Matched state values and period labels. |
| `pca_yields_percent.csv`, `pca_loadings.csv`, `pca_mean.csv`, `pca_variance.csv` | Yield inputs and the fitted PCA basis. |
| `eigenvalues_original_applied.csv` | Roots before and after the cap. |
| `original_parameters.csv`, `original_B.csv`, `original_Omega.csv`, `original_OmegaDF.csv`, `original_sample_fit.csv` | Original OLS coefficients, covariance and fitted pairs. |
| `applied_parameters.csv`, `applied_B.csv`, `applied_Omega.csv`, `applied_OmegaDF.csv`, `applied_sample_fit.csv` | Applied coefficients, covariance and fitted pairs. |
| `fit_summary.csv`, `model.mat` | Fit summary and the complete MATLAB model. |

## N-Factor: check B after estimation

The dashboard runs the transition-matrix checks after fitting the VAR. `04-n-factor-model/analyzeVAR1Transition.m` also accepts B directly, for any number of states.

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

Use the fitted VAR transition matrix B here, not the PCA loading matrix or covariance matrix.

### Optional cap after fitting

The Estimation tab starts with **Cap |eigenvalue| > 1 at 0.95** checked. It moves each eigenvalue with magnitude **strictly above 1** to magnitude **0.95**. Negative roots keep their sign; complex roots keep their angle. Roots already below 1 stay unchanged, including 0.98. A root exactly at 1 also stays unchanged and still fails the strict stability check. This rule applies to the VAR transition matrix, not the PCA covariance eigenvalues.

```matlab
adjustment = capVAR1Eigenvalues(B);
B_for_pricing = adjustment.B;
adjustment.OriginalB
adjustment.Original.Stability
adjustment.Applied.Stability
adjustment.EigenvalueChanges
```

The cap helper keeps the original estimate, the applied matrix, and both sets of diagnostics. With a usable eigenvector basis, it replaces the selected diagonal entries in D and rebuilds B. Otherwise it adjusts real Schur blocks, keeping complex pairs together. This is a chosen adjustment after fitting; it does not show that the original OLS fit was stable.

The data-fitting function `estimateVAR1` goes further: if B changes, it refits the intercept for that fixed B, then recalculates fitted values, residuals, Omega and RMSE. **Applied fit** shows those recalculated results. **Original OLS** keeps the unrestricted estimates. Turning the cap off restores the original fit; turning it on starts from the original estimate again. Either change clears any old volatility curve because its pricing coefficients need to be fitted again.

`ui.NFactor.PrepareTransition(B)` remains available for a matrix-only check. It has no observations with which to estimate A or Omega. `ui.NFactor.ClearTransition()` clears the model and downstream curve.

## N-Factor: four stages and volatility

The nested tabs follow **Estimation → Pricing → Term premium → Volatility**. Estimation fits the PCA-based VAR. Pricing and Term premium show their equations while the short-rate mapping and risk-price calibration are still to do. Volatility has a maturity-curve plot and table, initially empty because the N-Factor bond loadings have not been fitted. No example curve is displayed as a course-data result.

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

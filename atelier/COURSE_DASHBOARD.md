# Course dashboard

From the repository folder in MATLAB:

```matlab
addpath('atelier');
CourseDashboard;
```

You can also open `atelier/CourseDashboard.m` and press **Run**. The window starts in **Presentation** mode. MATLAB builds this view from the included data each time you launch the dashboard.

**Sample & method** changes the shared comparison's dates, data, estimator, risk-price choices and rolling window. **Save run** keeps the numerical results, input fingerprints, MATLAB model and standalone HTML together. **Open saved run** restores those results and their matching report. The offline browser version can inspect saved results; recalculating a new sample uses MATLAB.

Use the top-right selector or **Full workspace** in the presentation sidebar for the original detailed topics:

| Tab | What is ready |
| --- | --- |
| Yield curve | Play the monthly Treasury yield history or move the slider to a specific month. |
| PCA | Daily or monthly yield data, component loadings, explained variation, factor histories, and reconstruction errors. |
| Vasicek | Estimation, Pricing, and Term premium, with Calculations and Saved runs after those three stages. |
| N-Factor | PCA-based VAR estimation, constant or diagonal state-dependent risk prices, yield fits, forwards, individual-factor contributions, volatility by maturity, and saved runs. |

## Offline browser export

To build both views from the same dates and maturities, run these lines in MATLAB from the project folder.

```matlab
addpath(genpath('atelier'));
exportCoursePresentationPair;
```

Open `presentation/index.html` for the baseline or `presentation/state-dependent/index.html` for the handout model. Keep the folders together so the links between views work. Each page includes the results, charts and fonts and opens offline without MATLAB. Repeating the command replaces the two local exports.

## PCA

The default PCA setup uses daily FRED yield changes. Choose Daily or Monthly observations, yield levels or changes, and a maximum maturity. GSW and the older FRED monthly inputs remain available. **Components to keep** controls reconstruction and its RMSE. The loading chart shows the first three components; use the history selector to follow one over time.

Press **Run PCA** after changing settings. **Save PCA results** writes a new folder under `results/generated/pca-dashboard/runs/`, including the input settings, daily or monthly table, loadings, explained variation, reconstruction errors, model, and chart. Hover over the saved message to see the full folder path.

The original GSW and monthly FRED options keep the calculation in `YieldCurvePCA.m`. The daily comparison follows the shared code's covariance PCA and sign convention. Its PCA tab uses quoted yield changes; N-Factor separately builds PCs from weekly, continuously compounded yield levels. See [the calculation comparison](CALCULATION_COMPARISON.md).

## Vasicek

The [existing weekly dashboard guide](03-vasicek-model/DASHBOARD.md) still applies. Its controls now sit inside the Vasicek topic. The first three subtabs are **Estimation → Pricing → Term premium**. Worked **Calculations** and **Saved runs** remain available after them.

Under **Estimation → Rolling estimates & forecasts**, follow r̄, θ and σ through time. **Rolling** uses the most recent weeks (260 by default, 10 minimum). **Expanding** keeps the first date and adds each new Friday. Both predict the following week and compare their errors with keeping the last rate unchanged. Pricing still uses the full sample.

Existing saved Vasicek runs are read from the same `results/generated/vasicek-dashboard/runs/` folder. New saves use that folder too. The ten-week minimum rolling-lambda window, yield RMSE, and premium views are unchanged.

PCA, Vasicek and N-Factor keep separate settings and results. The comparison PCA can use daily changes, while Vasicek and N-Factor use Friday end-of-period observations. Changing one topic does not refit another. N-Factor can copy PCA settings, then recalculate its own factors on matched dates. The launcher does not run the old scripts that clear the workspace or close other figures.

## Where to see volatility

Open **N-Factor → Volatility** to see how the size of an unexpected yield move varies by maturity. Chapter 08, **Model checks**, compares the size of total weekly changes in the model and data. It also shows whether bigger moves tend to occur when rates are higher. The analysis stops short of fitting a stochastic-volatility model.

## N-Factor: estimate PCA and VAR

Open **N-Factor → Estimation** and press **Estimate PCA + VAR**. The default state is `[1-month short rate, PC1]`: two variables, with one principal component. The **Principal components** selector adds PC2 and PC3. Untick **Include 1-month short rate** to fit the principal components alone. A PCs-only VAR is enough for this estimation step; bond pricing later needs a separate formula linking those factors to the short rate.

The controls select the yield source, observation frequency, From/To periods, number of PCs, maximum maturity, and plain or anchored OLS. **Use PCA tab settings** copies the source, dates, maximum maturity and component count from the PCA topic. It keeps the N-Factor frequency and short-rate choice. N-Factor always recalculates PCA on yield levels after matching the data; it does not copy monthly scores or the PCA topic's changes mode.

### Matching the observations

The default uses **FRED daily comparison**, **Weekly Friday**, the **1-month rate**, and a step of **1/52 year**. It takes the last one-month observation of each completed week and the curve from that same source day. The default curve maturities are 3M, 6M, 1Y, 2Y, 3Y, 5Y, 7Y and 10Y. The GSW alternative retains its last common complete business-day sampling. **Sample dates** lists the actual source days.

**Monthly** uses a step of **1/12 year**. GSW takes the last common complete business-day row in each month. The daily FRED comparison uses month-end rows from its daily snapshot. The older **FRED monthly** option uses the supplied monthly-average series (3M, 2Y, 5Y and 10Y), matched to monthly averages of DGS1MO. That older option cannot supply weekly data. Monthly scores are never interpolated into weekly factors.

PCA is centred and fitted on the selected matched yield rows. Its signs follow the existing PCA script. The model stores rates and PC scores in annual-rate decimals; the PCA plots show scores in percentage points. Changing the short-rate choice can change the matched sample and therefore the PCA results. Missing weeks or months are not joined across a gap when fitting the VAR.

### Reading A, B and Omega

The fitted equation uses a column of K states:

```text
X_next = A + B * X_now + u
A: K by 1
B: K by K
Omega = residual' * residual / (N-1)   % FRED comparison
```

Rows of B are the states being predicted; columns are the current states used to predict them. OLS fits all equations from the same one-period pairs. Omega keeps residual variances on its diagonal and cross-state covariances off the diagonal. N is the number of usable lag pairs. The FRED comparison divides by `N-1`, matching the shared code; the original GSW setup divides by `N`. `OmegaDF` uses `N-K-1` for plain OLS or `N-K` for anchored OLS. After a cap, these are descriptive scalings rather than unbiasedness claims.

Use **Results to display** to switch between **Original OLS** and **Applied fit**. **Coefficients** shows A, B, Omega, shock sizes, stationary means and sample RMSE with their units. **Eigenvalues** shows the original and applied roots, the unit-circle plot, and the decomposition. **Fit diagnostics** compares each observed next-period state with its fitted value and plots the residual. **PCA factors** shows the loadings and scores used in this particular VAR.

For plain OLS, the stationary mean is `(I-B)\A`; anchored OLS fixes it to the sample mean. It is shown only when the displayed dynamics are stable and the calculation is well conditioned. The fit chart and RMSE use the same sample that estimated PCA and the VAR. They are not a forecast test on unseen data.

## N-Factor: choose which risks to price

After estimating the VAR, open **N-Factor → Pricing**. The default two-state model keeps both lambdas:

| Checkbox | Which shock it prices | Default |
| --- | --- | --- |
| lambda 1 | 1-month short-rate shock | Fixed at zero |
| lambda 2 | PC1 level shock | Estimated |

Press **Fit risk prices**. A ticked lambda is estimated. An unticked lambda uses the coefficient entered in its **Fixed value** box, which starts at zero. The fixed-value box is disabled while that lambda is being estimated. Check both boxes to estimate both values together, or keep lambda 1 as a supplied coefficient and estimate lambda 2.

If every box is unchecked, the model uses the entered coefficients without estimating any lambdas. Setting all of those values to zero gives the zero-risk-price comparison. When PC2 and PC3 are added, their checkboxes and fixed-value inputs appear too. Choices and fixed values follow the state names when the number of factors changes. These are Pricing controls; PCA and VAR estimation still provide the historical dynamics.

The **Constant risk prices** baseline sets capital Lambda to zero. Choose **State dependent (diagonal Lambda)** to use handout equation (10): `lambda_t = lambda0 + Lambda * X_t`. The original checkboxes select the intercepts lambda0. The additional table independently selects each diagonal slope, with a supplied fixed coefficient when unchecked. Lambda 1 and lambda 2 identify shocks, rather than the constant and state-dependent parts of the formula. Risk prices apply to one standard-normal shock per model step; they are not interest-rate percentages. States use annual decimals.

With state dependence, the pricing transition is `B - Sigma * Lambda` and the pricing intercept is `A - Sigma * lambda0`. Physical estimation stays fixed. The diagonal slopes are calibrated numerically; conditional on those slopes, lambda0 has a direct least-squares solution. The solver keeps the best converged result from its starts and does not claim a global optimum. Pricing roots are reported without an extra eigenvalue cap. Rolling windows refit lambda0 while the diagonal Lambda stays at its full-sample fitted value; these are historical calibrations.

The shock convention matters when fitting only some lambdas. We use a lower-triangular Cholesky factor Sigma with `Omega = Sigma * Sigma'`, in the displayed state order. In `[short rate, PC1]`, the first shock can affect both states; the second is the part of the PC1 shock left after accounting for the short-rate shock. The saved shock-loading matrix records this choice.

Pricing holds the applied VAR estimates fixed and uses equation (12), with the short rate as the first state. It fits the selected lambdas to the selected maturities of the active source. The FRED comparison follows the shared code's converted par-yield proxy; GSW uses zero-coupon yields. The older monthly FRED and PCs-only choices remain available for estimation.

For constant lambdas, the risk-adjusted intercept is `A - Sigma * lambda`; the transition B is unchanged. Log bond prices are linear in the selected lambdas, so the fit uses a direct least-squares solve after allowing for the supplied fixed coefficients. If selected terms cannot be distinguished by the available maturities, the fit reports that problem. The design condition number is shown with the results.

The charts show the average yield curve, a loss profile for a selected lambda, and observed versus fitted yields at a chosen maturity. A loss profile holds the other coefficients fixed. With **Rolling lambda calibration** enabled, the profile becomes a time series with dashed means. Windows start at 10 steps: 10 weeks with weekly data. These windows refit lambda only, with PCA and the VAR held fixed; their errors are historical fits.

Changing a checkbox or fixed coefficient clears the previous pricing fit, term-premium view and volatility curve. Changing the VAR sample, factor count or eigenvalue cap also clears them. A display-only switch between original and applied VAR coefficients does not refit pricing; pricing always uses the applied VAR.

### Saving estimates and pricing

**Save estimates** in Estimation and **Save run** in Pricing write a separate run under `results/generated/n-factor/runs/`. The full model keeps the PCA basis, state order, VAR coefficients, checkbox choices and any completed pricing fit together. Hover over the saved message for the folder path.

| Files | Contents |
| --- | --- |
| `settings.csv`, `sample_summary.csv`, `source_dates.csv` | Choices, sample counts and source-date audit. |
| `states_annual_decimals.csv` | Matched state values and period labels. |
| `pca_yields_percent.csv`, `pca_loadings.csv`, `pca_mean.csv`, `pca_variance.csv` | Yield inputs and the fitted PCA basis. |
| `eigenvalues_original_applied.csv` | Roots before and after the cap. |
| `original_parameters.csv`, `original_B.csv`, `original_Omega.csv`, `original_OmegaDF.csv`, `original_sample_fit.csv` | Original OLS coefficients, covariance and fitted pairs. |
| `applied_parameters.csv`, `applied_B.csv`, `applied_Omega.csv`, `applied_OmegaDF.csv`, `applied_sample_fit.csv` | Applied coefficients, covariance and fitted pairs. |
| `fit_summary.csv`, `model.mat` | Fit summary and the complete MATLAB model. |
| `risk_price_selection.csv` | Active states, which lambdas are free, and entered fixed values, including before a pricing fit. |
| `risk_prices.csv`, `pricing_shock_loadings.csv` | Fitted and fixed lambda coefficients and the Cholesky shock convention. Written after pricing. |
| `pricing_fit.csv`, `pricing_summary.csv`, `pricing_yields.csv` | Yield-fit errors, specification, curves, exact rate components, term premiums and observed-minus-model gaps. Written after pricing. |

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

The cap is checked initially. **FRED comparison** uses the shared code's maximum magnitude of **0.999**. The original **GSW** setup moves roots strictly above one to magnitude **0.95**, leaving stable roots and exact unit roots unchanged. Negative roots keep their sign; complex roots keep their angle. These rules apply to the VAR transition matrix, not the PCA covariance eigenvalues. Uncheck the cap to inspect unrestricted estimates.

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

The nested tabs follow **Estimation → Pricing → Term premium → Volatility**. Estimation fits the PCA-based VAR. Pricing fits the checked risk-price intercepts and, when selected, diagonal slopes. The last two tabs then use the fitted bond coefficients and covariance. They stay empty until pricing is fitted.

**Term premium** compares the model yield with the exact rate component obtained by setting all lambdas to zero. That component includes the Gaussian variance term; it is not simply the average expected future rate. The table reports the observed-minus-model gap separately. With capital Lambda set to zero, the exact premium is constant over time at each maturity, although it can differ across maturities.

**By factor · handout 3.3** shows the constant and each state's contribution to the rate component and premium. Choose a date or the sample average, then a maturity. The totals reconstruct the model yield. Setting both lambda0 and Lambda to zero produces the physical rate component. Nonzero Lambda allows the premium to vary with the states.

In Pricing, switch the average-curve selector to **One-step forward rates**. Each point is the annual forward rate for the final model step ending at that maturity, calculated from adjacent model bond prices. The saved run includes `one_step_forward_rates.csv`, `factor_decomposition.csv`, the state-price matrix and the risk-price selections. See [the handout calculation map](FACTOR_YIELDS.md).

For the Gaussian model in sections 3.1-3.2 of `factor_yields.pdf`, write the state shock covariance as Omega. The handout instead writes a loading matrix Sigma multiplying standard-normal shocks, so **Omega = Sigma * Sigma'**. For bond loading B_n and maturity tau = n * Delta:

```text
log P_t(n) = a_n + B_n' * X_t
yield shock = -B_n' * u_(t+1) / tau
conditional yield variance = B_n' * Omega * B_n / tau^2
conditional yield volatility = sqrt(B_n' * Omega * B_n) / tau
```

This is the one-model-step shock in the annual yield at a fixed maturity. It can vary with maturity because the bond loadings and tau change. With fixed parameters and constant Omega, it stays constant over time at each maturity. Having N factors does not by itself imply constant volatility; the constant-covariance Gaussian specification does. Stochastic volatility is a separate extension. The Federal Reserve also describes constant yield volatility as a restriction of affine Gaussian models in [Tips from TIPS](https://www.federalreserve.gov/pubs/feds/2008/200830/index.html).

`nFactorYieldVolatility(bondLoadings, innovationCovariance, maturityYears)` performs this calculation. Loading columns correspond to maturities; the covariance and loadings must use the same state basis and units. Maturities are years, and log prices are dimensionless. The output gives annual-yield decimal shocks and basis points **per model step**, without square-root-of-time annualization. The covariance must be symmetric and positive semidefinite; only numerical roundoff below the relative tolerance is accepted in zero-variance directions.

The Pricing tab updates Volatility automatically. A separately fitted model can also send its coefficients with:

```matlab
ui.NFactor.UpdateVolatility(bondLoadings, innovationCovariance, maturityYears, Delta);
```

The graph and table then show the supplied model's curve, with weekly or monthly units according to Delta. `ui.NFactor.ClearVolatility()` removes an old curve when its pricing inputs change. This display hook does not estimate a VAR or calibrate risk-price parameters by itself.

# The calculations in factor_yields.pdf

This maps Antonio Mele's *Discrete Time Formulations of Yield Curve Models*
(16 November 2026) to our implementation. The model step is one week, so
`Delta = 1/52`. Rates and yields inside the calculations are annual decimals.
Theta and sigma in the discrete-time dynamics describe one weekly step.

| Handout | Calculation | Code |
| --- | --- | --- |
| Section 1, (1) | Bond price and annual continuously compounded yield | `weeklyVasicekCoefficients`, `nFactorAffineCoefficients`, `completeNFactorPricing` |
| Section 1 | One-step annual forward: minus the difference of adjacent log prices divided by Delta | `completeNFactorPricing`, `priceWeeklyVasicek` |
| (3) | Weekly short-rate dynamics; theta, long-run rate and shock standard deviation | `estimateRateAR1`, `estimateWeeklyVasicek` |
| (4)-(5) | Pricing recursion with the normalized Gaussian pricing kernel | Used analytically in the coefficient recursions; checked by a separate Gaussian integration calculation |
| (6)-(7) | Vasicek bond coefficients, starting at A1 = 0 and B1 = -Delta | `weeklyVasicekCoefficients` |
| Section 2.2.2 | Exact physical rate component, expected-rate approximation and convexity gap | `weeklyVasicekDecomposition`, `fitCourseSample` |
| (8) | VAR intercept, transition and complete residual covariance | `estimateVAR1` |
| (9)-(10) | lambda_t = lambda0 + diagonal Lambda times X_t | `fitNFactorStateRiskPrices` |
| (11)-(12) | Affine bond prices with pricing transition B - Sigma Lambda | `nFactorAffineCoefficients` |
| Section 3.3 | Physical rate component and premium, split into a constant and individual states | `completeNFactorPricing` |
| Section 4 | Estimate physical dynamics first; then minimize squared yield errors over dates and maturities | `fitCourseSample`, `fitNFactorRiskPrices`, `fitNFactorStateRiskPrices` |

Equations (4)-(5) specify the pricing model. We use their Gaussian expectation
analytically; there is no separate regression that estimates a pricing kernel
observation by observation.

## Using the full workspace

1. Open `CourseDashboard`, choose **Full workspace**, then **N-Factor**.
2. Estimate the PCA and VAR in **Estimation**.
3. In **Pricing**, keep **Constant risk prices** for the original baseline, or
   select **State dependent (diagonal Lambda)** for the handout's extension.
4. The existing checkboxes select the risk-price intercepts. The additional
   table separately selects diagonal slopes. The professor's preferred PC1
   shock remains the default. Unchecked coefficients use their supplied values.
5. In **Term premium → By factor**, select a date and maturity. The constant
   and state contributions add to the physical rate component and premium.
6. Switch the Pricing curve selector to **One-step forward rates** for the
   rate applying over the final week of each bond's maturity.

The presentation uses the same functions. **Sample & method → Risk-price model**
switches between constant and state-dependent prices for the VARs. Vasicek keeps
the constant price in the handout's section 2. The selected shock setting applies
to both the intercepts and slopes in the shared comparison; the full workspace
allows those selections to differ.

## What the breakdown means

The physical rate component includes the effect of uncertainty inside bond
discounting. It is not just the average expected short rate. Its constant is
`-alpha_n / tau`; state i contributes `-beta_n(i) * X_t(i) / tau`.

The premium's constant is `(alpha_n - A_n) / tau`; state i contributes
`(beta_n(i) - B_n(i)) * X_t(i) / tau`. These terms sum to the model yield minus
the physical rate component. With Lambda equal to zero, the bond loadings
coincide and all state contributions to the premium are zero.

The separate **priced-shock attribution** answers a different question. With
constant prices it is linear. With state dependence, changing a shock price also
changes bond loadings, so we average the extra premium across all inclusion
orders (Shapley attribution). Those contributions still add to the total, but
depend on the Cholesky definition and ordering of shocks.

## Checks and practical limits

`checkNFactorHandout` recovers known intercepts and slopes, checks fixed choices,
compares bond prices with an independently accumulated Gaussian short-rate sum,
checks the state-dependent pricing kernel, reconstructs both decompositions,
and verifies forwards against adjacent log prices. `checkCourseComparison`
checks that the constant-price baseline remains unchanged.

The state-price fit uses numerical search for the diagonal slopes and an exact
least-squares solve for the intercepts at each proposed slope. Multiple starts
reduce dependence on initialization; this is not a proof of a global minimum.
The physical VAR can use the existing, disclosed eigenvalue cap. The pricing
transition is not silently capped; finite-maturity prices do not require a
stationary risk-neutral transition.

The FRED comparison uses converted Treasury quotes as proxies, following the
shared class example. Converting compounding does not produce zero-coupon
yields. Select **GSW** for the zero-coupon yield data that more directly match
the handout's setup. The observed one-month rate remains a short-rate proxy.

The continuous-time theory illustration, event studies, forecasting checks and
empirical diagnostics go beyond this discrete-time handout. A stochastic-volatility
model remains a separate topic and is not claimed here.

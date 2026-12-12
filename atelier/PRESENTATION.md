# Preparing the atelier presentation

Use the current shared repository as the base. Keep one saved set of dates,
maturities and estimation settings for the main comparison.

## Milestones

1. Compare Vasicek, `[r, PC1]` and `[r, PC1, PC2]` on the same source days and
   maturities. Save the settings, coefficients and results together.
2. Add the continuous-time Vasicek theory view. Explain its annual units and
   distinguish chosen-parameter curves from a fitted model. The user confirmed
   the same scope as the other group: theoretical curves plus weekly empirical estimation.
3. Add a focused event study using the selected main PCA basis. Explain the
   before/after curve and each factor's contribution, without claiming causality.
4. Provide a calm, readable presentation view and keep the full workspace for
   detailed analysis. Use the same validated results in MATLAB and an offline
   HTML companion. Include a short walkthrough suitable for a 15-minute presentation.
5. Provide an optional FRED refresh using a private local key. Keep saved data
   and offline presentation runs available; never embed the key in HTML or Git.

Each completed milestone gets appropriate calculation and UI checks, a
conventional commit, a GitHub push and a verified update of the Desktop checkout.

## Design direction

Keep the existing forest-green, blue, amber and sage palette. Use generous
spacing, readable formulas and plain English. Start with the question a chart
answers. Keep matrices, diagnostics and less-used settings in the full workspace.

The main presentation covers PCA, weekly Vasicek, the three-state VAR, pricing
errors and term premiums. Stochastic volatility and further model extensions stay
outside this pass. Historical pricing fits and forecasts must remain clearly labelled.

## Build a matched comparison

```matlab
addpath(genpath('atelier'));
comparison = buildCourseComparison;
disp(comparison.Summary);
folder = saveCourseComparison(comparison, 'results/generated/presentation/runs');
```

The default fits one risk price per model: the short-rate shock for Vasicek,
and the PC1 shock for the two VARs. `RiskSelection = 'All shocks'` estimates
every shock price. The saved run records the choice. All models use exactly
the same pricing observations and maturities. Their PCA/VAR dynamics remain
fixed during optional rolling lambda calibration.

# Preparing the atelier presentation

Use the current shared repository as the base. Keep one saved set of dates,
maturities and estimation settings for the main comparison.

## Open the presentation

In MATLAB, run `addpath('atelier'); CourseDashboard;`. The window starts in
**Presentation** view. The top-right selector opens the detailed workspace.

Without MATLAB, open `presentation/index.html` in a browser. The charts, theory
controls and event views work offline. Its sample is saved; use MATLAB to estimate
new settings. **Open saved results** loads another exported `presentation-data.json`.

The MATLAB view's **Sample & method** controls the shared calculation. **Save run**
keeps CSV files, a MATLAB model, input fingerprints, JSON and HTML under
`results/generated/presentation/runs/`. **Open saved run** restores a whole run.
Use the arrow keys to move between topics when an input control is not focused.
Choose **Light view** if the room or projector makes the dark view hard to read.

## A 15-minute walkthrough

| Time | View | What to explain |
| --- | --- | --- |
| 1 minute | The question | We compare models on the same observations and maturities. The goal is to understand the curve and its pricing errors. |
| 3 minutes | PCA | PC1 is mostly level, PC2 mostly slope and PC3 mostly curvature. The variance percentages describe the selected yield changes. |
| 3 minutes | Vasicek weekly fit | rbar is the long-run level, theta is the weekly pull toward it and sigma is the unexpected weekly shock size. |
| 2 minutes | Vasicek theory | These curves use chosen continuous-time parameters. Show how one control changes the curve, then restore the lecture example. |
| 3 minutes | N-Factor | Add PC1 and PC2 to the short rate. Estimate their joint dynamics first, then fit the selected prices of risk. Compare pricing errors. |
| 2 minutes | Term premium | Reprice with all risk prices set to zero. The gap from the fitted yield is the model premium. |
| 1 minute | Event studies | Use one before/after window to explain the factor shapes in economic terms. |

On the default saved FRED sample, the two-state model fits better than the
three-state model when only PC1's risk price is free. More states do not guarantee
a better yield fit under a restricted risk-price specification. **All shocks** is
an alternative to compare; the dashboard reports the actual result.

The main PCA uses daily changes; the VAR separately uses weekly yield levels.
State this distinction when moving between those views. Rolling risk-price fits
are historical calibrations, with the PCA and VAR held fixed. The separate rolling
forecast tests remain in the full workspace.

## Optional FRED connection

Copy `.env.example` to `.env.local` and put your FRED key after `FRED_API_KEY=`.
Alternatively, set that environment variable before starting MATLAB. The private
file is ignored by Git. The key is never included in the HTML or saved models.

Use **Refresh FRED** in the MATLAB presentation footer. It downloads the eleven
daily Treasury series to a new folder under `data/private/fred-snapshots/` and
connects that snapshot. The requested sample dates stay unchanged; extend them
explicitly in **Sample & method** if needed. Existing snapshots and the supplied
class data stay available. No download is needed to present the saved report.

The implementation follows the [FRED observations API](https://fred.stlouisfed.org/docs/api/fred/series_observations.html).
Automated checks use simulated responses; an authenticated live download requires
your locally configured key.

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

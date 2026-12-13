# Preparing the atelier presentation

Use the current shared repository as the base. Keep one saved set of dates,
maturities and estimation settings for the main comparison.

## Open the presentation

In MATLAB, run `addpath('atelier'); CourseDashboard;`. The window starts in
**Presentation** view. The top-right selector opens the detailed workspace.

Without MATLAB, open `presentation/index.html` for the constant-price baseline,
or `presentation/state-dependent/index.html` for the completed handout model.
The header links these saved views. Charts and controls work offline. Use MATLAB
to estimate another sample. Older saved runs still open, with a clear message
for calculations that they do not contain.

The MATLAB view's **Sample & method** controls the shared calculation. **Save run**
keeps CSV files, a MATLAB model, input fingerprints, JSON and HTML under
`results/generated/presentation/runs/`. **Open saved run** restores a whole run.
Use the arrow keys to move between topics when an input control is not focused.
Choose **Light view** if the room or projector makes the dark view hard to read.

## A 15-minute walkthrough

| Time | View | What to explain |
| --- | --- | --- |
| 1 minute | The question | Compare all models on the same observations and maturities. |
| 2 minutes | PCA | Level, slope and curvature; connect the factors to familiar yield averages and spreads. |
| 3 minutes | Vasicek weekly fit | Explain the long-run rate, slow mean reversion and unexpected weekly shock. |
| 1 minute | Vasicek theory | Show one control, then restore the lecture example. These parameters are chosen, not fitted here. |
| 4 minutes | N-Factor | Estimate dynamics first, then price risk. Compare constant and diagonal state-dependent prices. Show the forward-rate disclosure briefly. |
| 3 minutes | Term premium | Set both lambda0 and Lambda to zero for the physical component. Open the state breakdown for one date and maturity. |
| 1 minute | Curve forecast | Show the past-only test and its no-change comparison. Discuss what failed as well as what improved. |

Keep **Model checks** and **Event studies** available for questions. They are
supporting analysis, rather than extra sections to rush through.

On the saved FRED sample, the constant-price two-state model fits better than
the three-state model: yield RMSE is 38.6 bp versus 59.3 bp (Vasicek: 60.1 bp).
Allowing all constant shock prices still gives 37.8 bp versus 59.1 bp. The issue
is not just the restriction on which shock is priced: adding PC2 changes the
physical dynamics, and the second-stage constant-price fit cannot freely change
the bond loadings.

With diagonal state dependence and the default PC1 shock selection, the two VAR
RMSEs are about 35.2 bp and 54.6 bp. Each VAR now estimates an intercept and a
slope for its selected shock price. Vasicek keeps the constant price in the
handout's section 2. More states still do not automatically improve the fit.

The main PCA uses daily changes; the VAR separately uses weekly yield levels.
Rolling pricing windows refit the risk-price intercepts while PCA, physical
dynamics and the diagonal Lambda stay fixed. These are historical calibrations,
separate from the forecast test.

## How to explain the calculations

**State-dependent prices:** “The price attached to a shock can change with
today's rates and factors. We estimate those pricing coefficients after fitting
the historical rate dynamics.” The full workspace has separate selections for
intercepts and diagonal slopes.

**By factor:** “The handout splits the rate component and the premium into a
constant plus contributions of today's states. The pieces add back to the model
yield.” Choose the **Handout 3.3** disclosure in Term premium, or **By factor** in
the full workspace. This differs from attribution by priced shocks. The physical
rate component includes uncertainty inside discounting; it is not simply the
average expected future short rate.

**Forwards:** “A bond yield averages the rate over its whole life. The one-week
forward here is the rate for its final week.” It uses adjacent model bond prices,
not differences between the displayed yearly yield observations.

**Curve test:** “We fit PCA, dynamics and risk prices through 15 October 2021,
then freeze them and predict later curves thirteen weeks ahead.” Those dates
refer to the shipped sample; a new run uses its first 80% for training. The main
coverage number uses actual observed yields. Coverage of fitted model yields is
a separate diagnostic. Bands include model process uncertainty, not parameter
uncertainty or remaining pricing error. They apply to each maturity separately.

The **latest future curve** uses the latest fitted model through the saved
sample's final date. Historical scores continue to use the older frozen fit.
A lower RMSE at a few maturities does not by itself establish statistical
significance; thirteen-week test windows overlap.

**Model checks:** “We compare the same quantities in the data and model: total
weekly changes, persistence and volatility of levels.” Model changes include
both the predictable movement and unexpected shock. The rate-level scatter
motivates studying changing volatility; this project does not estimate a
stochastic-volatility model.

See [the handout calculation map](FACTOR_YIELDS.md) for the equations and code.
Gabriele's 13 December bundle supplied the starting PCA-spread, forecast and
empirical-diagnostic additions. The integration adds past-only training,
observed-yield coverage and consistent change-volatility calculations.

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
3. Add the handout's state-dependent prices, state decomposition and forwards.
   Retain event studies and priced-shock attribution as supporting views.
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

The presentation covers PCA, weekly Vasicek, the three-state VAR, constant and
state-dependent pricing, term premiums, forwards and a past-only curve test.
Stochastic volatility remains a separate topic. Historical fits and predictions
are labelled separately.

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

## Rebuild the two offline views

```matlab
addpath(genpath('atelier'));
exportCoursePresentationPair;
```

This rebuilds the baseline and handout pages on identical source days and inputs.
Both contain their saved results and fonts; neither needs an API connection.

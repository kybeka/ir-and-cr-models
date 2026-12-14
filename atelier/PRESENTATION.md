# Preparing the atelier presentation

Start with [the browser presentation](../presentation/index.html). At minute ten
switch to MATLAB. Keep the [screenshot guide](../output/Atelier-visual-guide.html)
on a second screen for numbered clicks and speaking notes. The
[compact script](PRESENTER_SCRIPT.md) also includes launch steps and a fallback.

## If you have five minutes

Open the [baseline](../presentation/index.html) in a browser. Check the header
for **Baseline** and **6 Nov 2026**. The first page should show **1,319 weeks**.
Keep **Short rate + PC1** and **10Y** selected for the examples below. If the
sample ends on a different Friday, the numbers will differ.

1. **01 · The question** — “If we know the one-month Treasury rate, how much
   does that tell us about the rest of the yield curve?” Point to the table.
   “The curves look close on average, but they can miss by quite a lot in individual
   weeks. We measure those misses across eight maturities. Smaller is better.”
2. **02 · PCA → 03 · Vasicek** — “Yields of different maturities often move together.
   We call that common movement the level, or PC1. We first try a model that
   uses the short rate alone. It tends to drift back towards 1.84%, but slowly.
   Our estimate puts the time to close half the gap at about five years.”
3. **05 · N-Factor** — “First we estimate how rates move from week to week.
   Then we keep that relationship fixed and find the price of risk that brings
   model yields closest to observed yields. Adding the level cuts the error
   from 60.1 to 38.6 basis points. Adding the slope takes it back up to 59.3.”
4. **06 · Term premium** — “What does that mean for a ten-year bond? We
   price it twice. With the price of risk set to zero, the average model yield
   is 1.74%. With risk priced in, it’s 3.29%. The difference, 1.55 percentage
   points, is our estimate of the term premium.” Point to **155.0 bp**.
5. **07 · Curve forecast** — “Could we have predicted yields we hadn’t seen
   yet? For the ten-year yield, looking thirteen weeks ahead, our error was
   43.4 basis points. Just using today’s yield gave 47.9. We only beat that
   simple rule at three of the eight maturities.”

**One comparison worth showing.** In chapter 07, click **Handout model**.
The 10Y forecast error rises from **43.4 to 73.2 bp**. Click **01** to show
that the historical error across all maturities fell from **38.6 to 35.2 bp**.
“Letting the price of risk change with the level helped explain the past.
It didn’t help us predict the next thirteen weeks in this test.” Click
**Constant baseline** to return.

**If the projector or timing goes wrong**, stay on page 01 or use the table
below. “Adding the overall level of yields helped most. Adding the slope
made the fit worse. Even our best historical fit failed to beat an unchanged
yield forecast at any of the eight maturities.” The two HTML files work
offline. Keep them in their original folders so the switch works.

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

In **Vasicek · weekly fit**, select **Rolling window** to follow the long-run rate (r̄), the fraction of the gap closed each week (θ) and the typical weekly shock (σ). Choose a window from 10 to 1,040 weeks, depending on the sample. Click a chart or drag the slider to read all three values for the same Friday. Dashed lines show the full sample. Orange dots flag fits where the model limited persistence.

To see what happens when you add four weeks to the sample, choose **Expanding window → Last 5 Fridays**. The first date stays fixed. The price and term premium charts continue to use the full sample.

## A 15-minute walkthrough

| Time | View | What to explain |
| --- | --- | --- |
| 1 minute | The question | Compare all models on the same observations and maturities. |
| 2 minutes | PCA | Connect level, slope and curvature to familiar yield averages and spreads. |
| 3 minutes | Vasicek weekly fit | Explain the long-run rate, slow mean reversion and unexpected weekly shock. |
| 1 minute | Vasicek theory | Move one slider, then restore the lecture example. These parameters come from the example. |
| 4 minutes | N-Factor | Start with **Short rate + PC1**, then add PC2. Show how the pricing error changes. Compare the baseline with the handout model. |
| 3 minutes | Term premium | The dashboard already reprices with both λ⁰ and Λ set to zero. Start with the sample average, then open the state breakdown for one date and maturity. |
| 1 minute | Curve forecast | Show the past-only test and its no-change comparison. Discuss what failed as well as what improved. |

Keep **Model checks** for questions about volatility and how long changes in rates last.

## What to say about the results

“With the short rate alone, our typical pricing error is about 60 basis points.
Adding the level of the curve brings it down to 39. Adding the slope brings
it back up to 59. The simpler two-variable model fits these yields best.”

These are historical yield errors on the saved FRED sample. We measure them
with root mean squared error (RMSE). A hundred basis points (bp) equal one
percentage point.

| Variables | Baseline | All constant risk prices estimated | Handout model |
| --- | ---: | ---: | ---: |
| Short rate | 60.1 bp | 60.1 bp | 60.1 bp |
| Short rate + PC1 | 38.6 bp | 37.8 bp | 35.2 bp |
| Short rate + PC1 + PC2 | 59.3 bp | 59.1 bp | 54.6 bp |

**Why does PC1 appear twice?** The first PCA describes daily changes.
Its first component explains 78.8% of their variation. For pricing, we
calculate PCA again on weekly yield levels so the factors and one-month
rate refer to the same Fridays.

**What should we call the data?** We use the one-month Treasury yield as a
stand-in for the short rate and sample it weekly. The FRED Treasury yields
approximate the zero-coupon yields in the handout. Changing the compounding
convention alone cannot turn a coupon bond into a zero-coupon bond.

**Why did adding PC2 make the fit worse?** Open **How do the risk prices
affect the fit?** in chapter 05 of the baseline. By default, we price only
the PC1 shock in both models with factors. Letting the model price every
shock barely changes the result for PC2. That rules out this restriction as
the main explanation for the gap in this sample.

Adding PC2 changes how we estimate the variables move together each week.
That first step fixes how strongly each bond reacts to the variables. A
constant risk price can shift the intercept at each maturity. It cannot
change those sensitivities. The handout model lets the price of risk vary
with the state, so it can change the sensitivities too.

**Does the best fit also give the best forecast?** In chapter 07, keep
**Short rate + PC1** in the baseline. For the 10-year yield, the 13-week
forecast had an error of 43.4 bp, compared with 47.9 bp for keeping today's
yield unchanged. For the 1-year yield, we got 105.3 bp against 60.9 bp.
We beat the simple forecast at three of the eight maturities.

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
Gabriele contributed the PCA and spread comparison, forecast and model checks,
the presentation colours and the question about pricing all shocks. The
forecast test fits the model on earlier data and checks it against later
observed yields.

## Optional FRED connection

Skip this section to present, change settings or rerun the models with the
included data. You only need a key to download newer observations.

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

# Weekly Vasicek dashboard

The default is now **FRED comparison**, which matches the shared dashboard's data conventions, plain or anchored OLS, sigma calculation and stability cap. See the [calculation comparison](../CALCULATION_COMPARISON.md). Choose **GSW zero-coupon** for the original setup described below.

This view is also embedded in the [course dashboard](../COURSE_DASHBOARD.md), under **Vasicek**. There, Estimation, Pricing, and Term premium come first, followed by Calculations and Saved runs. The standalone launcher below keeps its existing tab order.

The tabs follow this order: **Calculations → Estimation → Pricing → Term premium → Saved runs**. The three project stages sit between the worked examples and the saved experiments.

The dashboard uses dark green surfaces, sage for lambda, pale blue for observed yields, and amber for model yields and RMSE. Solid and dashed lines, markers, and labels distinguish the series as well as color. The same palette is used in saved charts.

From the repo folder:

```matlab
addpath('atelier/03-vasicek-model');
WeeklyVasicekDashboard;
```

You can also open `WeeklyVasicekDashboard.m` and press **Run**. It fits the first two steps and derives the term premium when it opens. After that, you can run either fitting step separately. The premium always comes from the current pricing fit.

## 1. Estimate rates

Choose **From week**, **To week**, and **Weekly observation**, then press **1. Estimate rates**.

- **Short rate:** the saved 1-month Treasury series, DGS1MO. One month is the rate's maturity; we observe it weekly. The saved data covers July 31, 2001 to November 6, 2026.
- **Friday end of period (class setting):** Friday's rate, or the last available value earlier in that week on holidays. This matches FRED's **Weekly, Ending Friday → End of Period** export.
- **Weekly averages (optional comparison):** the average of the available business-day rates in each week.

The professor confirmed the Friday end-of-period rule and 1-month maturity. We checked the FRED GUI export against our weekly series: all 1,319 overlapping observations match, including 41 holiday weeks. The default window is August 3, 2001 to November 6, 2026; the professor's exact window still needs confirming. This check does not reproduce the other groups' estimates by itself.

The date controls select Friday-labelled weekly observations. Weekly values are formed from the full set of available business days first, then the weekly sample is selected. Choosing a Friday as From week therefore includes the preceding business days in that first weekly average. The first source day can precede the selected week label. The first week of the saved series has four source days because DGS1MO starts on Tuesday, July 31, 2001.

Missing weeks are skipped, and a two-week gap is never treated as a one-week regression pair. The status line shows the actual fitted week labels; source dates and day counts are kept in the saved results.

The step 1 header renders the weekly Vasicek equation with mathematical subscripts and symbols. The fitted equation beneath it uses the current estimates; the sample count is shown separately below.

The main table uses readable units:

| Estimate | How to read it |
| --- | --- |
| Long-run rate, rbar | An annual rate shown as a percentage. It does not need multiplying by 52. |
| Gap closed each week, theta | The percentage of the gap toward rbar that closes in one weekly step, on average. |
| Weekly shock size, sigma | The standard deviation of the weekly error, in basis points. One basis point is 0.01 percentage point. |
| Half-life | How many years it takes for half the gap toward rbar to disappear in this model. |
| Sample average | The arithmetic mean of the selected weekly observations. It is shown separately from the fitted rbar. |
| Fitted next-week RMSE | The size of the fitted next-week rate errors, in basis points. Lower means a closer fit on the same sample. |

### Rate RMSE and rolling windows

In **Estimation → Sample fit → Rate RMSE**, the solid line shows RMSE over trailing windows of errors. Set **Error window (weeks)** to choose the length; it starts at 52 weeks. The dashed line is the whole sample's RMSE:

```text
error = actual next-week rate - fitted next-week rate
RMSE in bp = 10,000 × sqrt(mean(error²))
```

Only complete windows of consecutive weekly errors are shown. Short windows at the start and windows crossing a missing week stay blank. If the window is longer than the sample, the full-sample value stays visible and the app explains why there is no rolling curve. **Weekly errors** still shows the individual errors.

This is a rolling error summary of one fixed rate model. Changing the error window does not re-estimate rbar, theta or sigma, or change pricing. These are fits within the estimation sample; the coefficients used the whole selected sample, so this is not a test on unseen data. RMSE divides the squared-error sum by N; sigma divides by N - 2 to allow for the two fitted coefficients. They are slightly different measures.

**Pricing → Rolling lambda** is separate: it refits lambda in each trailing pricing window. Rate forecasts now have their own view below.

### Rolling rates and next-week forecasts

Open **Estimation → Rolling estimates & forecasts**. The three top charts show how the estimates change as you move through the sample. Dashed lines show the full-sample estimates used for pricing.

Choose what information each Friday should use.

- **Rolling** keeps the most recent W weekly observations. The default is 260 weeks, about five years. You can go down to 10 weeks.
- **Expanding** keeps the start date fixed and adds each new observation. Use this to see how extending the sample moves the estimates. The weeks control sets the minimum history before the first fit.
- **RMSE window** controls how many weekly forecast errors go into each point on the lower right chart. It starts at 52 weeks.

The model makes a forecast each Friday in four steps.

1. Fit `r_next = a + b * r_now` using consecutive weekly pairs through this Friday. A rolling window of W observations has W − 1 pairs. A missing week breaks a rolling window. Expanding fits skip pairs that cross a gap.
2. Calculate `theta = 1 - b`, `rbar = a / theta` and the weekly shock size σ. Each fit uses the same estimator, persistence limit and σ calculation as **Sample fit**. For N pairs, the FRED comparison uses the sample standard deviation of the residuals. In the original setup, plain OLS uses `sqrt(sum(errors.^2) / (N - 2))`, and anchored OLS uses N − 1 in the denominator.
3. Predict **next** Friday as `a + b * this_Friday_rate`. That next observation did not enter the fit.
4. Once its rate is available, record `error = observed - forecast` and include it in forecast RMSE.

The top charts show rbar, theta and sigma at the date each fit ends. Rbar is an annual rate in percent; theta is the gap closed per week in percent; sigma is the weekly shock size in basis points. The lower charts show forecasts beside observed rates, and trailing forecast RMSE. They use the date being predicted, one week after the fit ends. The final forecast may have no observed target in the saved data; it remains visible but is not scored.

The **last-rate rule** predicts that next week's rate equals this week's rate. Both RMSE values use exactly the same scored weeks. The summary reports RMSE across all those weeks; the line chart uses only complete trailing error windows. This is a historical one-week-ahead forecast check using the saved data copy, not a test with original real-time data vintages.

Orange points on **r̄** show when the model limited the fitted persistence. Read these estimates carefully. With plain OLS, dividing by a tiny θ can make r̄ jump. Orange points on **θ** mark fits whose final `b` is outside `(0, 1)`. Their long-run rate is blank, but their forecasts still count toward RMSE. Flat windows with no identifiable slope are skipped. The saved CSV records the raw slope, whether it was capped and the fit status.

Changing these controls leaves the main sample estimates, lambda, bond prices and term premiums unchanged. Pricing still uses the main sample's rate estimates; it is **not** a rolling forecast of the yield curve. **Pricing → Rolling lambda** remains a different calculation.

Saves include `rolling_rate_forecasts.csv` for the individual fits and forecasts, `rate_forecast_rmse.csv` for both error histories and `rolling-rate-forecasts.png` for the charts. **Saved runs** shows the window type and length, scored-week count and both forecast RMSE values.

New saved runs include the rate RMSE and window length in `summary.csv`, the full trailing series in `rate_rmse.csv`, and `rate-rmse.png`. Saved runs compares **Rate RMSE bp** separately from **Yield RMSE bp**. Older runs show **Not recorded** for rate RMSE.

The 1-month maturity, weekly observation rule, and full sample date range are three different settings. This exercise uses a weekly step, Delta = 1/52. Fitting a monthly regression or smoothing over one month changes the model being estimated.

Rbar comes from `a / (1 - b)` in the regression with an intercept. In a finite sample it can differ from the plain sample average. The calculation view shows both, and each save includes `sample_audit.csv` with the source, 1-month maturity, weekly rule, requested and actual dates, source-day counts, sample mean, and fitted estimates.

The smaller table keeps the exact equation values in decimals. Its annual conversions are reporting approximations: theta times 52 and sigma times the square root of 52. Pricing still uses the weekly values. See the [unit guide](WEEKLY_EXERCISE.md#annual-values-in-the-same-results-table).

The charts show the short-rate history, weekly changes against the starting rate, and regression errors. The fitted change line is `a - theta * r`. These are descriptions of the chosen sample, not forecasts checked against future data.

**Step 1 needs only DGS1MO.csv.** Missing or unusable pricing data does not prevent estimating or saving the rate model. Changing dates or sampling marks the old results as stale and blocks saving until you estimate again.

## 2. Fit pricing

Choose maturities and **Fit lambda to**, then press **2. Fit pricing**. The step 1 parameters stay fixed.

The left panel starts with **Rolling lambda** enabled and a **10-week** window. Beneath its estimates, the table gives one row per fitted yearly maturity: 1Y, 2Y, and so on, with GSW yield, model yield, RMSE and bias. The starting selection is 1Y through 10Y. Use **Change maturities** below the table to choose another set, then fit pricing again.

- **Pricing data:** saved GSW zero-coupon yields. The professor's exact GVT source remains unconfirmed.
- **Yield errors:** minimize squared yield differences; this is the dashboard default.
- **Price errors:** minimize squared differences in the prices implied by GSW yields. The older `WeeklyBondPricing.m` script still uses this objective.

Both stages use the same sampling rule. Weekly-average pricing averages GSW yields over the exact business days used for each short-rate average. A week is excluded from pricing if any selected yield is missing on any of those days. The app reports the number of matched and excluded weeks. Step 1 estimates do not change when pricing drops a week.

### Pricing estimator

The **Estimator** selector is at the top right of Pricing. It changes the lambda fit; the short-rate regression in Estimation stays OLS.

- **Plain OLS:** the default with yield errors. Every date-maturity observation has the same weight. It gives the existing results.
- **Weighted LS (provisional):** our assumption for the second option, not a method confirmed from the professor's slides. It gives less weight to maturities whose fitting errors vary more.

Section 4 of `factor_yields.pdf` and Tutorial 5's two-step estimation slide specify squared-yield-error minimization, but do not name a second estimator. We have therefore kept the original method as the default. WLS is an optional comparison, pending confirmation.

For WLS, first fit plain least squares. Compute the residual variance separately for each maturity, then refit lambda once using inverse-variance weights. The same weight applies to every observation of that maturity within the window. Weights are scaled to average one, with a variance floor of one millionth of the largest residual variance (and a numerical minimum) to avoid division by zero. With rolling enabled, both the preliminary fit and the weights use only that same trailing window. This is diagonal weighting; it does not model correlations between maturities or serial correlation. See [MATLAB's least-squares documentation](https://www.mathworks.com/help/matlab/ref/lscov.html) for the weighted objective.

With **Price errors**, the price formula is nonlinear in lambda. The selector therefore reads **Plain nonlinear LS** or **Weighted NLS**, rather than calling the price fit OLS. Weighting is then based on price residual variances.

All displayed yield RMSE values remain **unweighted**, so comparisons on the same dates retain the same meaning. The loss-versus-lambda graph shows the objective actually minimized, including weights when selected. The calculation view includes the weighted formula.

New saved runs record the actual estimator as OLS, WLS, NLS, or Weighted NLS. `pricing_maturity_weights.csv` contains the full-sample weights, and the `PricingWeight` column in `pricing_points.csv` records the weight applied to each priced observation, including rolling fits. Older runs show **Not recorded** for the estimator rather than inferring one from missing metadata.

The main Pricing view has three plots:

1. **Top left — Lambda over time:** rolling estimates over the chosen number of weeks when rolling is enabled. The dashed line is their arithmetic mean, excluding missing estimates. This mean is different from fitting a single lambda over the whole sample. With rolling off, the plot shows the single fitted lambda.
2. **Top right — Average yield curve:** GSW and model yields, averaged over the same priced weeks. You can switch to **One week** to inspect an individual curve.
3. **Bottom — 10-year yield:** GSW and model yields over time. Its RMSE is shown above the plot in basis points and percentage points. The maturity selector starts at 10Y; if 10Y is not among the fitted maturities, it uses an available maturity.

Extra diagnostics remain available through the small plot tabs:

- **Loss vs lambda:** how the chosen error measure changes with lambda. For yield fitting, the vertical scale is squared basis points. Price fitting uses squared price errors per $1 paid at maturity. With rolling enabled, choose a window end date to inspect that window's minimum, or choose the full-sample reference.
- **Average over sample / One week:** compare the average curves, or inspect a particular week. The date selector uses Friday week labels; source dates are saved separately.
- **Weekly yield errors:** the error each week, in basis points. Above zero means the model yield is too high. This sits behind Yield history rather than taking space from the three main plots.
- **Error table:** average yields, weekly RMSE, and bias. Bias is model minus reference. RMSE is the square root of the average squared weekly error.

**A close average curve does not mean the model fits each week closely.** Positive and negative errors can cancel in the averages. Read the weekly error chart and RMSE alongside the average curves.

The RMSE beside the bottom plot measures yield errors at the selected maturity over the displayed dates. It is separate from the next-week short-rate RMSE in Estimation and the all-maturity yield RMSE in the sidebar.

All pricing errors are measured on the fitted sample. GSW yields are fitted reference curves, not individual bond quotes. Changing only maturities or the objective leaves step 1 usable, clears the previous pricing display, and lets you save step 1 alone or fit pricing again. Saved `pricing.png` files show the three main plots, even if a diagnostic plot was selected when saving.

### Rolling lambda

**Rolling lambda** starts switched on with the requested **10-week** window. Choose **Window length (weeks)** and press **2. Fit pricing** to use another length. Untick it to fit one lambda over the full sample instead.

For a window ending this Friday, the app fits lambda using that week's data and the preceding weeks in the window. It then moves forward one week and fits again. It uses the selected maturities and the same yield-error or price-error objective throughout.

The minimum rolling-lambda window is **10 weeks**.

- Theta, rbar, and sigma stay fixed at the full chosen sample's step 1 estimates. Only lambda rolls.
- The window needs the specified number of consecutive matched weeks. No partial windows are fitted. A missing week breaks windows until enough consecutive weeks are available again.
- The first window-length-minus-one weeks have no rolling estimate. Those weeks and any broken windows are excluded from the pricing averages, errors, and curve selectors. Gaps stay visible in the charts.
- Each priced week uses its own fitted lambda in the whole bond recursion. That lambda is held constant across the bond's maturity; this does not forecast future changes in lambda.

These are **historical fits**, not a trading backtest. The window includes the endpoint week's yields, and step 1 uses the full chosen sample. A lower error therefore does not establish better future predictions. Rolling and single fits may also have different pricing dates; compare errors over a common period if you want to judge their relative fit fairly.

The numeric `model.lambda` and `lambda_fit.csv` retain the **full-sample reference**. The lambda actually used for each priced week is `model.AppliedLambda`, also saved with every pricing point. `model.Rolling` contains the complete rolling series, including missing estimates during warm-up and gaps.

## Follow the calculations

Open **Calculations**, then choose **Estimation**, **Pricing**, or **Term premium**. The equations are rendered directly in MATLAB. Beneath each one, the app substitutes values from the current fit and explains the result in plain language.

For estimation, choose an example week to follow the regression pair. The four blocks show the predicted rate and its error, theta from `1 - b`, rbar from `a / theta`, and sigma from the square root of the residual variance. The parameter estimates still use all the chosen sample's one-week pairs.

For pricing, choose a priced week and a fitted maturity. The four blocks show the lambda objective and pricing kernel, the weekly recursion, the final bond price, and its annual yield beside GSW. In rolling mode the numbers use that week's rolling lambda and show the exact window used to fit it.

Use **Recursion step (weeks)** to inspect an intermediate update of A and B. At step 1, both previous coefficients are zero. The price and yield blocks always use the final coefficients for the selected maturity; changing the inspected recursion step does not change that bond. Here `n` counts weeks to maturity, while the rolling-window length counts historical observations used to estimate lambda.

The arithmetic uses annual rate decimals: 0.01 means 1%. Percentage and basis-point equivalents appear beside the results. Changing the fit updates these worked examples too; they are not hard-coded demonstrations.

## 3. Extract the term premium

Open **Term premium** after fitting pricing. This step does not estimate another parameter or download data. It splits the yields from step 2, using the same dates, maturities, rate estimates, and applied lambdas.

Choose a **Premium definition**:

- **Exact (handout):** run the bond recursion with lambda set to zero, keeping theta, rbar, and sigma unchanged. Subtract that rate component from the fitted model yield. Keeping sigma means we retain uncertainty about future short rates.
- **Yield minus average expected rate:** average the model's expected short rates over the bond's life, then subtract that average from the model yield. This is the handout's simpler approximation.

The two premiums differ by the **convexity gap**: the average expected rate minus the exact rate component. The formulas and an explanation are in the [step 3 walkthrough](WEEKLY_TERM_PREMIUM.md).

Choose **One week** or **Sample average**, then a **Bond maturity**. The maturity selector controls the component table, history, and addition chart; the curves still show every fitted maturity.

- **Model yield and rate components:** compare the model yield with the exact rate component and average expected rate.
- **Term premium by maturity:** compare both premium definitions. The selected definition gets the thicker line.
- **Premium over time:** follow both premiums for the chosen maturity. A flat line with constant lambda is a model restriction, not evidence that actual premiums are constant. Rolling lambda gives a changing premium using that week's fitted lambda, with gaps retained.
- **Rate + premium + fit gap = GSW:** the addition chart shows the rate component, adds the selected premium to reach the model yield, and then adds the remaining gap to reach GSW. The bars use percentages; premium contributions add in percentage points.

The table shows rates in percent and premiums, convexity, and fit gaps in basis points. The fit gap is **GSW minus model**, the opposite sign to the pricing error chart in the Pricing tab.

**Do not call the whole GSW-minus-expected-rate difference a fitted term premium.** It also includes model misfit. Both definitions satisfy:

```text
model yield = selected rate component + selected premium
GSW yield   = selected rate component + selected premium + fit gap
```

The premium can be positive or negative. In particular, setting lambda to zero removes the exact premium; the approximate premium can remain negative because it also contains the convexity difference. These are model-based estimates, not directly observed premiums or verified future returns.

In **One week** view, press **Show this week's calculation**. The first tab opens the exact same week and maturity, showing the expected-rate average, zero-lambda recursion, extracted premiums, and the check against GSW. In Sample average view the button is disabled because the average is not an individual weekly observation.

Changing pricing inputs clears the old premium until pricing is refitted. Step 1 remains usable without GSW data, but no premium is displayed without a valid pricing fit.

## Save and compare experiments

Give the experiment a **Run name**, then press **Save run**. Each save creates a new folder under:

```text
results/generated/vasicek-dashboard/runs/
```

Earlier saves are kept, even if you reuse the same name. Hover over the saved-run status message to see its exact folder. Runs stay on this computer; generated results are ignored by Git.

Each folder contains:

- `summary.csv`: name, actual fitted dates, sampling, estimates, and pricing RMSE if fitted.
- `settings.csv`: requested dates, objective, and maturities.
- `parameters.csv`: weekly equation values and annual reporting conversions.
- `sample_audit.csv`: rate maturity, aggregation, available and selected dates, observation counts, sample average, and first-step estimates.
- `weekly_rates.csv`, `source_days.csv`, and `regression.csv`: the weekly values, every source day used, and the fitted regression.
- `inputs.csv`: input filenames and SHA-256 fingerprints, to identify the exact data copies.
- `model.mat`: the full result for inspection in MATLAB.
- `estimation.png`: the estimation tab.

A run with pricing also contains `fit_by_maturity.csv`, `pricing_points.csv`, `lambda_fit.csv`, and `pricing.png`. Pricing points include the reference and model yields, implied prices, errors, and applied lambda for every priced week and maturity. Rolling runs also save `rolling_lambda.csv` and `lambda-history.png`.

The same save includes the third part: `term_premium_summary.csv` (sample means), `term_premium_latest.csv` (last priced week), and `term_premium_history.csv` (every priced week and maturity). Summary rates use percent and premiums use basis points; history columns ending in `_decimal` use annual rate decimals. `term-premium.png` and `term_premium_view.csv` record the selected definition, view, week, and maturity. Older saved runs remain readable; they do not gain premium files retroactively.

The currently selected calculation example is saved as `calculation.png` and `calculation_example.mat` when it is available. Screenshots reflect the views selected when you save.

Open **Saved runs** to compare settings and estimates. Choose two runs to overlay their average reference and model curves. Each curve uses its own run's pricing dates and maturities; the comparison does not refit them on a common sample. The table includes the rate-estimation dates, sample size, objective, maturities, lambda mode, window length, and priced-week count. Scroll sideways for the later columns. The curve legend shows the actual pricing dates. Step 1-only runs and older saved runs remain usable in the table.

For a useful first comparison, save the default Friday fit, switch to weekly averages, run both steps again, and save a second named run. Hold dates, maturities, and the objective fixed to isolate the sampling change.

**Refresh runs** rereads the saved folders. The same runs are loaded when the dashboard is reopened. This first version uses the Mac's `shasum` command to fingerprint input files.

## Use the stages without the window

```matlab
settings = struct('StartDate', datetime(2001,7,31), ...
    'EndDate', datetime(2026,11,6), 'Sampling', 'Friday values', ...
    'Objective', 'Yield errors', 'Maturities', 1:10);
estimate = estimateWeeklyVasicek('data/raw', settings);
model = priceWeeklyVasicek('data/raw', estimate, settings);

% Optional: refit just lambda over trailing 260-week windows.
settings.RollingLambda = true;
settings.WindowWeeks = 260;
rollingModel = priceWeeklyVasicek('data/raw', estimate, settings);
```

`fitWeeklyVasicekDashboard(dataDir, settings)` remains a convenience call for both steps. The older course scripts remain available with their existing settings.

## Checks

```matlab
addpath('tests');
checkWeeklyVasicekDashboard;
checkWeeklyVasicekForecasts;
checkWeeklyVasicekRolling;
checkWeeklyVasicekPremiumDashboard;
checkWeeklyVasicekSample;
```

The checks compare the price fit with the existing script, recover known lambdas from generated yields, test missing pricing data and calendar gaps, and exercise the real controls. They check that a full-length rolling window reproduces the single fit under both objectives, and that changing future yields cannot affect an earlier lambda window. They also verify the formula arithmetic against the model's prices, displayed units, weekly errors, individual-week curves, separate saves, saved data, input fingerprints, and stale-input handling.

The premium checks compare each vector-lambda result with a direct bond recursion, verify both identities and the treatment of fit gaps, and exercise definitions, averaging, rolling updates, formula links, tab order, and exported data. The older `checkWeeklyTermPremium` also checks the rate component against an independent Gaussian mean-and-variance calculation and tests one-week bonds, zero lambda, and zero sigma.

The sample checks verify the 1-month source and full-week aggregation at the From boundary. They confirm that starting on July 31 or the first Friday selects the same weekly averages, that the fitted rbar is kept distinct from the sample mean, and that the default full-sample results are unchanged.

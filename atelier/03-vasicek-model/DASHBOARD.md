# Weekly Vasicek dashboard

One MATLAB window with **Estimation**, **Pricing**, and **Saved runs** tabs.

From the repo folder:

```matlab
addpath('atelier/03-vasicek-model');
WeeklyVasicekDashboard;
```

You can also open `WeeklyVasicekDashboard.m` and press **Run**. It fits both steps when it opens. After that, you can run either step separately.

## 1. Estimate rates

Choose **From**, **To**, and **Weekly observation**, then press **1. Estimate rates**.

- **Short rate:** the saved 1-month Treasury series, DGS1MO. One month is the rate's maturity; we observe it weekly. The saved data covers July 31, 2001 to November 6, 2026.
- **Friday values:** Friday's rate, or the last available value earlier in that week on holidays.
- **Weekly averages:** the average of the available business-day rates in each week.

The app keeps weeks whose Friday label is on or before To. The first week can have fewer source days if From falls within a week. Missing weeks are skipped, and a two-week gap is never treated as a one-week regression pair. The status line shows the actual fitted dates.

The main table uses readable units:

| Estimate | How to read it |
| --- | --- |
| Long-run rate, rbar | An annual rate shown as a percentage. It does not need multiplying by 52. |
| Gap closed each week, theta | The percentage of the gap toward rbar that closes in one weekly step, on average. |
| Weekly shock size, sigma | The standard deviation of the weekly error, in basis points. One basis point is 0.01 percentage point. |
| Half-life | How many years it takes for half the gap toward rbar to disappear in this model. |

The smaller table keeps the exact equation values in decimals. Its annual conversions are reporting approximations: theta times 52 and sigma times the square root of 52. Pricing still uses the weekly values. See the [unit guide](WEEKLY_EXERCISE.md#annual-values-in-the-same-results-table).

The charts show the short-rate history, weekly changes against the starting rate, and regression errors. The fitted change line is `a - theta * r`. These are descriptions of the chosen sample, not forecasts checked against future data.

**Step 1 needs only DGS1MO.csv.** Missing or unusable pricing data does not prevent estimating or saving the rate model. Changing dates or sampling marks the old results as stale and blocks saving until you estimate again.

## 2. Fit pricing

Choose maturities and **Fit lambda to**, then press **2. Fit pricing**. The step 1 parameters stay fixed.

- **Pricing data:** saved GSW zero-coupon yields. The professor's exact GVT source remains unconfirmed.
- **Yield errors:** minimize squared yield differences; this is the dashboard default.
- **Price errors:** minimize squared differences in the prices implied by GSW yields. The older `WeeklyBondPricing.m` script still uses this objective.

Both stages use the same sampling rule. Weekly-average pricing averages GSW yields over the exact business days used for each short-rate average. A week is excluded from pricing if any selected yield is missing on any of those days. The app reports the number of matched and excluded weeks. Step 1 estimates do not change when pricing drops a week.

The pricing views answer different questions:

- **Fit criterion:** how the chosen error measure changes with lambda. For yield fitting, the vertical scale is squared basis points. Price fitting uses squared price errors per $1 paid at maturity.
- **Average over sample / One week:** compare the average curves, or inspect a particular week. The date selector uses Friday week labels; source dates are saved separately.
- **Yield history:** reference and model yields for the selected maturity.
- **Model minus GSW:** the error each week, in basis points. Above zero means the model yield is too high.
- **Error table:** average yields, weekly RMSE, and bias. Bias is model minus reference. RMSE is the square root of the average squared weekly error.

**A close average curve does not mean the model fits each week closely.** Positive and negative errors can cancel in the averages. Read the weekly error chart and RMSE alongside the average curves.

All pricing errors are measured on the fitted sample. GSW yields are fitted reference curves, not individual bond quotes. Changing only maturities or the objective leaves step 1 usable, clears the previous pricing display, and lets you save step 1 alone or fit pricing again.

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
- `weekly_rates.csv`, `source_days.csv`, and `regression.csv`: the weekly values, every source day used, and the fitted regression.
- `inputs.csv`: input filenames and SHA-256 fingerprints, to identify the exact data copies.
- `model.mat`: the full result for inspection in MATLAB.
- `estimation.png`: the estimation tab.

A run with pricing also contains `fit_by_maturity.csv`, `pricing_points.csv`, `lambda_fit.csv`, and `pricing.png`. Pricing points include the reference and model yields, implied prices, and errors for every matched week and maturity. The screenshots reflect the views selected when you save.

Open **Saved runs** to compare settings and estimates. Choose two runs to overlay their average reference and model curves. Each curve uses its own run's dates and maturities; the comparison does not refit them on a common sample. The table includes dates, sample size, objective, and maturities so those differences are visible. Step 1-only runs can be compared in the table.

For a useful first comparison, save the default Friday fit, switch to weekly averages, run both steps again, and save a second named run. Hold dates, maturities, and the objective fixed to isolate the sampling change.

**Refresh runs** rereads the saved folders. The same runs are loaded when the dashboard is reopened. This first version uses the Mac's `shasum` command to fingerprint input files.

## Use the stages without the window

```matlab
settings = struct('StartDate', datetime(2001,7,31), ...
    'EndDate', datetime(2026,11,6), 'Sampling', 'Friday values', ...
    'Objective', 'Yield errors', 'Maturities', 1:10);
estimate = estimateWeeklyVasicek('data/raw', settings);
model = priceWeeklyVasicek('data/raw', estimate, settings);
```

`fitWeeklyVasicekDashboard(dataDir, settings)` remains a convenience call for both steps. The older course scripts remain available with their existing settings.

## Checks

```matlab
addpath('tests');
checkWeeklyVasicekDashboard;
```

The checks compare the price fit with the existing script, recover a known lambda from generated yields, test missing pricing data and missing weeks, and exercise the real controls. They also check displayed units, weekly errors, individual-week curves, separate saves, saved data, input fingerprints, and stale-input handling.

# Weekly Vasicek dashboard

One MATLAB window for the two steps, with **Estimation** and **Pricing** tabs.

From the repo folder:

```matlab
addpath('atelier/03-vasicek-model');
WeeklyVasicekDashboard;
```

You can also open `WeeklyVasicekDashboard.m` in MATLAB and press **Run**.

## Inputs shared by both tabs

- **Rates:** GSW zero-coupon yields, from the saved CSV. The professor's GVT source has not been identified, so it is not offered as if it were the same dataset.
- **Short rate:** the 1-month Treasury rate, DGS1MO. This is the rate's maturity; observations are weekly.
- **From / To:** the period to use. The saved short-rate data runs from July 31, 2001 to November 6, 2026. The app displays the actual fitted date range.
- **Weekly observation:** Friday values, using an earlier day in the same week on holidays, or weekly business-day averages.
- **Fit lambda to:** yield errors or price errors. The dashboard starts with **yield errors**, matching the professor's displayed objective. The older `WeeklyBondPricing.m` script still fits prices.

Change the inputs, then press **Fit model**. Both tabs use the new fit. Until you press the button, the status bar says the displayed results are from the old inputs and saving is disabled.

Changing to weekly averages also averages GSW yields over the same daily source observations. It does not pair a weekly-average short rate with a Friday yield. The reference prices are calculated from those averaged yields.

The app uses the saved files. It does not download new data or assume that the results match the professor's dataset.

## Estimation tab

The left side shows the fitted regression and the weekly/annual parameter table. The charts show:

1. The weekly short rate and estimated long-run rate.
2. This week's rate against next week's rate, with the fitted regression line.
3. The regression errors over time.

`rbar` is already an annual rate. The annual equivalents for theta, sigma, and lambda are reporting conversions, as explained in the [unit guide](WEEKLY_EXERCISE.md#annual-values-in-the-same-results-table). The calculations continue to use weekly parameters. The regression is fitted within the selected sample, not tested on future data.

## Pricing tab

Select maturities in the list, then press **Fit model** to use them in the lambda fit. Hold Ctrl/Cmd while clicking to choose several.

- **Fit criterion:** error plotted against candidate lambdas. The marked point is the fitted minimum. The vertical scale follows the chosen objective; a price MSE and a yield MSE are different quantities.
- **Average yield curve:** the reference and model yields averaged over matched weeks.
- **Error table:** average yields, RMSE, and bias for each maturity. Bias is model minus reference.
- **Historical chart:** choose a fitted maturity from its dropdown to compare model and reference yields over time. Changing this dropdown only changes the chart, not the fit.

Overall yield RMSE is shown in basis points even when price errors are used for fitting. These are fits to the estimation sample. Reference yields are GSW estimates, not individual bond quotes.

## Save results

**Save results** writes the parameter table, error table, settings, and a picture of each tab to:

```text
results/generated/vasicek-dashboard/
```

Saving again replaces those files. The original data and the older scripts' results are separate.

## Checks

```matlab
addpath('tests');
checkWeeklyVasicekDashboard;
```

The checks compare the default Friday/price fit with the existing script, test yield fitting, change the real input controls, select maturities, save both tabs, and check that invalid dates report an error without replacing the last valid fit.

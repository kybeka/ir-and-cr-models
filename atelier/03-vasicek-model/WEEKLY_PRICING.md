# Weekly Vasicek exercise: step 2

Step 1 estimated how the 1-month rate moves from week to week. Step 2 holds those estimates fixed, calculates bond prices, and fits the remaining parameter, `lambda`.

From the repo folder in MATLAB:

```matlab
run('atelier/03-vasicek-model/WeeklyBondPricing.m')
```

The script reruns step 1 automatically, so it never relies on an old results file. It then matches each weekly rate to GSW yields from the exact same source date. Friday holidays use the source date recorded in step 1.

## How equations (3)-(7) fit together

| Equation | What we do with it |
| --- | --- |
| (3) | Estimate `theta`, `rbar`, and `sigma` from the weekly rate regression in step 1. |
| (4) | Use the bond-pricing relationship: today's price equals the expected discounted price next week. This is a model condition, not another regression. |
| (5) | Specify the pricing kernel, which gives the discounting rule and includes `lambda`. Normal shocks and constant `lambda` are assumptions. |
| (6)-(7) | Use the resulting recursion to calculate bond prices, then fit `lambda` to reference prices. |

`lambda` cannot be recovered from the short-rate regression alone. It is estimated here using the yield curve as additional information.

Equations (4)-(5) are written explicitly in the pricing script's comments. The normal-shock expectation is worked out mathematically to obtain the recursion, so the main calculation does not generate random pricing kernels. The test also implements the pricing kernel as a function and numerically integrates equation (4) for a two-week bond, checking that it agrees with the recursion.

## Building the prices one week at a time

The document writes the log price as `A_n + B_n * r_t`. With `Delta = 1/52`, start at a bond paying next week:

```text
A_1 = 0
B_1 = -Delta

B_(n+1) = (1-theta) * B_n - Delta
A_(n+1) = A_n + theta*rbar*B_n + 0.5*sigma^2*B_n^2 - sigma*lambda*B_n

price = exp(A_n + B_n*r_t)
yield = -log(price) / (n*Delta)
```

The helper also stores `A_0 = B_0 = 0`, which represents a payment made immediately, priced at 1. In its MATLAB arrays, position `n+1` therefore holds maturity `n`.

`n` counts weeks **until maturity**. A 1-year bond needs 52 steps; a 10-year bond needs 520. Rates remain annualized decimals throughout. Use the weekly `theta` and `sigma` from step 1 without multiplying or dividing them by 52 again.

## What are the reference prices?

The saved GSW data gives estimated zero-coupon yields for 1 through 10 years. The script converts each yield into a price:

```text
reference price = exp(-yield * years to maturity)
```

All prices are per **$1 paid at maturity**, with no payments in between. A price of `0.63` means paying 63 cents now to receive $1 at maturity. These are prices implied by the GSW estimates, not quotes for individual traded bonds.

The 1-month rate remains a proxy for the model's short rate. Its investment-basis quote is divided by 100, as in step 1; this does not make it an exact one-week continuously compounded rate.

## How lambda is fitted

Keep `theta`, `rbar`, and `sigma` fixed. Try candidate values of `lambda`, calculate prices, and choose the value giving the smallest average squared difference from the reference prices across all matched weeks and all ten maturities. Every week-maturity pair has equal weight.

This follows the **price-error objective shown on the board**. Section 4 of the PDF gives a yield-error objective as an example. Fitting prices and fitting yields are different choices and can give different lambdas.

## Results with the saved data

The fit uses 1,319 weekly dates, August 3, 2001 through November 6, 2026.

- **lambda: approximately -0.068381**, using the weekly convention.
- Average squared price error falls from **0.006872** with `lambda = 0` to **0.001923** after fitting.
- Yield RMSE is about **37 basis points at 1 year**, **78 at 5 years**, and **100 at 10 years**.

For November 6, 2026, the 10-year price is about `0.6300` from the model versus `0.6141` from GSW. The corresponding yields are about **4.6205%** and **4.8758%**. The model price is too high on that date, so its yield is too low.

The average curves line up quite closely, but that does not mean the model matches every week's curve. Read the error table too. These are fits to the data used for estimation, not forecast tests on new data. A negative `lambda` is a fitted risk-pricing adjustment, not a negative interest rate or a forecast.

## Output files

Results are saved in `results/generated/vasicek-weekly-pricing/`:

- `pricing_parameters.csv`: the step 1 parameters, fitted lambda, and price errors before and after fitting.
- `parameter_units.csv`: weekly and annual reporting values side by side. The existing `pricing_parameters.csv` also includes these annual equivalents. See the [unit guide](WEEKLY_EXERCISE.md#annual-values-in-the-same-results-table) before comparing them with other estimates.
- `pricing_errors.csv`: price and yield errors for each maturity. Bias here is **model minus reference**; positive yield bias means the model yield is too high.
- `latest_curve.csv`: prices and yields for the last matched week.
- `pricing_history.csv`: every matched date and maturity, with both reference and model values. Yields in this file are annualized decimals.
- `pricing_curves.png`: average and last-date price and yield charts.

To check the recursion and the fit:

```matlab
addpath('tests');
checkWeeklyBondPricing;
```

The checks cover one-week discounting, a deterministic rate path, an independently calculated two-week Gaussian price, source-date alignment, consistent price/yield conversions, and the lambda fit from several starting values. They do not establish that this one-factor model is a good description of all historical yield curves.

Next: [step 3, term premiums](WEEKLY_TERM_PREMIUM.md), following section 2.2.2.

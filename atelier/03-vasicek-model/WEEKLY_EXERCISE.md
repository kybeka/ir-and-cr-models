# Weekly Vasicek exercise: step 1

For the current exercise, use **the 1-month Treasury rate, observed once a week**. These are two different choices:

- **1 month** is the maturity of the rate used as our short-rate estimate.
- **1 week** is the gap between observations, so `Delta = 1/52` year.
- The rate is still quoted per year. Divide a quoted 4% by 100 to get `0.04`; do not divide it by 52 as well.

Open [WeeklyVasicek.m](WeeklyVasicek.m) in MATLAB and click **Run**. From the repo folder you can also use:

```matlab
run('atelier/03-vasicek-model/WeeklyVasicek.m')
```

## What we estimate

Equation (3) in Antonio Mele's *Discrete Time Formulations of Yield Curve Models* (November 16, 2026) is:

```text
next rate - current rate = theta * (rbar - current rate) + sigma * epsilon
```

Rearranging gives a regression we can fit directly:

```text
next week's rate = a + b * this week's rate + residual

a = theta * rbar
b = 1 - theta

theta = 1 - b
rbar  = a / theta
```

The residual is the part the regression cannot explain. Its estimated variance is the sum of squared residuals divided by `number of pairs - 2`. The square root is `sigma`, the size of a one-week shock. The equation assumes the shocks are independent and normally distributed; fitting the regression does not prove those assumptions hold.

## Data and timing

The script uses [FRED's DGS1MO series](https://fred.stlouisfed.org/series/DGS1MO), which gives daily 1-month Treasury yields. It takes Friday's rate, or the latest earlier rate in the same week if Friday is a holiday. It does not turn monthly data into weekly data by filling in extra observations.

The download starts on July 31, 2001 and stops on November 6, 2026, matching the end of our saved GSW file for the later pricing exercise. There are 1,319 weekly observations from August 3, 2001 to November 6, 2026, giving 1,318 consecutive one-week pairs. The saved weekly table includes the actual source date, so holiday choices can be checked.

DGS1MO is quoted on an investment basis. Here it is used as a short-rate proxy, with the quoted percent divided by 100. This step does not convert it into an exact one-week, continuously compounded zero-coupon rate.

## Results with the included data

| Estimate | Value | Meaning |
| --- | ---: | --- |
| `a` | 0.00004622 | Regression intercept, in annualized rate decimals |
| `b` | 0.99749596 | How much of this week's rate carries into next week |
| `theta = 1-b` | 0.00250404 | Weekly speed of return towards the long-run rate |
| `rbar = a/theta` | 0.01845704 = **1.8457%** | Estimated long-run rate |
| `sigma` | 0.00135057 | Weekly shock size, about 0.1351 percentage points |
| `sigma²` | 0.0000018240 | Weekly residual variance |

The fitted equation is:

```text
r_next = 0.00004622 + 0.99749596 * r_current + residual
```

### Sigma versus sigma squared

We estimate **sigma**, the weekly standard deviation, as required by equation (3). The code first estimates the variance as `sigma2 = sum(residual.^2)/(nPairs-2)`, then takes `sigma = sqrt(sigma2)`. Both are saved so the calculation is easy to check.

Our `sigma = 0.00135057` means a weekly shock size of **0.1351 percentage points**, or **13.51 basis points**, in the annualized rate. If expressed as an annualized volatility using `sigma*sqrt(52)`, it is about **0.00974**. That is a different time scale: use `0.00135057`, not the annualized value, in this weekly recursion.

When comparing estimates with another group, first match the rate series, date range, weekly sampling rule, percent-versus-decimal units, and whether sigma is weekly or annualized. Changes to those choices can change the results. Standard errors printed by this regression also assume independent errors with constant variance.

### Annual values in the same results table

The existing `weekly_estimates.csv` now includes annual equivalents beside the weekly estimates. `parameter_units.csv` gives the short, side-by-side version displayed in MATLAB. Step 2 includes the same columns in `pricing_parameters.csv`, with lambda added to its `parameter_units.csv`.

| Parameter | Weekly model | Simple annual equivalent |
| --- | ---: | ---: |
| `rbar` | 0.018457 = 1.8457% | **1.8457%**, unchanged |
| `theta` | 0.002504 per week | **0.130210 per year**, using `theta/Delta` |
| `sigma` | 0.001351 per square-root week | **0.009739 per square-root year**, using `sigma/sqrt(Delta)` |
| `lambda` (step 2) | -0.068381 | **-0.493099**, using `lambda/sqrt(Delta)` for comparison only |

The weekly sigma describes a one-step shock, so its value is in annualized rate decimals for a weekly interval. The square-root wording above describes how we rescale that shock to a yearly time unit. The annualized sigma of `0.009739` is about **0.974 percentage points**, or **97.4 basis points**, per square-root year.

The rates `r_t`, fitted rates (`rhat`), and `rbar` were already annualized. Do not multiply these rate levels by 52. Theta is an adjustment speed, not an interest rate.

Two related conversions are also saved, with separate names:

- **Exact continuous-time equivalents:** `kappa_year_exact = -log(b)/Delta = 0.130374` and `sigma_year_OU = sigma*sqrt(2*kappa/(1-b²)) = 0.009751`. These reproduce the fitted weekly rate transition; they do not refit the pricing model.
- **A full one-year step:** `theta_one_year = 1-b^52 = 0.122233` is the fraction of a gap closed over 52 weeks. `sigma_one_year = 0.009149` is the conditional standard deviation of the rate 52 weeks ahead, allowing for mean reversion. These are different from annualized model coefficients.

The model still runs on the original weekly parameters. The annual columns are for reading and comparison; they are not fed into the weekly recursion.

The fitted model takes about 276.5 weeks, or 5.32 years, to remove half of a gap from `rbar`, on average. This is a sample estimate, not a forecast. The usual regression standard error for `theta` is about `0.002020`, which is large relative to the estimate. Be cautious about treating the estimated long-run rate as a precise number: it divides by a small estimated `theta`.

The charts compare actual and fitted rates and show the residuals. With this sample, the residual plot has large spikes and the normal-distribution plot bends sharply away from the line at both ends. There are more extreme errors than the normal assumption would suggest. The fitted values are one-step fits within the estimation sample, not a test of forecasts on new data.

## What comes later

Equations (4)-(5) introduce bond pricing and the market price of risk, `lambda`. They do not provide a separate regression that identifies `lambda` from the short-rate series alone. We have **not estimated lambda in step 1**. Continue with [step 2: weekly bond pricing](WEEKLY_PRICING.md), which fits it using bond prices and equations (6)-(7).

In those recursions, `n` counts **weeks remaining until maturity**, while `t` labels the observation week. A 10-year bond uses `n = 520` and `n * Delta = 10` years.

The old [VasicekCalibration.m](VasicekCalibration.m) is a different exercise: monthly observations of the 3-month bill rate, followed by continuous-time pricing. Its variable called `theta` is a pricing long-run rate. It is **not** the weekly `theta` estimated here. Its `sigma` and `lambda` also use different time units; do not copy them into the weekly equations.

## Saved results and checks

Files go into `results/generated/vasicek-weekly/`:

- `weekly_estimates.csv`: the fitted parameters.
- `parameter_units.csv`: weekly and annual values side by side, with conversion notes.
- `weekly_rates.csv`: the weekly rates and their source dates.
- `weekly_regression.csv`: each week's input, next week's rate, fitted rate, and residual.

To run the checks and save copies of the charts:

```matlab
addpath('tests');
checkWeeklyVasicek;
```

# Weekly Vasicek exercise: step 3

This follows section 2.2.2 of the handout. We use the fitted weekly model to split its yields into a rate component and a term premium, using both definitions given there.

For the interactive version, open the [dashboard](DASHBOARD.md) and choose **Term premium**. It uses your current pricing fit, supports single or rolling lambda, and links a selected observation to the worked calculations in the first tab. Named saves include the component tables and charts.

From the repo folder in MATLAB:

```matlab
run('atelier/03-vasicek-model/WeeklyTermPremium.m')
```

It reruns steps 1 and 2 first, then saves the new results in `results/generated/vasicek-weekly-term-premium/`.

## The simple version

First calculate the model's expected short rate in each future week. Average those rates over the bond's life, starting with today's known rate:

```text
E[r_(t+i)] = rbar + (r_t-rbar)*(1-theta)^i

average expected rate = rbar + (r_t-rbar)*(1-(1-theta)^n)/(n*theta)
approximate premium  = model yield - average expected rate
```

For a 10-year bond, this averages weeks 0 through 519. The inputs are annualized rates, so the result is also an annualized rate. Do not divide it by 52 again.

## The exact version in the handout

Keep the random rate movements but set `lambda = 0` in the pricing recursion. This removes the fitted risk-pricing adjustment. Call the resulting yield `q`:

```text
q = -log(E_P[exp(-Delta * sum of future short rates)]) / (n*Delta)
exact premium = model yield - q
```

Here `E_P` means an average under the rate model fitted in step 1. In the code, the same coefficient helper is run with `lambda = 0` to calculate `alpha` and `beta`, then `q = -(alpha_n + beta_n*r_t)/(n*Delta)`.

**q is not quite the average expected rate.** The rates are random, and we average discounted prices before taking the logarithm. That order matters. It makes `q` lower than the simple average when future rates are uncertain. The gap is called the **convexity adjustment**.

This gives two consistent ways to split the same model yield:

```text
model yield = q + exact premium
model yield = average expected rate + approximate premium

convexity adjustment = average expected rate - q
approximate premium = exact premium - convexity adjustment
```

## Results with our fitted model

The numbers in this section are from the standalone script's original **price-error fit**. The dashboard defaults to **yield errors**, so its fitted lambda and premiums differ. The dashboard always uses the fit selected in Pricing; it does not substitute the values in this table.

| Maturity | Exact premium | Approximate premium |
| --- | ---: | ---: |
| 1 year | 22.60 bp | 22.46 bp |
| 5 years | 97.51 bp | 95.02 bp |
| 10 years | 162.47 bp | 155.84 bp |

One basis point is 0.01 percentage points. The exact 10-year premium is therefore about **1.6247 percentage points**.

For the last matched date, November 6, 2026, the 10-year split is:

```text
model yield:          4.6205%
exact rate component: 2.9958%
exact premium:        1.6247 percentage points
```

The simple average expected rate is **3.0622%**, about **6.63 basis points** above the exact component. Its approximate premium is correspondingly smaller.

These are model estimates using the fitted parameters, not directly observed premiums or tested forecasts.

## Why is the premium constant over time?

With constant `lambda`, fixed parameters, and only one rate factor, the exact premium is:

```text
exact premium = sigma*lambda/(n*Delta) * sum(B_k), k=1,...,n-1
```

There is no `r_t` in this expression. The rate component and model yield move together as the short rate changes, leaving the same premium for a given maturity. The approximate version is also constant here because its convexity adjustment depends on maturity and fixed parameters, not today's rate.

That is a restriction of this model, not evidence that real-world premiums never change. The handout's later model with several factors and a changing price of risk allows more flexibility.

The dashboard's rolling option is a smaller extension: it changes lambda by week while keeping the step 1 rate estimates fixed. The same premium formula uses that week's lambda. It remains constant across the bond's future life within that week's calculation. This does not implement the later multi-factor model or forecast future lambda values.

## Keep the model's pricing error separate

The split adds up to the **model yield**. It need not add up to the GSW reference yield:

```text
GSW yield = q + exact premium + (GSW yield - model yield)
```

The last term is the fit error. At the last date, the 10-year GSW yield is about 25.53 basis points above the model yield. We do not add that error to the fitted term premium.

## Files and checks

- `term_premium_summary.csv`: averages across the sample; rates are in percent and premiums in basis points.
- `latest_decomposition.csv`: the last matched date, including the GSW-minus-model gap.
- `term_premium_history.csv`: every date and maturity; all rate and premium columns use annualized decimals.
- `term_premiums.png`: the rate components, both premiums, and their difference.

Run the checks with:

```matlab
addpath('tests');
checkWeeklyTermPremium;
```

They check both sums, the premium formula above, and the rate component against a separate calculation using the mean and variance of future rates. They also check one-week bonds, zero lambda, and zero rate uncertainty. Zero lambda makes the exact premium zero; the approximate premium can still be negative because it includes the convexity difference.

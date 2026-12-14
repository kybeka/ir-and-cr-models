# Ideas to try later

Personal exercises to return to after the current class work. The current-data rolling rate exercise is now available; the earlier historical sample remains an extension.

## Use a longer historical sample

Explore extending the interest-rate sample back to the 1950s, then compare the estimated `rbar`, `theta`, and `sigma` with the current results.

Our DGS1MO 1-month series starts in 2001. Going further back needs another source or a different short-rate proxy. If we change the maturity or join different series, explain the change rather than treating it as the same dataset. The saved GSW yield curve data starts in 1961, so the current pricing comparison cannot cover the 1950s either.

## Extend rolling windows to an earlier historical sample

The dashboard now shows rolling and expanding estimates of r̄, θ and σ and next-week forecasts on the saved one-month data from 2001 onwards. See **Estimation → Rolling estimates & forecasts** in the [dashboard guide](DASHBOARD.md#rolling-rates-and-next-week-forecasts).

The suggested earlier exercise runs through historical data up to the 2000s. It still needs an earlier short-rate source, the intended dates and a chosen window length. The existing rolling calculation can then be reused. It uses a fixed window, rather than an expanding window that keeps the start date fixed and adds observations.

Pricing still holds the main sample's rate parameters fixed. Refitting those rate parameters together with lambda and term premiums for each historical window remains a separate extension.

Watch for missing weeks, very small theta, and windows that do not give a stable mean-reverting estimate. Keep and report those cases instead of silently dropping them. This exercise is more involved because the data choices, window alignment, and unstable estimates all need handling.

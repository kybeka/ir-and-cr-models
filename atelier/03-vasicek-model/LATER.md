# Ideas to try later

Personal exercises to return to after the current class work. These are notes, not implemented features.

## Use a longer historical sample

Explore extending the interest-rate sample back to the 1950s, then compare the estimated `rbar`, `theta`, and `sigma` with the current results.

Our DGS1MO 1-month series starts in 2001. Going further back needs another source or a different short-rate proxy. If we change the maturity or join different series, explain the change rather than treating it as the same dataset. The saved GSW yield curve data starts in 1961, so the current pricing comparison cannot cover the 1950s either.

## Try rolling windows through the historical sample

The suggested exercise was a rolling window through the historical data, up to the 2000s. Confirm the intended start/end dates and window length before implementing it.

Choose a fixed window length, estimate the model, move the window forward, and repeat. Plot `rbar`, `theta`, and `sigma` against each window's end date to see how sensitive they are to the period used. Keep this separate from an expanding window, which keeps the start date fixed and adds observations over time.

Start with the rate regression from step 1. If useful, later repeat the lambda fit and term-premium calculation for each window where matching yield data is available.

Watch for missing weeks, very small theta, and windows that do not give a stable mean-reverting estimate. Keep and report those cases instead of silently dropping them. This exercise is more involved because the data choices, window alignment, and unstable estimates all need handling.

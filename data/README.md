# Data

All input files are in `raw/`. Keep their filenames and column names as they are: the scripts use them to find the right data.

## Optional FRED connection

The included files work offline. To download newer observations, copy `.env.example` to `.env.local` in the project folder and enter your key after `FRED_API_KEY=`. You can also set that environment variable before starting MATLAB. Git ignores the local file.

Choose **Refresh FRED** in the dashboard. The [FRED observations API](https://fred.stlouisfed.org/docs/api/fred/series_observations.html) supplies eleven daily Treasury series. MATLAB saves each download and its source details under `data/private/fred-snapshots/` and leaves `data/raw/` intact. To include newer dates, change the end date in **Sample & method**.

## Daily Treasury comparison data

[`raw/us_treasury_yields.csv`](raw/us_treasury_yields.csv) is the snapshot shared alongside the other group's dashboard, kept unchanged. It contains 6,735 dates from 3 January 2000 through 7 December 2026 and 11 FRED Treasury series from one month to 30 years. The one-month series starts on 31 July 2001. Its overlapping one-month observations match our saved `DGS1MO.csv`.

The dashboard's **FRED comparison** option uses this file without a download or API key. The [calculation guide](../atelier/CALCULATION_COMPARISON.md) explains sampling, quote conversion, PCA and covariance conventions. The longer yields are quoted par yields used as pricing proxies; GSW remains the zero-coupon alternative.

SHA-256:

```text
4bb581c7184eb20be0eee86a1bb66bafec629359999b196fbcf3e71a353752cf
```

## Files shared for the course

These six files are stored exactly as received. Their column names use FRED series codes. We do not know when they were downloaded, and have not compared them with the latest online data.

| File | Used for |
| --- | --- |
| `TB3MS.csv` | 3-month Treasury bill rate. Used in the yield curve chart, FRED PCA, and Vasicek model. |
| `GS2.csv` | 2-year Treasury yield. Used in the chart and FRED PCA. |
| `GS5.csv` | 5-year Treasury yield. Used in the chart and FRED PCA. |
| `GS10.csv` | 10-year Treasury yield. Used in the chart and FRED PCA. |
| `GS30.csv` | 30-year Treasury yield. Used in the chart. |
| `REAINTRATREARAT10Y.csv` | Extra data shared with the files. The current scripts do not use it. |

Any missing values have been left as they were.

## GSW data from the Federal Reserve

[`raw/feds200628.csv`](raw/feds200628.csv) was downloaded from the Federal Reserve on November 17, 2026. GSW refers to Gürkaynak, Sack, and Wright, whose research describes the yield curve estimates.

- [About the data](https://www.federalreserve.gov/data/nominal-yield-curve.htm)
- [Download the CSV](https://www.federalreserve.gov/data/yield-curve-tables/feds200628.csv)
- [Research paper](https://www.federalreserve.gov/econres/feds/the-us-treasury-yield-curve-1961-to-the-present.htm)

The file contains 17,063 daily rows, from June 14, 1961 to November 6, 2026. Columns `SVENY01` to `SVENY30` give estimated zero-coupon yields for 1 to 30 years, in percent. A zero-coupon bond pays at the end rather than making regular interest payments. These yields use continuous compounding, as the model formulas do.

The download is unchanged, including its notes, other columns, and `NA` markers for missing values. The scripts skip the notes at the top and read the yield columns.

The Fed may revise these research estimates. They are not an official statistical release, and this copy may differ from the one used in class. November 2026 is only a partial month.

### File check

SHA-256 is a file fingerprint: it lets you check that a copy is identical to this download.

```text
dfaad994aeaf232bcc3204aec4b30c0f0bbb4db410f8985d55c15390a73ff2bd
```

## 1-month rates for the weekly exercise

[`raw/DGS1MO.csv`](raw/DGS1MO.csv) was downloaded unchanged from FRED on November 30, 2026. It contains daily 1-month Treasury yields, quoted on an investment basis in percent, from July 31, 2001 through November 6, 2026. The end date matches the saved GSW file for later pricing work.

- [Series and source notes](https://fred.stlouisfed.org/series/DGS1MO)
- [Exact download](https://fred.stlouisfed.org/graph/fredgraph.csv?id=DGS1MO&cosd=2001-01-01&coed=2026-11-06)

The weekly script uses Friday's value, or the last earlier value in the same week on holidays. It keeps the source date. It uses the quoted rate divided by 100 as a short-rate proxy; no conversion to an exact one-week zero-coupon rate is made. This is a different input from the monthly 3-month bill file `TB3MS.csv`.

The confirmed class setting is **1-month maturity, Weekly, Ending Friday, End of Period**. The dashboard starts with this setting. Weekly business-day averages remain an optional comparison. Its From week and To week controls select Friday-labelled observations after weekly aggregation, so a Friday start does not discard the preceding business days from that week's average. Saved `sample_audit.csv` files record the maturity, frequency, aggregation, actual date range, source-day counts, sample mean, and fitted long-run rate separately.

SHA-256:

```text
ce1f9aa3ce5b81e97cfffc28491d783c93e524820ace597c07d9b72590ed9e8b
```

### FRED GUI cross-check

[`raw/DGS1MO_weekly_friday_eop.csv`](raw/DGS1MO_weekly_friday_eop.csv) is the unchanged CSV exported through FRED's graph controls on November 30, 2026:

1. Open [DGS1MO](https://fred.stlouisfed.org/series/DGS1MO) and select **Edit Graph**.
2. Set **Modify frequency → Weekly, Ending Friday**.
3. Set **Aggregation method → End of Period**. Keep units as **Percent**.
4. Close the editor, select **Max**, then **Download → CSV (data)**.

The export contains 1,321 weekly observations from August 3, 2001 to November 20, 2026. All 1,319 observations through November 6 match the script exactly, including 41 weeks with an earlier source day because Friday was a holiday. This file is a check on sampling; calculations still use the daily file so they can record the actual source day and match pricing data. The two newer export weeks do not extend the fitted sample beyond the saved GSW data.

The professor's exact From/To dates are still unconfirmed. Matching the frequency and maturity alone does not establish that we used the same sample as the other groups.

GUI export SHA-256:

```text
e83a9f513c1f240e28936e90404c3e2a99b00c67ef27134fff88d685cae91705
```

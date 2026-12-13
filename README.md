# Interest Rate and Credit Risk Models

Notes, MATLAB code, and data for the atelier part of the course at USI.

## Where to start

Start with the [course dashboard](atelier/COURSE_DASHBOARD.md). Its guided presentation covers PCA, weekly Vasicek, continuous-time theory, N-Factor estimation, term premiums and two historical event studies. Choose **Full workspace** for the detailed controls and diagnostics.

For a presentation without MATLAB, open [presentation/index.html](presentation/index.html) in a browser. It includes the saved calculations, charts and fonts and works offline. The [presentation walkthrough](atelier/PRESENTATION.md) explains the sequence and results.

The [handout version](presentation/state-dependent/index.html) adds diagonal state-dependent risk prices. The header links it to the original constant-price baseline. Both include forward rates, the exact individual-state decomposition, a past-only curve test and model diagnostics. See [the equation map](atelier/FACTOR_YIELDS.md) for coverage of `factor_yields.pdf`.

The dashboard starts with the [shared-code comparison setup](atelier/CALCULATION_COMPARISON.md): daily FRED data, plain or anchored OLS, and matching weekly pricing calculations. The original GSW inputs remain selectable.

```matlab
addpath('atelier');
CourseDashboard;
```

The [standalone Vasicek dashboard](atelier/03-vasicek-model/DASHBOARD.md) is still available: follow the formulas, estimate weekly rates, fit bond prices, extract the term premium, and save named runs to compare later.

**N-Factor exercise:** open **N-Factor → Estimation** and press **Estimate PCA + VAR**. Start with the 1-month rate and PC1, then add PC2 and PC3. In **Pricing**, choose which lambdas to estimate; PC1's level risk is selected by default. The [dashboard guide](atelier/COURSE_DASHBOARD.md#n-factor-estimate-pca-and-var) explains the steps.

**Weekly Vasicek exercise:** [estimate the short rate](atelier/03-vasicek-model/WEEKLY_EXERCISE.md), using the 1-month Treasury rate. Start here to estimate `theta` and `rbar` from equation (3).

Then continue with [step 2: weekly bond prices and lambda](atelier/03-vasicek-model/WEEKLY_PRICING.md).

[Step 3: term premiums](atelier/03-vasicek-model/WEEKLY_TERM_PREMIUM.md) splits the fitted yield using both definitions in section 2.2.2.

[Ideas for later](atelier/03-vasicek-model/LATER.md): a sample reaching back to the 1950s and rolling-window estimates through the historical data.

Open the [atelier guide](atelier/README.md), pick a topic, and run its MATLAB script. The data is already included.

Use the [step-by-step walkthrough](atelier/WALKTHROUGH.md) alongside the scripts to understand the charts and results.

| Topic | What it does |
| --- | --- |
| [1. Yield curves](atelier/01-yield-curves/InteractiveYieldCurve.m) | Shows how US Treasury yields changed over time. You can play the chart and save a video. |
| [2. PCA](atelier/02-principal-component-analysis/YieldCurvePCA.m) | Finds the main patterns in how the yield curve moves. |
| [3. Weekly Vasicek](atelier/03-vasicek-model/WeeklyVasicekDashboard.m) | Estimates weekly rates, fits bond pricing, and extracts the term premium. |
| [4. N-Factor](atelier/COURSE_DASHBOARD.md#n-factor-estimate-pca-and-var) | Fits the PCA-based VAR and selected risk prices, then shows term premiums and volatility by maturity. |

## What is in each folder?

- `atelier/`: the course dashboard, standalone scripts, and [how to use them](atelier/README.md).
- `materials/tutorials/`: tutorial PDFs [1](materials/tutorials/tutorial-01.pdf), [2](materials/tutorials/tutorial-02.pdf), [3](materials/tutorials/tutorial-03.pdf), and [4](materials/tutorials/tutorial-04.pdf).
- `data/raw/`: the original CSV files. See [where the data came from](data/README.md).
- `results/provided/pca/`: [PCA results shared separately](results/provided/pca/README.md).
- `results/generated/`: results saved when you run the scripts. These stay on your computer.
- `tests/`: [checks that the scripts work](tests/README.md).

The scripts passed checks in MATLAB R2026a. The last month of GSW data is incomplete, and the shared PCA results use different settings from the script defaults. The guides explain both.

Keep the original data and course materials unchanged. Follow the course rules on collaboration, sources, and AI use.
## Presentation work

The [presentation plan](atelier/PRESENTATION.md) tracks the shared comparison,
continuous-time theory view, event study and simplified presentation interface.
`buildCourseComparison` compares all models on the same source days and maturities;
`saveCourseComparison` keeps the numerical results and input fingerprints together.

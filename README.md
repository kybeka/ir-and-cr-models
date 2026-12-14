# Interest Rate and Credit Risk Models

Notes, MATLAB code, and data for the atelier part of the course at USI.

## Where to start

**No FRED API key is needed.** Clone the repo or [download the ZIP](https://github.com/kybeka/ir-and-cr-models/archive/refs/heads/main.zip) and extract the whole folder. Both the browser presentation and MATLAB use the same class sample of 1,319 weeks through 6 November 2026.

**Browser** — Double-click `presentation/index.html` in the downloaded folder. The charts, fonts and saved results work offline. Open `output/Atelier-visual-guide.html` alongside it for annotated screenshots, or use the [speaker notes](output/pdf/Atelier-speaker-notes.pdf) and [printable guide](output/pdf/Atelier-visual-guide.pdf).

**MATLAB** — Set **Current Folder** to the project folder containing `atelier/` and `data/`. Run these two lines in the Command Window.

```matlab
addpath('atelier');
CourseDashboard;
```

The [course dashboard](atelier/COURSE_DASHBOARD.md) reads the [included CSV files](data/raw/). You can change the dates, switch methods and rerun the models offline. Only [**Refresh FRED**](atelier/PRESENTATION.md#optional-fred-connection) needs a personal key to download new data.

The [presentation walkthrough](atelier/PRESENTATION.md) follows Treasury yields from PCA and weekly Vasicek through bond pricing and term premiums. It ends with a 13-week forecast test and model checks. Choose **Full workspace** for detailed controls and diagnostics.

The [handout version](presentation/state-dependent/index.html) adds diagonal state-dependent risk prices. The header links it to the original constant-price baseline. Both include forward rates, the exact individual-state decomposition, a past-only curve test and model diagnostics. See [the equation map](atelier/FACTOR_YIELDS.md) for coverage of `factor_yields.pdf`.

The [shared-code comparison setup](atelier/CALCULATION_COMPARISON.md) uses daily FRED data, plain or anchored OLS, and matching weekly pricing calculations. The original GSW inputs remain selectable.

The [standalone Vasicek dashboard](atelier/03-vasicek-model/DASHBOARD.md) is still available: follow the formulas, estimate weekly rates, fit bond prices, extract the term premium, and save named runs to compare later.

**N-Factor exercise:** open **N-Factor → Estimation** and press **Estimate PCA + VAR**. Start with the 1-month rate and PC1, then add PC2 and PC3. In **Pricing**, choose which lambdas to estimate; PC1's level risk is selected by default. The [dashboard guide](atelier/COURSE_DASHBOARD.md#n-factor-estimate-pca-and-var) explains the steps.

**Weekly Vasicek exercise:** [estimate the short rate](atelier/03-vasicek-model/WEEKLY_EXERCISE.md), using the 1-month Treasury rate. Start here to estimate `theta` and `rbar` from equation (3).

Then continue with [step 2: weekly bond prices and lambda](atelier/03-vasicek-model/WEEKLY_PRICING.md).

[Step 3: term premiums](atelier/03-vasicek-model/WEEKLY_TERM_PREMIUM.md) splits the fitted yield using both definitions in section 2.2.2.

[Ideas for later](atelier/03-vasicek-model/LATER.md): a sample reaching back to the 1950s and rolling-window estimates through the historical data.

Open the [atelier guide](atelier/README.md), pick a topic, and run its MATLAB script. The data is already included.

Use the [step-by-step walkthrough](atelier/WALKTHROUGH.md) alongside the scripts to understand the charts and results.

## Project steps and where to find them

| Step | What to show | Presentation |
| --- | --- | --- |
| 1.1 [PCA](atelier/02-principal-component-analysis/) | How much of the movement in yields can three components explain? | 02 |
| 1.2 [PCA factors](atelier/COURSE_DASHBOARD.md#pca) | Follow level, slope and curvature over time and compare them with simple yield averages and spreads. | 02 |
| 2. [Vasicek](atelier/03-vasicek-model/WeeklyVasicekDashboard.m) | Estimate the weekly rate, price bonds and split the yield into a rate component and a term premium. | 03, 04, 06 |
| 3. [Vasicek plus one factor](atelier/04-n-factor-model/) | Choose **Short rate + PC1** in N-Factor. Does adding the level of the curve improve the fit? | 05, 06 |

For an extension, add PC2 and compare the pricing errors. Chapter 07 tests predictions on later dates. Chapter 08 checks whether the model reproduces the movements we see in the data.

The standalone [yield curve animation](atelier/01-yield-curves/InteractiveYieldCurve.m) lets you play the history of US Treasury yields and save a video.

## What is in each folder?

- `atelier/`: the course dashboard, standalone scripts, and [how to use them](atelier/README.md).
- `materials/tutorials/`: tutorial PDFs [1](materials/tutorials/tutorial-01.pdf), [2](materials/tutorials/tutorial-02.pdf), [3](materials/tutorials/tutorial-03.pdf), and [4](materials/tutorials/tutorial-04.pdf).
- `data/raw/`: the original CSV files. See [where the data came from](data/README.md).
- `results/provided/pca/`: [PCA results shared separately](results/provided/pca/README.md).
- `results/generated/`: results saved when you run the scripts. These stay on your computer.
- `tests/`: [checks that the scripts work](tests/README.md).

The scripts passed checks in MATLAB R2026a. The last month of GSW data is incomplete, and the shared PCA results use different settings from the script defaults. The guides explain both.

Keep the original data and course materials unchanged. Follow the course rules on collaboration, sources, and AI use.

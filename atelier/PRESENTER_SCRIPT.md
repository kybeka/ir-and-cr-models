# Explaining the Treasury yield curve

## Two windows, twenty minutes

### BEFORE | 1   Open the browser presentation first

- **Open** In your copy of the project, open the **presentation** folder. Double-click **index.html**. Keep the **state-dependent** subfolder alongside it for the comparison link.
- **Check** Click **01 The question**. Look for **Baseline**, **6 Nov 2026**, **1,319 weeks** and **38.6 bp** in the middle row. The separate December sample gives different results.
- **Show** Start here. Use **Light view** if the projector is dim. The numbered screenshots in **output/Atelier-visual-guide.html** are your private notes. Share only the dashboard.

### BEFORE | 2   Get MATLAB ready in the background

- **Launch** In MATLAB, set **Current Folder** to the project folder containing **atelier** and **data**. Paste these two lines into the **Command Window** and press **Return**. Allow a minute or two for startup.

```matlab
addpath('atelier');
CourseDashboard;
```

- **Prepare** Maximise **Interest Rate and Credit Risk Models**. Leave its top-right dropdown on **Presentation**. Press **Command + Tab** to bring the browser back to **01 The question**. Stay in the browser for the first ten minutes.

### ROUTE | 3   Follow the clock

- **00–10** Browser, pages 2–4. Show the saved settings. Move only the risk-price slider in the theory example. Use the numbered menu to change chapters.
- **10–20** MATLAB, pages 5–7. Reproduce the key results. Read the action labels silently and say the quoted bullets in your own words. Page 8 is a rescue guide.
- **15 min** Skip the six sections marked **Extra**. Switch to MATLAB at **07:45**. After the average yield split, jump to the closing lines. This saves exactly five minutes.

> Both versions work offline with the included data. Only Refresh FRED needs a personal key. Page 8 explains the optional local preview.

## Can one rate explain the curve?

### 00:00–00:45 | 01 · The question

- **Show** Start on **01 The question**. Trace the dashed **Observed curve** from the three-month point on the left to ten years on the right.
- **Say** “If I tell you what the US Treasury pays for one month, how much does that tell you about what it pays for ten years? We wanted to see how far the short rate gets us and what we gain by adding information from the rest of the curve.”
- **Point** Show the **All maturities** column. Read **60.1, 38.6 and 59.3 bp**.
- **Say** “The curves look close on average. We use root mean squared error, or RMSE, to measure how far we miss week by week. Lower is better. A hundred basis points are one percentage point.”

### 00:45–01:15 | 01 · Sample & method

- **Click** Click **Sample & method** at the top right. Show **FRED**, the dates, **Plain OLS**, **Level shock only** and **Constant**. Click the button again to close.
- **Say** “We compare eight maturities on the same 1,319 Fridays. The one-month yield stands in for the short rate. We start with a constant price of risk. Later we’ll change just that assumption.”

### 01:15–02:30 | 02 · PCA · factors

- **Click** Click **02 PCA · factors**. On **What each factor looks like**, trace the level, slope and curvature lines as you name them.
- **Say** “Principal component analysis finds patterns in how yields move together. When most yields rise together, we call that a shift in the level, PC1. If short yields rise and long yields fall, the curve flattens. That’s the slope, PC2. A change concentrated in the middle is curvature, PC3.”
- **Point** Point to **78.8%** and **96.2%** at the top. Pause briefly.
- **Say** “Level alone explains about 79% of the variation in daily yield changes. All three explain 96%. For pricing we calculate PCA again on weekly yield levels, so the factors line up with our Friday short rate.”

### 02:30–03:30 | 03 · Vasicek · weekly fit

- **Click** Click **03 Vasicek · weekly fit → Sample fit**. Follow the solid rate line above and below the dashed long-run level.
- **Say** “Let’s first use the short rate alone. Above the dashed line, the model expects it to drift down. Below it, the model expects it to drift up. Unexpected news can push it either way.”
- **Point** Point to **1.84%** and **5.3 years**.
- **Say** “Our estimate of the long-run level is 1.84%. The pull is slow. On average it takes more than five years to close half the gap. We’ll see how sensitive that estimate is when we open MATLAB.”

> PC1 describes a common movement. Its 78.8% share of daily variation is a different measure from the yield errors in the opening table.

## What does the extra factor buy us?

### 03:30–04:15 | 04 · Vasicek · theory

- **Click** Open **04 Vasicek · theory**. Click **Restore lecture example**. Show **5.10%** at bottom right. Drag the fourth slider, **λ**, from **−0.015** to **0.000**.
- **Say** “In the lecture example, what happens if we take away the price of risk? The long-maturity yield falls to 4.88%. The physical long-run rate stays at 6%. The uncertainty is still there.”
- **Reset** Click **Restore lecture example**. Check **5.10%** returns. The slider uses continuous-time units. Leave the other sliders unchanged.

### 04:15–04:45 | 05 · N-Factor · VAR

- **Click** Click **05 N-Factor · VAR**. Set **Model → Short rate + PC1** and **History maturity → 10Y**. Show **Yield RMSE → 38.6 bp**.
- **Say** “We now follow two numbers, the one-month rate and the general level of the curve. We let both of today’s values help explain both of next week’s values.”

### 04:45–05:30 | 05 · Add the slope | EXTRA

- **Click** Change **Model** to **Short rate + PC1 + PC2**. Pause on **59.3 bp**. Return to **Short rate + PC1** and check **38.6 bp** before leaving.
- **Say** “With just the short rate our error was about 60 basis points. Adding the level cut that to 39. Adding the slope brought it back up to 59. Adding another factor changes how we estimate the whole system, so a better fit isn’t guaranteed.”

### 05:30–06:45 | 06 · Term premium

- **Click** Click **06 Term premium**. Check **Baseline**, **Short rate + PC1** and **Focus maturity → 10Y**. Point to the three numbers across the top.
- **Say** “Suppose I buy a ten-year bond instead of repeatedly investing for short periods. How much of that ten-year yield comes from the path of interest rates, and how much comes from compensation for risk?”
- **Point** Point to the gap between the two solid lines on the left chart.
- **Say** “We price the same bond twice. The average model yield is **3.29%**. When we set the price of risk to zero, we get **1.74%**. Rates are still uncertain. We’ve removed what investors are paid for that uncertainty.”
- **Say** “The difference is **1.55 percentage points**, or **155 basis points**. That’s our estimate of the term premium. It comes from comparing two model calculations.”

> Keep Short rate + PC1 and 10Y selected. The history chart focuses on one maturity. The 38.6 bp pricing error covers all eight maturities.

## Can we predict a later curve?

### 06:45–08:00 | 07 · Curve forecast

- **Click** Click **07 Curve forecast**. Choose **Short rate + PC1**, **Last completed test prediction** and **10Y**. Show the training date and the left chart.
- **Say** “Until now we’ve judged the models on yields they’ve already seen. This time we estimated the model using data through 15 October 2021. We froze those estimates, gave it the curve available on each test Friday, and asked for the curve thirteen weeks later.”
- **Point** Show the start, prediction and actual outcome on the right end of the left chart.
- **Say** “For example, on 7 August 2026 the model expected the ten-year yield to fall. By 6 November it had risen. That’s one miss. The score above summarises all the test dates.”
- **Say** “An easy prediction would be to keep today’s yield unchanged. At ten years, that gives an error of **47.9 bp**. Our model gets **43.4 bp**. It beats that simple rule at just **three of eight maturities**.”

### 08:00–08:45 | Test the conclusion | EXTRA

- **Click** Change **Maturity → 1Y**. Show **105.3 bp** versus **60.9 bp**. Put it back to **10Y** and check **43.4 bp**. Click **Handout model** at the top.
- **Say** “At one year the simple rule wins easily. Now let’s return to ten years and allow the price of risk to change with the level. The error rises to **73.2 bp**. This version doesn’t beat an unchanged yield at any of the eight maturities.”
- **Reset** Click **Constant baseline**. Check the header says **Baseline**.

### 08:45–09:30 | 08 · Model checks | EXTRA

- **Click** Click **08 Model checks**. Scroll past the two volatility plots to the first table row. Point to **3M and 10Y**.
- **Say** “A single shock drives every maturity in Vasicek. It gives a correlation of 1 for short and long yield changes. In our data it’s only **0.21**. Adding the level brings us to **0.36**, and adding the slope gets us to **0.26**. That third variable helps here, even though it made the overall yield fit worse.”

### 09:30–10:00 | Hand over to MATLAB

- **Click** Return to **01 The question**. Point to **60.1** and **38.6**. Leave this page open.
- **Say** “Let’s use the same Fridays and change one assumption. Does the fit improve if the price of risk can move with the level of rates?”
- **Switch** Hold **Command**, tap **Tab** until MATLAB is selected, then release. Choose the course dashboard window if the editor is in front.

> If the audience still sees the browser, switch the shared window to MATLAB. Leave the browser available as your fallback.

## Change the rule, then fit Vasicek

### 10:00–11:15 | Test the risk-price rule in MATLAB

- **Click** Leave **Presentation** selected. Open **Sample & method**. Change only **Risk-price model → State dependent**. Leave **Level shock only** selected and rolling off. Click **Estimate & price**. Wait for **Results updated**, then close the panel.
- **Say** “The slider changed a number. Here we change the rule. The price of a level shock can now depend on the level itself. The historical error falls from 38.6 to 35.2 basis points.”
- **Reset** Reopen **Sample & method**. Choose **Constant → Estimate & price**. Close the panel after the update. Check **38.6 bp** returns.

### 11:15–12:00 | 1   Estimate the short rate

- **Click** In MATLAB, open **Presentation** at the top right and choose **Full workspace**. The PCA tab opens. Click **Vasicek → Estimation → Sample fit**.
- **Check** Keep **FRED comparison**, **1 month | DGS1MO**, the same dates, **Friday end of period**, **Yield errors** and **Plain OLS**.
- **Run** Click **1. Estimate rates**. Wait for **Step 1 ready**.
- **Say** “One month is the maturity. One week is our time step. We have 1,318 consecutive pairs of Fridays.”
- **Point** Read the left table. **1.84%** is r bar, **0.250%** is the gap closed per week and **13.47 bp** is sigma.
- **Say** “One point above the long-run level, the expected fall is just a quarter of a basis point next week. A typical shock is thirteen and a half.”

### 12:00–13:15 | 2   Check how stable the estimates are | EXTRA

- **Click** Beside **Sample fit**, click **Rolling estimates & forecasts**. Leave **Rolling**, **Window (weeks) = 260** and **RMSE window (weeks) = 52**. Point to the top-left plot.
- **Say** “Using only the last five years gives **4.89%**, compared with **1.84%** for the whole sample. Which years we include matters.”
- **Click** Switch the left dropdown to **Expanding**. Keep **Minimum weeks** at 260. Show **1.843%** above the left plot.
- **Say** “We keep the start date fixed and add each Friday. By the end we recover our original estimate.”
- **Reset** Return to **Rolling**, then **Sample fit**.

### 13:15–14:15 | 3   Fit the price of risk

- **Click** Open **Pricing**. At the upper left **untick Rolling lambda**. Leave **Plain OLS** at the upper right. Keep all eight maturities selected. Click **2. Fit pricing**.
- **Check** Below the button, look for **lambda = −0.062438** and **Yield RMSE 60.1 bp**. Click **Loss vs lambda** above the middle plot. Point to the bottom of the curve.
- **Say** “We keep the rate estimates fixed and try different prices of risk. At the bottom of the curve, the resulting yields are closest to the data. That gives us the **60.1** we saw at the start. The **87.3** below is just the ten-year error.”

> The rolling rate estimates and Rolling lambda are separate controls. If the pricing summary says “Rolling lambda”, untick it and click 2. Fit pricing again.

## Add the level and price its risk

### 14:15–15:30 | 4   Estimate a two-variable model

- **Click** In the top row, select **N-Factor → Estimation**. The left panel starts with **1. Estimate the factor dynamics**. Scroll inside that panel if you can’t see the purple button.
- **Check** Choose **FRED daily · comparison** and **Weekly Friday**. Keep **03-Aug-2001** to **06-Nov-2026**. Set **Principal components** to **1** and leave **Plain OLS**. Tick **Include 1-month short rate (DGS1MO)**. Leave the cap at **0.999** and the display on **Applied fit**. Skip **Use PCA tab settings**.
- **Run** Click **Estimate PCA + VAR**. Wait for **2 states, 1318 lag pairs** and **Stable**. Click **Coefficients** in the right panel. Point to the two rows of B.
- **Say** “We chose one principal component. Because we also included the short rate, we have two variables. Each row describes how one of them responds to both values from the week before.”
- **Click** Click **Eigenvalues** beside **Coefficients**. Point to **0 roots changed** and the two points near the right edge of the circle.
- **Say** “Both eigenvalues are inside the circle. The largest is about 0.998, just below one. The model is stable, but shocks fade slowly. The cap didn’t change either estimate.”

### 15:30–16:30 | 5   Fit the constant price

- **Click** Open **Pricing** under **N-Factor**. Select **Constant risk prices** in the upper-left dropdown. Leave **Rolling lambda calibration** off.
- **Check** Under **Estimate**, leave **λ1 · Short rate (1M)** unticked with its fixed value at **0**. Tick **λ2 · PC1 (level)**. Leave all eight maturities highlighted.
- **Run** Click **Fit risk prices** below the maturity list. Wait for **38.578 bp** in the status line at the top. The bottom plot has a separate 10-year error.
- **Say** “We still use the short rate to describe the economy. We’re only fixing the price of its shock at zero. We estimate the price of the level shock. The error falls from 60.1 to **38.6 basis points**.”

### 16:30–17:30 | 6   Fit the handout version

- **Click** Change the upper-left dropdown to **State dependent (diagonal Lambda)**. Keep the two tick boxes as above. In the new **Estimate slope** column, tick only **PC1 (level)**. Leave **Rolling lambda0 intercepts** off.
- **Run** Scroll down the left panel if needed. Click **Fit risk prices** again. Wait for **35.229 bp**. Stay on this fit for the next page.
- **Say** “Now the price of a level shock can depend on the level itself. The weekly dynamics stay the same. Our historical error falls to **35.2 basis points**. But when we forecast the ten-year yield thirteen weeks ahead, the error rises from **43.4 to 73.2**.”

> A blank plot after a setting changes means MATLAB is waiting for a new fit. Click Fit risk prices. If the button is disabled, run Estimate PCA + VAR first.

## Show where the yield comes from

### 17:30–18:15 | 7   Check the sample average

- **Click** Stay under **N-Factor**. With **35.229 bp** as the last fit, click **Term premium → Yield split**. Find the **10** row at the bottom of the maturity table.
- **Point** Read across the row. The average fitted yield is **3.24%**, the rate component is **1.74%** and the term premium is **149.9 bp**.
- **Say** “In the browser, we saw a premium of 155 basis points with a constant price of risk. Here we’ve just allowed it to vary with the level. The average is now about 150. The rate component stayed the same because we kept the first step fixed.”
- **Say** “For this calculation the program sets both parts of the price of risk to zero, the fixed part and the part that depends on today’s level. Then it subtracts the resulting yield from the fitted yield.”

### 18:15–19:00 | 8   Pick a single Friday | EXTRA

- **Click** In the lower section click **By factor · handout 3.3**. The right dropdown should say **10-year maturity**. On the left change **Sample average** to the last date, **06-Nov-2026**. Scroll to the bottom of the list to find it.
- **Point** Use the **Total** row. The table is in basis points. The chart title is in percent.
- **Say** “For this one Friday, the rate component is about **3.49%** and the premium is **1.08 percentage points**. Together they give a **4.57%** model yield. The premium is about **108 basis points** that day, compared with about 150 on average.”
- **Reset** Put the left dropdown back on **Sample average**. Leave the model fitted.

### 19:00–19:45 | 9   Show volatility by maturity | EXTRA

- **Click** Click **Volatility**, the last tab next to **Term premium**. Trace the curve from the shortest maturity to ten years.
- **Say** “This shows the size of an unexpected weekly move at each maturity. Here it’s about **11 basis points** at three months and **six** at ten years. Maturity matters. Within this fitted model, the size of a shock at a given maturity stays fixed over time.”
- **Point** The horizontal axis is time to maturity. These are different bonds, all measured over one week.

### 19:45–20:00 | 10   Close

- **Point** Finish in MATLAB on **Term premium → Yield split**. Point to the gap at ten years.
- **Say** “Adding the level helped us explain the yield curve. Adding the slope didn’t improve the overall fit. And the model that fitted the past best didn’t forecast best. That’s the distinction I’d take away.”

> If you’re running late, end on the MATLAB yield split and give the same closing lines. The audience has already seen the comparison.

## If you lose your place

### MATLAB | Two controls to check first

- **Vasicek** In **Pricing**, untick **Rolling lambda**. Press **2. Fit pricing**. The check is **60.1 bp** across the eight maturities. If the rate inputs changed, first click **1. Estimate rates**.
- **N-Factor** In **Pricing**, keep **λ2** ticked and **λ1** fixed at zero. For the handout version, tick only the **PC1** slope as well. Leave rolling off. Scroll inside the left panel to find **Fit risk prices**.

### BACKUP | If the live fit stalls

- **Switch** Return to the browser and choose **01 The question**. Point to the middle row. Click **Handout model** to compare **38.6** with **35.2 bp**. Choose **06 Term premium → Short rate + PC1 → 10Y** to show the same saved result as MATLAB. Click **Constant baseline** when done.
- **Say** “These are the saved MATLAB results for the same Fridays. Adding the level made the biggest improvement. Allowing the price of risk to change improved the historical fit a little further.”

### TERMINAL | Optional local preview

- **Launch** Double-clicking **presentation/index.html** is enough. If you prefer a local web address and have Python 3, open **Terminal** in the project folder containing **presentation** and run the command below.

```sh
python3 -m http.server 8775 --bind 127.0.0.1 --directory presentation
```

- **Open** Leave Terminal open. Go to **http://127.0.0.1:8775/** in your browser. Stop your server afterwards with **Control + C** in that Terminal window. If the address is busy, use the link or double-click **presentation/index.html** instead.

> The browser can show the entire talk by itself. A live MATLAB rerun is useful for showing the steps, but the saved results are enough to explain the findings.

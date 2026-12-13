# Offline atelier presentation

Open `index.html` in a browser. It includes its saved data, charts, fonts and
scripts; no server, internet connection, API key or MATLAB installation is needed.

This is the constant-risk baseline. Open [the handout model](state-dependent/index.html)
for diagonal state-dependent prices; the header links the two views. Both use
identical sample dates and maturities. The curve forecast tests unseen outcomes
using PCA weights and model parameters fitted on an earlier training period.

![The guided view inside MATLAB](preview.png)

The theory controls, model/maturity choices and event windows are interactive.
The empirical results use the saved sample. To estimate new settings, open the
MATLAB course dashboard, change **Sample & method**, and export the updated view.

`presentation-data.json` contains the same numerical results. Use **Open saved
results** in the browser to inspect another exported run.

See [the walkthrough](../atelier/PRESENTATION.md) for the presentation sequence,
units, data conventions and optional FRED connection.

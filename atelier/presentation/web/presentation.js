(function () {
  'use strict';

  function theoryCurve(tau, rates, p) {
    const qMean = p.Rbar - p.Lambda * p.Sigma / p.Kappa;
    const longYield = qMean - p.Sigma ** 2 / (2 * p.Kappa ** 2);
    const B = tau.map(t => -Math.expm1(-p.Kappa * t) / p.Kappa);
    const A = tau.map((t, j) => (B[j] - t) * longYield - p.Sigma ** 2 * B[j] ** 2 / (4 * p.Kappa));
    return {
      qMean, longYield,
      yields: rates.map(r => tau.map((t, j) => t === 0 ? r : (r * B[j] - A[j]) / t))
    };
  }
  if (typeof document === 'undefined') {
    module.exports = { theoryCurve };
    return;
  }

  const $ = id => document.getElementById(id);
  const esc = value => String(value ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const vector = value => Array.isArray(value) ? value.flat() : [value];
  const num = (value, digits = 2) => Number.isFinite(value) ? value.toLocaleString('en-GB', { minimumFractionDigits: digits, maximumFractionDigits: digits }) : '—';
  const pct = (value, digits = 2) => num(value * 100, digits) + '%';
  const bp = value => num(value, 1) + ' bp';
  const dateText = value => new Date(value + 'T12:00:00').toLocaleDateString('en-GB', { day: 'numeric', month: 'short', year: 'numeric' });
  const mean = values => values.reduce((sum, value) => sum + value, 0) / values.length;
  const column = (matrix, j) => matrix.map(row => row[j]);
  const maturity = value => value < 1 ? `${Math.round(value * 12)}M` : `${value}Y`;
  const topics = [
    ['overview', 'The question'], ['pca', 'PCA · factors'], ['vasicek', 'Vasicek · weekly fit'],
    ['theory', 'Vasicek · theory'], ['factors', 'N-Factor · VAR'], ['premium', 'Term premium'], ['events', 'Event studies']
  ];
  let report = JSON.parse($('course-data').textContent);
  let bridge = null;
  let requestId = 0;
  let noticeTimer = null;
  let activeTopic = 'overview';
  let modelIndex = 2;
  let maturityIndex = Math.max(0, report.sample.maturities.indexOf(10));
  let eventKey = 'covid';
  let eventMonths = 0;
  let theoryParameters = { ...report.theory.parameters };

  function colors() {
    const style = getComputedStyle(document.documentElement);
    return Object.fromEntries(['text', 'chart-text', 'grid', 'blue', 'amber', 'sage', 'plum', 'muted'].map(key => [key, style.getPropertyValue('--' + key).trim()]));
  }
  function legend(series) {
    return `<div class="legend">${series.map(s => `<span><i${s.dashed ? ' class="dashed"' : ''} style="--series:${s.color}"></i>${esc(s.label)}</span>`).join('')}</div>`;
  }
  function plot(title, unit, chart, caption = '') {
    return `<figure class="plot" style="margin:0"><div class="plot-head"><h3>${title}</h3><span class="plot-unit">${unit}</span></div>${chart}${caption ? `<figcaption class="plot-caption">${caption}</figcaption>` : ''}</figure>`;
  }
  function lineChart(x, series, options = {}) {
    const c = colors(), width = 640, height = 290;
    const p = { left: 60, right: 20, top: 18, bottom: 48 };
    const dateAxis = typeof x[0] === 'string';
    const xs = x.map(value => dateAxis ? Date.parse(value + 'T12:00:00') : value);
    const finite = series.flatMap(s => s.values).filter(Number.isFinite);
    if (!finite.length) return '<p class="empty-state">No chart values are available for this view.</p>';
    let low = Math.min(...finite), high = Math.max(...finite);
    if (options.zero) { low = Math.min(0, low); high = Math.max(0, high); }
    const margin = Math.max((high - low) * .13, Math.abs(high) * .025, .02);
    low -= margin; high += margin;
    const xmin = xs[0], xmax = xs.at(-1);
    const X = value => p.left + (value - xmin) / (xmax - xmin || 1) * (width - p.left - p.right);
    const Y = value => height - p.bottom - (value - low) / (high - low) * (height - p.top - p.bottom);
    let markup = '';
    for (let j = 0; j < 5; j++) {
      const value = low + (high - low) * j / 4, y = Y(value);
      markup += `<line x1="${p.left}" x2="${width - p.right}" y1="${y}" y2="${y}" stroke="${c.grid}" stroke-width="1"/><text x="${p.left - 12}" y="${y + 4}" text-anchor="end">${num(value, high - low < .3 ? 2 : 1)}</text>`;
    }
    let ticks = dateAxis ? [...new Set([0, .25, .5, .75, 1].map(f => Math.round((x.length - 1) * f)))] : x.map((_, j) => j);
    if (!dateAxis && x.length > 11) {
      const rough = (xmax - xmin) / 6, power = 10 ** Math.floor(Math.log10(rough));
      const step = [1, 2, 5, 10].find(v => v * power >= rough) * power;
      ticks = [];
      for (let value = Math.ceil(xmin / step) * step; value <= xmax + step * 1e-8; value += step) ticks.push(x.reduce((best, item, j) => Math.abs(item - value) < Math.abs(x[best] - value) ? j : best, 0));
    }
    if (!dateAxis) ticks = ticks.filter((j, index, all) => index === 0 || X(xs[j]) - X(xs[all[index - 1]]) >= 28);
    for (const j of ticks) {
      const label = dateAxis ? new Date(xs[j]).getFullYear() : (x[j] === 0 ? '0' : x[j] < 1 ? maturity(x[j]) : num(x[j], 0));
      markup += `<text x="${X(xs[j])}" y="${height - 22}" text-anchor="middle">${label}</text>`;
    }
    if (low < 0 && high > 0) markup += `<line x1="${p.left}" x2="${width - p.right}" y1="${Y(0)}" y2="${Y(0)}" stroke="${c['chart-text']}" stroke-opacity=".55"/>`;
    for (const s of series) {
      let path = '', started = false;
      s.values.forEach((value, j) => {
        if (!Number.isFinite(value)) { started = false; return; }
        path += `${started ? 'L' : 'M'}${X(xs[j]).toFixed(2)},${Y(value).toFixed(2)}`;
        started = true;
      });
      markup += `<path d="${path}" fill="none" stroke="${s.color}" stroke-width="${s.width || 2.2}" stroke-linejoin="round" stroke-linecap="round"${s.dashed ? ' stroke-dasharray="6 5"' : ''}/>`;
    }
    markup += `<text x="${(width + p.left - p.right) / 2}" y="${height - 2}" text-anchor="middle">${dateAxis ? 'Observation date' : 'Years to maturity'}</text>`;
    return `<svg viewBox="0 0 ${width} ${height}" role="img" aria-label="${esc(options.label || 'Chart of the selected results')}" style="font:16px Public Sans, sans-serif;fill:${c['chart-text']}">${markup}</svg>${legend(series)}`;
  }
  function varianceChart() {
    const c = colors(), values = vector(report.pca.explained).map(v => v * 100);
    const width = 640, height = 290, left = 52, bottom = 43, top = 18;
    const max = Math.max(100, ...values), dx = (width - left - 25) / values.length;
    let out = '';
    [0, 25, 50, 75, 100].forEach(v => {
      const y = height - bottom - v / max * (height - top - bottom);
      out += `<line x1="${left}" x2="${width - 18}" y1="${y}" y2="${y}" stroke="${c.grid}"/><text x="${left - 10}" y="${y + 4}" text-anchor="end">${v}</text>`;
    });
    values.forEach((value, j) => {
      const h = value / max * (height - top - bottom), x = left + dx * j + dx * .22;
      const color = [c.blue, c.sage, c.plum][j] || c.grid;
      out += `<rect x="${x}" y="${height - bottom - h}" width="${dx * .56}" height="${Math.max(.4, h)}" fill="${color}"/><text x="${left + dx * (j + .5)}" y="${height - 20}" text-anchor="middle">PC${j + 1}</text>`;
      if (j < 3) out += `<text x="${left + dx * (j + .5)}" y="${height - bottom - h - 9}" text-anchor="middle">${num(value, 1)}%</text>`;
    });
    return `<svg viewBox="0 0 ${width} ${height}" role="img" aria-label="Variance explained by every principal component" style="font:16px Public Sans,sans-serif;fill:${c['chart-text']}">${out}</svg>`;
  }
  function contributionsChart(maturities, components, actual) {
    const c = colors(), palette = [c.blue, c.sage, c.plum, c.muted], names = ['PC1 · level', 'PC2 · slope', 'PC3 · curvature', 'Other components'];
    const width = 640, height = 290, left = 60, bottom = 46, top = 20;
    const sums = components.map(row => [row.filter(v => v > 0).reduce((a, b) => a + b, 0), row.filter(v => v < 0).reduce((a, b) => a + b, 0)]);
    let low = Math.min(0, ...sums.map(v => v[1]), ...actual), high = Math.max(0, ...sums.map(v => v[0]), ...actual);
    const margin = Math.max((high - low) * .13, 1); low -= margin; high += margin;
    const dx = (width - left - 24) / maturities.length;
    const Y = value => height - bottom - (value - low) / (high - low) * (height - bottom - top);
    let out = '';
    for (let j = 0; j < 5; j++) {
      const value = low + (high - low) * j / 4;
      out += `<line x1="${left}" x2="${width - 24}" y1="${Y(value)}" y2="${Y(value)}" stroke="${c.grid}"/><text x="${left - 10}" y="${Y(value) + 4}" text-anchor="end">${num(value, 0)}</text>`;
    }
    components.forEach((row, i) => {
      let positive = 0, negative = 0;
      row.forEach((value, j) => {
        const start = value >= 0 ? positive : negative;
        const end = start + value;
        out += `<rect x="${left + dx * (i + .23)}" y="${Y(Math.max(start, end))}" width="${dx * .54}" height="${Math.max(.1, Math.abs(Y(start) - Y(end)))}" fill="${palette[j]}"/>`;
        if (value >= 0) positive = end; else negative = end;
      });
      out += `<circle cx="${left + dx * (i + .5)}" cy="${Y(actual[i])}" r="3" fill="${c.text}"/><text x="${left + dx * (i + .5)}" y="${height - 22}" text-anchor="middle">${maturity(maturities[i])}</text>`;
    });
    out += `<line x1="${left}" x2="${width - 24}" y1="${Y(0)}" y2="${Y(0)}" stroke="${c['chart-text']}"/>`;
    return `<svg viewBox="0 0 ${width} ${height}" role="img" aria-label="The change at each maturity, split into three PCA contributions and the remainder" style="font:16px Public Sans,sans-serif;fill:${c['chart-text']}">${out}</svg>${legend(names.map((label, j) => ({ label, color: palette[j] })).concat({ label: 'Actual move · dot', color: c.text }))}`;
  }
  function stats(items) {
    return `<div class="stats-strip">${items.map(([label, value, meaning]) => `<div class="stat"><div class="stat-label">${label}</div><div class="stat-value">${value}</div><div class="stat-meaning">${meaning}</div></div>`).join('')}</div>`;
  }
  function chapter(number, title, lead) {
    return `<div class="chapter-number">${number} / 07</div><h1>${title}</h1><p class="lead">${lead}</p>`;
  }
  function comparisonTable() {
    const best = Math.min(...report.models.map(m => m.yieldRMSE));
    return `<div class="table-wrap"><table><thead><tr><th>Model</th><th>All maturities · RMSE</th><th>${maturity(report.sample.maturities.at(-1))} · RMSE</th><th>Risk prices estimated</th></tr></thead><tbody>${report.models.map(m => `<tr${m.yieldRMSE === best ? ' class="best"' : ''}><td>${esc(m.name)}</td><td>${bp(m.yieldRMSE)}</td><td>${bp(vector(m.maturityRMSE).at(-1))}</td><td>${vector(m.free).filter(Boolean).length}</td></tr>`).join('')}</tbody></table></div>`;
  }
  function modelChoices() {
    return `<select id="model-choice" aria-label="Model">${report.models.map((m, i) => `<option value="${i}"${i === modelIndex ? ' selected' : ''}>${esc(m.name)}</option>`).join('')}</select>`;
  }
  function maturityChoices() {
    return `<select id="maturity-choice" aria-label="Maturity">${report.sample.maturities.map((m, i) => `<option value="${i}"${i === maturityIndex ? ' selected' : ''}>${maturity(m)}</option>`).join('')}</select>`;
  }
  function overview() {
    const c = colors(), s = report.sample, best = report.models.reduce((a, b) => a.yieldRMSE < b.yieldRMSE ? a : b);
    const x = s.maturities, observed = x.map((_, j) => mean(column(s.yields, j)) * 100);
    const series = [{ label: 'Observed curve', color: c.text, values: observed, dashed: true }, ...report.models.map((m, i) => ({ label: i === 0 ? 'Vasicek' : `${i + 1} states`, color: [c.amber, c.blue, c.sage][i], values: m.averageYield.map(v => v * 100) }))];
    const fitType = report.settings.rolling ? `${report.settings.windowWeeks}-week rolling risk prices` : 'Full-sample risk prices';
    return chapter('01', 'Can a few factors explain the curve?', 'We start with Treasury yields, estimate how rates move, then price bonds. Every model uses the same sample and maturities.') +
      stats([['Matched pricing sample', `${s.pricingWeeks.toLocaleString()} weeks`, 'Friday end-of-period observations'], ['Yield maturities', `${s.maturities.length}`, `${maturity(s.maturities[0])} to ${maturity(s.maturities.at(-1))}`], ['Calibration', report.settings.rolling ? `${report.settings.windowWeeks} weeks` : 'Full sample', fitType]]) +
      `<div class="chart-row"><div>${plot('Average yield curve', 'Annual yield · %', lineChart(x, series, { label: 'Observed average curve compared with all three fitted models' }), 'The same observed curve is used for every model.')}</div><div><div class="section-head"><div><h2>How close is the fit?</h2><p>Historical yield errors · smaller RMSE is better</p></div></div>${comparisonTable()}<p class="table-explainer">1 basis point (bp) = 0.01 percentage point. These are pricing errors inside the calibration sample, not forecast errors.</p></div></div>` +
      `<p class="takeaway"><strong>What we find:</strong> ${esc(best.name)} gives the lowest pricing RMSE under these settings. ${report.models[2].yieldRMSE > report.models[1].yieldRMSE ? 'Adding PC2 does not improve this fit with the current risk-price restrictions.' : 'The richer model improves this historical fit; that alone does not prove better forecasting.'}</p>` +
      `<details><summary>What stays the same, and what changes?</summary><div class="detail-body"><p>All three models use identical source days, maturities and yield targets. Vasicek uses only the short rate. The two-state VAR adds PC1; the three-state VAR adds PC2. Each model first estimates its own historical dynamics, then fits its selected risk prices.</p><p>The main PCA uses ${esc(report.pca.frequency.toLowerCase())} yield changes. The VAR separately uses PCA of weekly yield levels. With <strong>${esc(report.settings.riskSelection)}</strong>, ${report.settings.riskSelection === 'Level shock only' ? 'each VAR estimates PC1’s shock price and fixes the remaining prices at zero.' : 'every model estimates the prices of all its shocks.'}</p></div></details>`;
  }
  function pcaView() {
    const c = colors(), p = report.pca, names = ['PC1 · level', 'PC2 · slope', 'PC3 · curvature'];
    const lines = names.map((label, j) => ({ label, color: [c.blue, c.sage, c.plum][j], values: column(p.loadings, j) }));
    return chapter('02', 'Three familiar ways the curve moves.', 'PCA finds combinations of yields that move together: a change in level, a change in slope, and a bend in the middle.') +
      stats([['PC1', pct(p.explained[0], 1), 'of variance in the selected yield changes'], ['First three PCs', pct(p.cumulative[2], 1), 'of the same total variance'], ['Input', `${p.frequency} changes`, `${p.inputCount.toLocaleString()} observations`]]) +
      `<div class="chart-row equal">${plot('What each factor looks like', 'PCA weight · unitless', lineChart(p.maturities, lines, { zero: true, label: 'PCA weights by maturity for level, slope and curvature' }))}${plot('How much each component explains', 'Share of variance · %', varianceChart())}</div>` +
      `<div class="explain-grid">${[['Level', 'Yields across maturities tend to move in the same direction.'], ['Slope', 'Short and long yields move differently, changing how steep the curve is.'], ['Curvature', 'Middle maturities move differently from the ends.']].map(([title, text], j) => `<div><div class="factor-title"><i class="factor-dot" style="--series:${[c.blue, c.sage, c.plum][j]}"></i>PC${j + 1} · ${title}</div><p>${text}</p></div>`).join('')}</div>` +
      `<details><summary>Weights, scores and the PCA used in the VAR</summary><div class="detail-body"><div class="formula"><math display="block"><msub><mi>PC</mi><mrow><mi>k</mi><mo>,</mo><mi>t</mi></mrow></msub><mo>=</mo><msubsup><mi>w</mi><mi>k</mi><mi>⊤</mi></msubsup><mo>(</mo><msub><mi>y</mi><mi>t</mi></msub><mo>−</mo><mover><mi>y</mi><mo>¯</mo></mover><mo>)</mo></math></div><p>The weights come from the covariance of yield changes. The history below projects yield levels onto those same weights. Eigenvector signs are chosen consistently; changing every sign of one component leaves the PCA fit unchanged.</p><p>The VAR uses a separate weekly-level PCA on the matched pricing observations. Its PC1 explains ${pct(p.weeklyExplained[0], 1)} of weekly level variance. This is a different calculation from the variance percentages above.</p></div>${plot('Factor history using these weights', 'Percentage points', lineChart(p.historyDates, names.map((label, j) => ({ label, color: [c.blue, c.sage, c.plum][j], values: column(p.history, j) })), { label: 'Yield-level projections on the main PCA weights through time' }))}</details>`;
  }
  function vasicekView() {
    const c = colors(), r = report.rate, s = report.sample;
    const series = [{ label: 'Observed 1M rate', color: c.blue, values: s.shortRate.map(v => v * 100) }, { label: 'Estimated long-run rate', color: c.sage, values: s.shortRate.map(() => r.rbar * 100), dashed: true }];
    return chapter('03', 'One rate, a pull toward the mean.', 'The weekly model estimates how persistent the one-month rate is, where it tends to return, and the size of its unexpected movements.') +
      `<div class="formula"><math display="block"><msub><mi>r</mi><mrow><mi>t</mi><mo>+</mo><mn>1</mn></mrow></msub><mo>−</mo><msub><mi>r</mi><mi>t</mi></msub><mo>=</mo><mi>θ</mi><mo>(</mo><mover><mi>r</mi><mo>¯</mo></mover><mo>−</mo><msub><mi>r</mi><mi>t</mi></msub><mo>)</mo><mo>+</mo><mi>σ</mi><msub><mi>ε</mi><mrow><mi>t</mi><mo>+</mo><mn>1</mn></mrow></msub></math></div>` +
      stats([['Long-run rate · r̄', pct(r.rbar), 'Annual rate level; not multiplied by 52'], ['Weekly mean reversion · θ', num(r.theta, 6), `${num(r.theta * 100, 2)}% of the gap closed per week`], ['Weekly shock size · σ', bp(r.sigma * 1e4), 'Standard deviation, not variance'], ['Half-life', `${num(r.halfLifeYears, 1)} years`, 'Time for an expected gap to halve']]) +
      plot('The short rate and its estimated long-run level', 'Annual rate · %', lineChart(s.shortRateDates, series, { label: 'One-month weekly short rate and fitted long-run rate' })) +
      `<p class="takeaway"><strong>How to read it:</strong> a rate above r̄ is expected to fall; a rate below r̄ is expected to rise. A small θ means that this pull is slow. The unexpected weekly shock has standard deviation σ.</p>` +
      `<details><summary>From the regression to the parameters</summary><div class="detail-body"><div class="formula"><math display="block"><msub><mi>r</mi><mrow><mi>t</mi><mo>+</mo><mn>1</mn></mrow></msub><mo>=</mo><mi>a</mi><mo>+</mo><mi>b</mi><msub><mi>r</mi><mi>t</mi></msub><mo>+</mo><msub><mi>u</mi><mrow><mi>t</mi><mo>+</mo><mn>1</mn></mrow></msub><mspace width="2em"/><mi>θ</mi><mo>=</mo><mn>1</mn><mo>−</mo><mi>b</mi><mspace width="2em"/><mover><mi>r</mi><mo>¯</mo></mover><mo>=</mo><mfrac><mi>a</mi><mrow><mn>1</mn><mo>−</mo><mi>b</mi></mrow></mfrac></math></div><p>${report.settings.estimator === 'Anchored OLS' ? 'Anchored OLS fixes r̄ to the sample average and estimates the pull toward that level without a separate intercept.' : 'Plain OLS estimates both the intercept a and persistence b. A value of b close to one makes the long-run mean uncertain.'} Here a = ${num(r.intercept, 8)} and b = ${num(r.persistence, 7)}. ${r.capped ? `The original persistence was ${num(r.rawPersistence, 6)}; the selected stability cap was applied.` : 'The stability cap did not change this estimate.'}</p><div class="table-wrap small-table"><table><thead><tr><th>Parameter</th><th>Estimate</th><th>Standard error</th></tr></thead><tbody><tr><td>r̄ · annual rate</td><td>${pct(r.rbar, 4)}</td><td>${pct(r.standardErrors.rbar, 4)}</td></tr><tr><td>θ · weekly</td><td>${num(r.theta, 7)}</td><td>${num(r.standardErrors.theta, 7)}</td></tr><tr><td>σ · weekly shock</td><td>${bp(r.sigma * 1e4)}</td><td>${bp(r.standardErrors.sigma * 1e4)}</td></tr></tbody></table></div><p>Dividing θ by Δ and σ by √Δ gives approximate annual units: ${num(r.theta * 52, 4)} per year and ${num(r.sigma * Math.sqrt(52) * 100, 3)} percentage points per √year. This is a change of units, not a separate continuous-time calibration.</p><p>The fitted next-week rate RMSE is ${bp(r.rmseBP)}. Past-only forecast tests are available in the full workspace and are separate from this sample fit.</p></div></details>`;
  }
  function theoryView() {
    const fields = [['Kappa', 'κ · mean reversion / year', .02, 1, .01, 1], ['Rbar', 'r̄ · long-run rate, %', 0, 12, .1, 100], ['Sigma', 'σ · pp per √year', 0, 6, .1, 100], ['Lambda', 'λ · continuous-time risk price', -.15, .15, .005, 1]];
    return chapter('04', 'What does the theory predict?', 'These continuous-time Vasicek curves use chosen parameters, as in the lecture example. Move a control to see how the predicted curve changes. Nothing is estimated from data in this view.') +
      `<div class="theory-layout"><div class="theory-inputs">${fields.map(([key, label, min, max, step, scale]) => `<div class="range-field"><div class="range-heading"><label for="theory-${key}">${label}</label><output id="output-${key}" for="theory-${key}">${num(theoryParameters[key] * scale, key === 'Lambda' ? 3 : 2)}</output></div><input id="theory-${key}" data-theory="${key}" data-scale="${scale}" type="range" min="${min}" max="${max}" step="${step}" value="${theoryParameters[key] * scale}"></div>`).join('')}<button class="quiet-button" id="reset-theory" type="button">Restore lecture example</button><p class="fine-print" style="margin-top:16px">κ, σ and λ use continuous-time units. Their numerical values are not the weekly estimates from the previous view.</p></div><div><div id="theory-plot"></div><div id="theory-summary"></div></div></div>` +
      `<details><summary>The bond-pricing formula</summary><div class="detail-body"><div class="formula"><math display="block"><mi>y</mi><mo>(</mo><mi>r</mi><mo>,</mo><mi>τ</mi><mo>)</mo><mo>=</mo><mfrac><mrow><mi>r</mi><mi>B</mi><mo>(</mo><mi>τ</mi><mo>)</mo><mo>−</mo><mi>A</mi><mo>(</mo><mi>τ</mi><mo>)</mo></mrow><mi>τ</mi></mfrac><mspace width="2em"/><mi>B</mi><mo>(</mo><mi>τ</mi><mo>)</mo><mo>=</mo><mfrac><mrow><mn>1</mn><mo>−</mo><msup><mi>e</mi><mrow><mo>−</mo><mi>κτ</mi></mrow></msup></mrow><mi>κ</mi></mfrac></math></div><p>The bond price is exp(A − Br), and the yield is −log(price)/τ. At very short maturity the yield approaches today’s short rate. At long maturity it approaches r∞.</p><div class="formula"><math display="block"><msub><mi>r</mi><mo>∞</mo></msub><mo>=</mo><mover><mi>r</mi><mo>¯</mo></mover><mo>−</mo><mfrac><mrow><mi>λσ</mi></mrow><mi>κ</mi></mfrac><mo>−</mo><mfrac><msup><mi>σ</mi><mn>2</mn></msup><mrow><mn>2</mn><msup><mi>κ</mi><mn>2</mn></msup></mrow></mfrac></math></div><p>Lecture example: κ = 0.2, r̄ = 6%, σ = 0.03, λ = −0.015. The long-maturity yield is 5.10%. The uncertainty adjustment is why it differs from both the physical and risk-adjusted long-run rates.</p></div></details>`;
  }
  function drawTheory() {
    const c = colors(), curve = theoryCurve(report.theory.tau, vector(report.theory.rates), theoryParameters);
    const palette = [c.blue, c.sage, c.text, c.amber, c.plum];
    const series = vector(report.theory.rates).map((r, j) => ({ label: `Short rate ${pct(r, 0)}`, color: palette[j], values: curve.yields[j].map(v => v * 100) }));
    series.push({ label: 'Long-maturity limit', color: c.muted, values: report.theory.tau.map(() => curve.longYield * 100), dashed: true });
    $('theory-plot').innerHTML = plot('Yield curves for different starting rates', 'Annual yield · %', lineChart(report.theory.tau, series, { label: 'Theoretical continuous-time Vasicek curves with adjustable parameters' }));
    $('theory-summary').innerHTML = stats([['Physical long-run rate', pct(theoryParameters.Rbar), 'Under the historical probability P'], ['Risk-adjusted long-run rate', pct(curve.qMean), 'Used under the pricing probability Q'], ['Long-maturity yield · r∞', pct(curve.longYield), 'Includes the uncertainty adjustment']]);
  }
  function factorsView() {
    const c = colors(), m = report.models[modelIndex], s = report.sample, tau = s.maturities;
    const observed = tau.map((_, j) => mean(column(s.yields, j)) * 100);
    const series = [{ label: 'Observed curve', color: c.blue, values: observed }, { label: 'Model curve', color: c.amber, values: m.averageYield.map(v => v * 100) }];
    return chapter('05', 'Let the curve help predict rates.', 'A VAR lets the short rate and PCA factors predict one another. First estimate their dynamics; then hold those estimates fixed while fitting the prices of risk.') +
      `<div class="controls-inline"><label>Model ${modelChoices()}</label><label>History maturity ${maturityChoices()}</label></div>` +
      `<div class="formula"><math display="block"><msub><mi mathvariant="bold">X</mi><mrow><mi>t</mi><mo>+</mo><mn>1</mn></mrow></msub><mo>=</mo><mi mathvariant="bold">A</mi><mo>+</mo><mi mathvariant="bold">B</mi><msub><mi mathvariant="bold">X</mi><mi>t</mi></msub><mo>+</mo><msub><mi mathvariant="bold">u</mi><mrow><mi>t</mi><mo>+</mo><mn>1</mn></mrow></msub></math></div>` +
      `<div class="equation-key"><span>X contains ${esc(m.stateNames.map(name => name === 'ShortRate' ? 'the short rate' : name).join(', '))}</span><span>A: intercepts</span><span>B: persistence and links</span><span>Ω: shock covariance</span></div>` +
      stats([['States', `${m.stateNames.length}`, m.stateNames.map(name => name === 'ShortRate' ? 'r' : name).join(' + ')], ['Largest root magnitude', num(m.spectralRadius, 5), m.spectralRadius < 1 ? 'Below one: stable applied dynamics' : 'At or above one: unstable dynamics'], ['Yield RMSE', bp(m.yieldRMSE), 'Historical fit across the same maturities'], ['Risk prices estimated', `${vector(m.free).filter(Boolean).length}`, esc(report.settings.riskSelection)]]) +
      `<div class="chart-row equal">${plot('Average observed and model curves', 'Annual yield · %', lineChart(tau, series))}${plot(`${maturity(tau[maturityIndex])} yield through time`, 'Annual yield · %', lineChart(s.dates, [{ label: 'Observed yield', color: c.blue, values: column(s.yields, maturityIndex).map(v => v * 100) }, { label: 'Model yield', color: c.amber, values: column(m.modelYields, maturityIndex).map(v => v * 100) }], { label: 'Observed and fitted yield history at the selected maturity' }))}</div>` +
      `<p class="takeaway"><strong>What the extra states do:</strong> PC1 describes the overall level of the curve; PC2 adds its slope. ${m.capped ? 'At least one transition root was adjusted by the selected stability cap.' : 'The stability cap did not change this fitted transition matrix.'} The estimated risk prices then adjust bond prices for the selected shocks.</p>` +
      `<details><summary>Estimated coefficients and prices of risk</summary><div class="detail-body"><p>VAR(1) means one lag. It does not mean one factor. The shock order is short rate, PC1, PC2. With a lower-triangular Cholesky factor, later shocks represent variation left after the earlier shocks.</p>${coefficientTables(m)}<p>Capital Λ is fixed to zero: prices of risk do not depend directly on today’s state. ${report.settings.rolling ? `The ${report.settings.windowWeeks}-week windows re-estimate the constant risk-price vector at each endpoint.` : 'One constant vector is fitted over the whole sample.'} Lambda is a shock price, not an interest-rate percentage.</p></div></details>` +
      `<details><summary>How the models compare on the same observations</summary>${comparisonTable()}</details>` +
      (report.settings.rolling ? plot('Rolling risk prices', 'Weekly shock-price convention', lineChart(s.dates, m.stateNames.map((label, j) => ({ label: `λ${j + 1} · ${label === 'ShortRate' ? 'short-rate shock' : label}`, color: [c.blue, c.sage, c.plum][j], values: m.appliedLambda.map(row => Array.isArray(row) ? row[j] : row) })).concat(m.stateNames.map((_, j) => ({ label: `Mean λ${j + 1}`, color: [c.blue, c.sage, c.plum][j], values: s.dates.map(() => vector(m.lambda)[j]), dashed: true }))), { label: 'Risk prices fitted in trailing windows, with dashed sample means' }), 'Historical calibration: the PCA basis and VAR coefficients use the fixed sample.') : '');
  }
  function coefficientTables(m) {
    const names = m.stateNames.map(name => name === 'ShortRate' ? 'r' : name), K = names.length;
    const matrix = value => K === 1 ? [[Array.isArray(value) ? vector(value)[0] : value]] : value;
    const B = matrix(m.B), O = matrix(m.omega);
    return `<div class="table-wrap"><table><thead><tr><th>State / shock</th><th>A · decimal / week</th><th>Long-run state · % / pp</th><th>Mean λ</th><th>Risk price</th></tr></thead><tbody>${names.map((name, j) => `<tr><td>${esc(name)}</td><td>${num(vector(m.A)[j], 7)}</td><td>${num(vector(m.meanState)[j] * 100, 3)}</td><td>${num(vector(m.lambda)[j], 5)}</td><td>${vector(m.free)[j] ? 'Estimated' : 'Fixed at zero'}</td></tr>`).join('')}</tbody></table></div><div class="chart-row equal"><div><h3>Transition B · unitless</h3><div class="table-wrap"><table><thead><tr><th>Next state</th>${names.map(name => `<th>${esc(name)} now</th>`).join('')}</tr></thead><tbody>${B.map((row, j) => `<tr><td>${names[j]}</td>${row.map(v => `<td>${num(v, 5)}</td>`).join('')}</tr>`).join('')}</tbody></table></div></div><div><h3>Shock covariance Ω · bp² / week</h3><div class="table-wrap"><table><thead><tr><th>State</th>${names.map(name => `<th>${esc(name)}</th>`).join('')}</tr></thead><tbody>${O.map((row, j) => `<tr><td>${names[j]}</td>${row.map(v => `<td>${num(v * 1e8, 2)}</td>`).join('')}</tr>`).join('')}</tbody></table></div></div></div>`;
  }
  function premiumView() {
    const c = colors(), m = report.models[modelIndex], s = report.sample, tau = s.maturities, j = maturityIndex;
    const series = [{ label: 'Model yield', color: c.amber, values: m.averageYield.map(v => v * 100) }, { label: 'Rate component · λ = 0', color: c.sage, values: m.averageRateComponent.map(v => v * 100) }, { label: 'Average expected short rate', color: c.blue, values: m.averageExpected.map(v => v * 100), dashed: true }];
    return chapter('06', 'What part of the yield pays for risk?', 'Reprice the same model with all prices of risk set to zero. The difference from the fitted yield is the model’s term premium.') +
      `<div class="controls-inline"><label>Model ${modelChoices()}</label><label>Focus maturity ${maturityChoices()}</label></div>` +
      `<div class="formula"><math display="block"><msub><mi>TP</mi><mi>t</mi></msub><mo>(</mo><mi>τ</mi><mo>)</mo><mo>=</mo><msubsup><mi>y</mi><mi>t</mi><mi>model</mi></msubsup><mo>(</mo><mi>τ</mi><mo>)</mo><mo>−</mo><msubsup><mi>y</mi><mi>t</mi><mrow><mi>λ</mi><mo>=</mo><mn>0</mn></mrow></msubsup><mo>(</mo><mi>τ</mi><mo>)</mo></math></div>` +
      stats([[`${maturity(tau[j])} · model yield`, pct(m.averageYield[j]), 'Sample average'], ['Rate component · λ = 0', pct(m.averageRateComponent[j]), 'Same states and uncertainty'], ['Term premium', bp(m.averagePremiumBP[j]), `${num(m.averagePremiumBP[j] / 100, 3)} percentage points`]]) +
      `<div class="chart-row equal">${plot('Average yield and its rate components', 'Annual rate · %', lineChart(tau, series), 'The gap between model yield and the zero-risk-price component is the premium.')}${plot('Term premium across maturities', 'Premium · bp', lineChart(tau, [{ label: 'Average term premium', color: c.plum, values: m.averagePremiumBP }], { zero: true }))}</div>` +
      `<p class="takeaway"><strong>At ${maturity(tau[j])}:</strong> the model yield is ${pct(m.averageYield[j])}, made up of a ${pct(m.averageRateComponent[j])} rate component and a ${bp(m.averagePremiumBP[j])} premium. The separate observed-minus-model gap measures the remaining fitting error.</p>` +
      `<details><summary>Why is the rate component different from the average expected rate?</summary><div class="detail-body"><p>Bond prices depend on the exponential of future rates. Averaging those discounted prices and then taking a logarithm differs from simply averaging the expected rates. The Gaussian uncertainty adjustment bridges the two.</p><p>At this maturity: average expected short rate ${pct(m.averageExpected[j])}, minus uncertainty adjustment ${bp((m.averageExpected[j] - m.averageRateComponent[j]) * 1e4)}, plus risk premium ${bp(m.averagePremiumBP[j])}, gives model yield ${pct(m.averageYield[j])}.</p><p>${report.settings.rolling ? 'With rolling risk prices, the premium changes with each fitted window.' : 'With a constant risk-price vector and capital Λ = 0, the exact premium is constant through time at a given maturity. It can still differ across maturities.'}</p></div></details>` +
      `<details><summary>Values by maturity</summary><div class="table-wrap"><table><thead><tr><th>Maturity</th><th>Observed · %</th><th>Model · %</th><th>Rate component · %</th><th>Premium · bp</th><th>Fit gap · bp</th></tr></thead><tbody>${tau.map((t, k) => { const observed = mean(column(s.yields, k)); return `<tr><td>${maturity(t)}</td><td>${num(observed * 100)}</td><td>${num(m.averageYield[k] * 100)}</td><td>${num(m.averageRateComponent[k] * 100)}</td><td>${num(m.averagePremiumBP[k], 1)}</td><td>${num((observed - m.averageYield[k]) * 1e4, 1)}</td></tr>`; }).join('')}</tbody></table></div></details>` +
      `<details><summary>Which priced shocks make up the premium?</summary><div class="detail-body"><p>Each contribution is a shock price multiplied by the bond’s sensitivity to that price. They add to the total premium. The attribution uses the saved Cholesky shock order; changing that order can change the individual contributions.</p></div>${premiumAttribution(m, tau)}</details>` +
      `<details><summary>Yield volatility across maturities</summary><div class="detail-body"><p>These Gaussian models have a fixed shock covariance. Their conditional volatility does not move with the state, but it can vary by bond maturity. This curve is not a stochastic-volatility model.</p></div>${plot('Size of an unexpected weekly yield movement', 'Standard deviation · bp / week', lineChart(tau, [{ label: 'Model yield shock', color: c.blue, values: vector(m.volatilityBP) }]))}</details>`;
  }
  function premiumAttribution(model, tau) {
    const components = model.stateNames.length === 1 ? vector(model.averagePremiumByShockBP).map(value => [value]) : model.averagePremiumByShockBP;
    return `<div class="table-wrap"><table><thead><tr><th>Maturity</th>${model.stateNames.map((name, k) => `<th>λ${k + 1} · ${esc(name === 'ShortRate' ? 'short-rate shock' : name)} · bp</th>`).join('')}<th>Total · bp</th></tr></thead><tbody>${tau.map((t, j) => `<tr><td>${maturity(t)}</td>${components[j].map(value => `<td>${num(value, 1)}</td>`).join('')}<td>${num(model.averagePremiumBP[j], 1)}</td></tr>`).join('')}</tbody></table></div>`;
  }
  function eventsView() {
    const c = colors(), selected = report.events.find(e => e.key === eventKey && e.windowMonths === eventMonths);
    const choices = report.events.filter(e => e.windowMonths === 0);
    let body = chapter('07', 'Put the factors in context.', 'Compare a historical window’s before and after curves, using the same PCA weights as the main PCA view.');
    body += `<div class="controls-inline"><label>Event<select id="event-choice" aria-label="Event">${choices.map(e => `<option value="${esc(e.key)}"${e.key === eventKey ? ' selected' : ''}>${esc(e.name)}</option>`).join('')}</select></label><label>After the event<select id="event-window" aria-label="After the event">${[0, 1, 3, 6].map(m => `<option value="${m}"${m === eventMonths ? ' selected' : ''}>${m ? `+${m} month${m > 1 ? 's' : ''}` : 'To its end'}</option>`).join('')}</select></label></div>`;
    if (!selected || !selected.available) return body + `<p class="empty-state">${esc(selected?.message || 'This saved run has no event results.')} Choose a sample covering the event and a preceding business day.</p>`;
    const e = selected.result, names = ['PC1 · level', 'PC2 · slope', 'PC3 · curvature'];
    const combined = e.contributionBP.map((row, j) => row.concat(e.otherBP[j]));
    body += `<p class="event-note">${esc(selected.note)} <a href="${esc(selected.sourceURL)}" target="_blank" rel="noreferrer">Fed statement ↗</a></p>` +
      `<div class="chart-row equal">${plot('Curve before and after the window', 'Annual yield · %', lineChart(e.maturities, [{ label: `${dateText(e.beforeDate)} · before`, color: c.blue, values: e.before }, { label: `${dateText(e.afterDate)} · after`, color: c.amber, values: e.after }]))}${plot('Where the curve move came from in PCA terms', 'Yield change · bp', contributionsChart(e.maturities, combined, e.changeBP))}</div>` +
      `<div class="explain-grid">${names.map((name, j) => `<div><div class="factor-title"><i class="factor-dot" style="--series:${[c.blue, c.sage, c.plum][j]}"></i>${name}</div><div class="stat-value">${num(e.factorChangeBP[j], 1)} bp</div><p>Change in this component’s score. The yield contribution at each maturity also depends on its PCA weight.</p></div>`).join('')}</div>` +
      `<p class="takeaway"><strong>What this shows:</strong> ${e.changeBP.every(v => v < 0) ? 'Yields fell across all the displayed maturities.' : e.changeBP.every(v => v > 0) ? 'Yields rose across all the displayed maturities.' : 'The movement differed across maturities.'} The stacked contributions plus the remaining components reconstruct the observed curve move. This is a description of the window, not an estimate of the event’s causal effect.</p>` +
      `<details><summary>Factor paths and the calculation</summary><div class="detail-body"><p>Change in factor score = curve change × PCA weight. Contribution to a maturity = factor-score change × that maturity’s weight. We do not re-estimate the PCA when switching events.</p></div>${plot('The factors around the selected window', 'Change from the before curve · bp', lineChart(e.pathDates, names.map((label, j) => ({ label, color: [c.blue, c.sage, c.plum][j], values: column(e.factorPathBP, j) }))))}</details>`;
    return body;
  }
  function renderMain(focus = false) {
    const views = { overview, pca: pcaView, vasicek: vasicekView, theory: theoryView, factors: factorsView, premium: premiumView, events: eventsView };
    const index = topics.findIndex(t => t[0] === activeTopic), next = topics[index + 1];
    $('main').innerHTML = views[activeTopic]() + `<div class="next-row"><p>${activeTopic === 'events' ? 'Return to the question with the results in mind.' : 'Each step builds on the previous one.'}</p><button class="next-button" data-topic="${next ? next[0] : 'overview'}" type="button">${next ? `${esc(next[1])} →` : 'Back to the question ↗'}</button></div>`;
    $('navigation').innerHTML = topics.map(([id, label], i) => `<button type="button" class="nav-item${activeTopic === id ? ' active' : ''}" data-topic="${id}"${activeTopic === id ? ' aria-current="step"' : ''}><span class="nav-num">0${i + 1}</span>${label}</button>`).join('');
    if (activeTopic === 'theory') drawTheory();
    if (focus) { $('main').focus({ preventScroll: true }); window.scrollTo({ top: 0, behavior: 'instant' }); }
  }
  function showNotice(message, error = false) {
    if (noticeTimer) clearTimeout(noticeTimer);
    $('notice').textContent = message;
    $('notice').hidden = !message;
    $('notice').classList.toggle('error', error);
    if (message && !error && !message.endsWith('…')) noticeTimer = setTimeout(() => { $('notice').hidden = true; }, 7000);
  }
  function setReport(value) {
    if (value.schemaVersion !== 1 || !Array.isArray(value.models) || value.models.length !== 3 || !Array.isArray(value.sample?.dates) || !value.sample.dates.length) throw new Error('Choose a presentation-data.json file exported by this project.');
    report = value;
    maturityIndex = Math.min(maturityIndex, report.sample.maturities.length - 1);
    $('course-data').textContent = JSON.stringify(report).replace(/</g, '\\u003c');
    const s = report.settings;
    $('sample-line').textContent = `${s.source === 'GSW' ? 'GSW zero-coupon' : 'FRED'} · ${dateText(report.sample.from)} – ${dateText(report.sample.to)} · weekly 1M`;
    $('source-label').textContent = `${s.source === 'GSW' ? 'Zero-coupon yields' : 'Converted par yields used as pricing proxies'} · ${s.estimator} · saved ${report.generatedAt}`;
    const form = $('settings-form');
    for (const key of ['source', 'from', 'to', 'estimator', 'riskSelection', 'windowWeeks']) form.elements[key].value = s[key];
    form.elements.rolling.checked = s.rolling;
    updateConnection();
    renderMain();
  }
  function updateConnection() {
    document.querySelectorAll('.matlab-only').forEach(item => { item.hidden = !bridge; });
    document.querySelectorAll('.offline-only').forEach(item => { item.hidden = Boolean(bridge); });
    $('connection-label').textContent = bridge ? 'MATLAB calculations connected' : 'Offline presentation';
    document.querySelector('.eyebrow').textContent = bridge ? 'Presentation · shared calculations' : 'USI · Interest Rate & Credit Risk Models';
    $('settings-help').textContent = bridge ? 'Changes apply to all three models. Re-estimate explicitly; existing saved runs stay available.' : 'This report uses saved MATLAB results. Open the dashboard to recalculate a different sample.';
    [...$('settings-form').elements].forEach(element => { if (element.tagName !== 'BUTTON') element.disabled = !bridge; });
    $('save-button').textContent = bridge ? 'Save run' : 'Download results';
  }
  function send(action, settings) {
    if (!bridge) return;
    showNotice(action === 'run' ? 'Estimating the shared sample and fitting risk prices…' : action === 'refreshFRED' ? 'Fetching a new FRED snapshot. Saved data remain available…' : 'Working…');
    bridge.Data = { action, requestId: ++requestId, settings };
  }
  function saveJSON() {
    const link = document.createElement('a');
    link.href = URL.createObjectURL(new Blob([JSON.stringify(report)], { type: 'application/json' }));
    link.download = 'presentation-data.json'; link.click();
    setTimeout(() => URL.revokeObjectURL(link.href), 1000);
  }
  document.addEventListener('click', event => {
    const topic = event.target.closest('[data-topic]');
    if (topic) { activeTopic = topic.dataset.topic; renderMain(true); }
    if (event.target.closest('#reset-theory')) { theoryParameters = { ...report.theory.parameters }; renderMain(); }
  });
  $('main').addEventListener('change', event => {
    if (event.target.id === 'model-choice') modelIndex = Number(event.target.value);
    else if (event.target.id === 'maturity-choice') maturityIndex = Number(event.target.value);
    else if (event.target.id === 'event-choice') eventKey = event.target.value;
    else if (event.target.id === 'event-window') eventMonths = Number(event.target.value);
    else return;
    renderMain();
  });
  $('main').addEventListener('input', event => {
    const key = event.target.dataset.theory;
    if (!key) return;
    const scale = Number(event.target.dataset.scale);
    theoryParameters[key] = Number(event.target.value) / scale;
    $('output-' + key).textContent = num(Number(event.target.value), key === 'Lambda' ? 3 : 2);
    drawTheory();
  });
  $('settings-button').addEventListener('click', () => {
    $('settings-panel').hidden = !$('settings-panel').hidden;
    $('settings-button').setAttribute('aria-expanded', String(!$('settings-panel').hidden));
  });
  $('settings-form').addEventListener('submit', event => {
    event.preventDefault(); if (!bridge) return;
    const form = event.target;
    const settings = Object.fromEntries(['source', 'from', 'to', 'estimator', 'riskSelection'].map(key => [key, form.elements[key].value]));
    settings.rolling = form.elements.rolling.checked;
    settings.windowWeeks = Number(form.elements.windowWeeks.value);
    if (settings.from >= settings.to || settings.windowWeeks < 10 || !Number.isInteger(settings.windowWeeks)) { showNotice('Choose an increasing date range and a window of at least 10 whole weeks.', true); return; }
    send('run', settings);
  });
  $('theme-button').addEventListener('click', () => {
    const light = document.documentElement.dataset.theme !== 'light';
    document.documentElement.dataset.theme = light ? 'light' : 'dark';
    $('theme-button').textContent = light ? 'Dark view' : 'Light view'; renderMain();
  });
  $('save-button').addEventListener('click', () => bridge ? send('save') : saveJSON());
  $('workspace-button').addEventListener('click', () => send('workspace'));
  $('open-saved-button').addEventListener('click', () => send('openSaved'));
  $('html-button').addEventListener('click', () => send('openHTML'));
  $('refresh-button').addEventListener('click', () => send('refreshFRED'));
  $('load-results').addEventListener('change', async event => {
    try { if (event.target.files[0]) { setReport(JSON.parse(await event.target.files[0].text())); showNotice('Saved results opened. The charts use that run’s data and settings.'); } }
    catch (error) { showNotice(error.message, true); }
  });
  document.addEventListener('keydown', event => {
    if (['INPUT', 'SELECT', 'TEXTAREA', 'SUMMARY'].includes(event.target.tagName)) return;
    const index = topics.findIndex(t => t[0] === activeTopic);
    if (event.key === 'ArrowRight' && index < topics.length - 1) { activeTopic = topics[index + 1][0]; renderMain(true); }
    if (event.key === 'ArrowLeft' && index > 0) { activeTopic = topics[index - 1][0]; renderMain(true); }
    if (event.key === 'Escape') { $('settings-panel').hidden = true; $('settings-button').setAttribute('aria-expanded', 'false'); }
  });
  window.setup = function (component) {
    bridge = component;
    component.addEventListener('DataChanged', () => {
      const data = component.Data;
      if (data?.report) setReport(data.report);
      if (data?.notice !== undefined) showNotice(data.notice, Boolean(data.error));
    });
    if (component.Data?.report) setReport(component.Data.report);
    updateConnection();
  };
  window.CoursePresentation = { theoryCurve, getReport: () => report, getTopic: () => activeTopic };
  setReport(report);
}());

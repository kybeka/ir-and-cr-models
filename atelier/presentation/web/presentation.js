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
  function componentRows(model, maturity, row = -1) {
    const value = matrix => row < 0 ? matrix.reduce((sum, item) => sum + item[maturity], 0) / matrix.length : matrix[row][maturity];
    const rate = [model.rateConstant[maturity] * 1e4, ...model.stateNames.map((_, k) => value(model.rateByState[k]) * 1e4)];
    const premium = [value(model.premiumConstantBP), ...model.stateNames.map((_, k) => value(model.premiumByStateBP[k]))];
    return { rate, premium, rateTotal: rate.reduce((a, b) => a + b, 0), premiumTotal: premium.reduce((a, b) => a + b, 0) };
  }
  if (typeof document === 'undefined') {
    module.exports = { theoryCurve, componentRows };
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
    ['theory', 'Vasicek · theory'], ['factors', 'N-Factor · VAR'], ['premium', 'Term premium'], ['forecast', 'Curve forecast'], ['facts', 'Model checks']
  ];
  let report = JSON.parse($('course-data').textContent);
  let bridge = null;
  let requestId = 0;
  let noticeTimer = null;
  // Keep the comparison on the same model and maturity, even on offline file links.
  const [topic, query] = location.hash.slice(1).split('?');
  const selection = new URLSearchParams(query);
  let rateView = topic === 'vasicek-rolling' ? 1 : 0;
  let rateWeeks = 260, rateSpan = 0, rateIndex = null;
  let activeTopic = rateView ? 'vasicek' : topics.some(([id]) => id === topic) ? topic : 'overview';
  const model = report.models.findIndex(m => m.key === selection.get('model'));
  let modelIndex = model < 0 ? 1 : model;
  const years = Number(selection.get('years'));
  let maturityIndex = Math.max(0, report.sample.maturities.indexOf(report.sample.maturities.includes(years) ? years : 10));
  let forecastCase = selection.get('forecast') === 'latest' ? 'latest' : 'completed';
  let componentDateIndex = report.sample.dates.indexOf(selection.get('date'));
  if (selection.get('theme') === 'light') {
    document.documentElement.dataset.theme = 'light';
    $('theme-button').textContent = 'Dark view';
  }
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
    const bands = options.bands || [];
    const finite = series.flatMap(s => s.values).concat(bands.flatMap(b => b.lower.concat(b.upper))).filter(Number.isFinite);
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
    for (const b of bands) {
      const upper = b.upper.map((v, j) => `${j ? 'L' : 'M'}${X(xs[j]).toFixed(2)},${Y(v).toFixed(2)}`).join('');
      const lower = b.lower.map((v, j) => `L${X(xs[j]).toFixed(2)},${Y(v).toFixed(2)}`).reverse().join('');
      markup += `<path d="${upper}${lower}Z" fill="${b.color}" fill-opacity="${b.opacity || .2}" stroke="none"/>`;
    }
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
    return `<svg viewBox="0 0 ${width} ${height}" role="img" aria-label="${esc(options.label || 'Chart of the selected results')}" style="font:16px Public Sans, sans-serif;fill:${c['chart-text']}">${markup}</svg>${legend(series.concat(bands.filter(b => b.label).map(b => ({ label: b.label, color: b.color }))))}`;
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
  function stats(items) {
    return `<div class="stats-strip">${items.map(([label, value, meaning]) => `<div class="stat"><div class="stat-label">${label}</div><div class="stat-value">${value}</div><div class="stat-meaning">${meaning}</div></div>`).join('')}</div>`;
  }
  function chapter(number, title, lead) {
    return `<div class="chapter-number">${number} / ${String(topics.length).padStart(2, '0')}</div><h1>${title}</h1><p class="lead">${lead}</p>`;
  }
  function comparisonTable() {
    const best = Math.min(...report.models.map(m => m.yieldRMSE));
    return `<div class="table-wrap"><table><thead><tr><th>Model</th><th>All maturities · RMSE</th><th>${maturity(report.sample.maturities.at(-1))} · RMSE</th><th>Risk parameters estimated</th></tr></thead><tbody>${report.models.map(m => `<tr${m.yieldRMSE === best ? ' class="best"' : ''}><td>${esc(m.name)}</td><td>${bp(m.yieldRMSE)}</td><td>${bp(vector(m.maturityRMSE).at(-1))}</td><td>${vector(m.free).filter(Boolean).length + (m.stateFree ? vector(m.stateFree).filter(Boolean).length : 0)}</td></tr>`).join('')}</tbody></table></div>`;
  }
  function modelChoices() {
    return `<select id="model-choice" aria-label="Model">${report.models.map((m, i) => `<option value="${i}"${i === modelIndex ? ' selected' : ''}>${esc(m.name)}</option>`).join('')}</select>`;
  }
  function maturityChoices(id = 'maturity-choice', label = 'Maturity') {
    return `<select id="${esc(id)}" aria-label="${esc(label)}">${report.sample.maturities.map((m, i) => `<option value="${i}"${i === maturityIndex ? ' selected' : ''}>${maturity(m)}</option>`).join('')}</select>`;
  }
  function overview() {
    const c = colors(), s = report.sample, best = report.models.reduce((a, b) => a.yieldRMSE < b.yieldRMSE ? a : b);
    const x = s.maturities, observed = x.map((_, j) => mean(column(s.yields, j)) * 100);
    const series = [{ label: 'Observed curve', color: c.text, values: observed, dashed: true }, ...report.models.map((m, i) => ({ label: i === 0 ? 'Vasicek' : `${i + 1} states`, color: [c.amber, c.blue, c.sage][i], values: m.averageYield.map(v => v * 100) }))];
    const fitType = report.models[1].stateDependent ? 'State-dependent VAR risk prices' : report.settings.rolling ? 'Risk prices refitted each week' : 'Constant VAR risk prices';
    return chapter('01', 'Can a few factors explain the curve?', 'We start with Treasury yields, estimate how rates move, then price bonds. Every model uses the same sample and maturities.') +
      stats([['Matched pricing sample', `${s.pricingWeeks.toLocaleString()} weeks`, 'Friday end-of-period observations'], ['Yield maturities', `${s.maturities.length}`, `${maturity(s.maturities[0])} to ${maturity(s.maturities.at(-1))}`], ['Calibration', report.settings.rolling ? `${report.settings.windowWeeks}-week windows` : 'Full sample', fitType]]) +
      `<div class="chart-row"><div>${plot('Average yield curve', 'Annual yield · %', lineChart(x, series, { label: 'Observed average curve compared with all three fitted models' }), 'The curves show averages. The table measures the size of the errors week by week.')}</div><div><div class="section-head"><div><h2>How close is the fit?</h2><p>Lower root mean squared error (RMSE) means a closer fit.</p></div></div>${comparisonTable()}<p class="table-explainer">1 basis point (bp) = 0.01 percentage point. These errors describe the historical fit. Chapter 07 tests forecasts on later dates.</p></div></div>` +
      `<p class="takeaway"><strong>What we find:</strong> ${esc(best.name)} gives the lowest pricing RMSE under these settings. ${report.models[2].yieldRMSE > report.models[1].yieldRMSE ? 'Adding PC2 increases the pricing error in this sample.' : 'The forecast test shows how well each model predicts later yields.'}</p>` +
      `<details><summary>What stays the same, and what changes?</summary><div class="detail-body"><p>All three models use identical source days, maturities and yield targets. Vasicek uses only the short rate. The two-state VAR adds PC1; the three-state VAR adds PC2. Each model first estimates its own historical dynamics, then fits its selected risk prices.</p><p>The main PCA uses ${esc(report.pca.frequency.toLowerCase())} yield changes. The VAR separately uses PCA of weekly yield levels. With <strong>${esc(report.settings.riskSelection)}</strong>, ${report.settings.riskSelection === 'Level shock only' ? 'each VAR estimates PC1’s shock price and fixes the remaining prices at zero.' : 'every model estimates the prices of all its shocks.'}</p></div></details>`;
  }
  function pcaView() {
    const c = colors(), p = report.pca, names = ['PC1 · level', 'PC2 · slope', 'PC3 · curvature'];
    const lines = names.map((label, j) => ({ label, color: [c.blue, c.sage, c.plum][j], values: column(p.loadings, j) }));
    return chapter('02', 'Three ways the curve moves: level, slope, curvature', 'PCA finds combinations of yields that move together: a change in level, a change in slope, and a bend in the middle.') +
      stats([['PC1', pct(p.explained[0], 1), 'of variance in the selected yield changes'], ['First three PCs', pct(p.cumulative[2], 1), 'of the same total variance'], ['Input', `${p.frequency} changes`, `${p.inputCount.toLocaleString()} observations`]]) +
      `<div class="chart-row equal">${plot('What each factor looks like', 'PCA weight · unitless', lineChart(p.maturities, lines, { zero: true, label: 'PCA weights by maturity for level, slope and curvature' }))}${plot('How much each component explains', 'Share of variance · %', varianceChart())}</div>` +
      `<div class="explain-grid">${[['Level', 'Yields across maturities tend to move in the same direction.'], ['Slope', 'Short and long yields move differently, changing how steep the curve is.'], ['Curvature', 'Middle maturities move differently from the ends.']].map(([title, text], j) => `<div><div class="factor-title"><i class="factor-dot" style="--series:${[c.blue, c.sage, c.plum][j]}"></i>PC${j + 1} · ${title}</div><p>${text}</p></div>`).join('')}</div>` +
      spreadSection(c, p) +
      `<details><summary>Weights, scores and the PCA used in the VAR</summary><div class="detail-body"><div class="formula"><math display="block"><msub><mi>PC</mi><mrow><mi>k</mi><mo>,</mo><mi>t</mi></mrow></msub><mo>=</mo><msubsup><mi>w</mi><mi>k</mi><mi>⊤</mi></msubsup><mo>(</mo><msub><mi>y</mi><mi>t</mi></msub><mo>−</mo><mover><mi>y</mi><mo>¯</mo></mover><mo>)</mo></math></div><p>The weights come from the covariance of yield changes. The history below projects yield levels onto those same weights. Eigenvector signs are chosen consistently; changing every sign of one component leaves the PCA fit unchanged.</p><p>The VAR uses a separate weekly-level PCA on the matched pricing observations. Its PC1 explains ${pct(p.weeklyExplained[0], 1)} of weekly level variance. This is a different calculation from the variance percentages above.</p></div>${plot('Factor history using these weights', 'Percentage points', lineChart(p.historyDates, names.map((label, j) => ({ label, color: [c.blue, c.sage, c.plum][j], values: column(p.history, j) })), { label: 'Yield-level projections on the main PCA weights through time' }))}</details>`;
  }
  function rateControls() {
    if (!Array.isArray(report.rateWindows) || !report.rateWindows.length) return '<p class="fine-print">Export this sample again in MATLAB to view rolling estimates.</p>';
    const choices = ['Sample fit', 'Rolling window', 'Expanding window'];
    return `<div class="segmented rate-switch" role="group" aria-label="Estimation history">${choices.map((label,i) =>
      `<button type="button" class="seg-button" aria-pressed="${rateView === i}" data-rate-view="${i}">${label}</button>`).join('')}</div>`;
  }

  const parameters = [
    { key: 'rbar', title: 'Long-run rate · r̄', unit: 'Annual rate', color: 'accent', factor: 100, digits: 3 },
    { key: 'theta', title: 'Mean reversion · θ', unit: 'Gap closed per week', color: 'sage', factor: 100, digits: 4 },
    { key: 'sigma', title: 'Shock size · σ', unit: 'Weekly standard deviation', color: 'blue', factor: 10000, digits: 2 }
  ];
  function rateValue(p, value, digits = p.digits) {
    return Number.isFinite(value) ? num(value * p.factor,digits) + (p.key === 'sigma' ? ' bp' : '%') : '—';
  }

  function selectedHistory() {
    return report.rateWindows.find(w => rateView === 1 ? w.mode === 'Rolling' && w.weeks === rateWeeks : w.mode === 'Expanding');
  }

  const rateY = (value, low, high) => high === low ? 50 : 92 - 84 * (value - low) / (high - low);

  function rateHistory() {
    const rolling = rateView === 1, dates = report.sample.shortRateDates;
    const options = report.rateWindows.filter(w => w.mode === 'Rolling');
    if (!options.some(w => w.weeks === rateWeeks)) rateWeeks = options.filter(w => w.weeks <= 260).at(-1)?.weeks;
    const w = selectedHistory();
    if (!w || w.weeks > dates.length) return '<p class="empty-state">This sample needs at least 10 weeks.</p>';
    const first = Math.max(w.weeks - 1, rateSpan ? dates.length - rateSpan : 0);
    const weeks = dates.slice(first);
    const bounds = weeks.map(d => Date.parse(d));
    const X = i => weeks.length === 1 ? 100 : 100 * (bounds[i]-bounds[0]) / (bounds.at(-1)-bounds[0]);
    const windowChoices = options.map(o => `<option value="${Number(o.weeks)}" ${o.weeks === rateWeeks ? 'selected' : ''}>${Number(o.weeks)} weeks${o.weeks % 52 ? '' : ` · ${o.weeks/52}y`}</option>`).join('');
    const spanChoices = [[0,'All dates'],[260,'Last 5 years'],[52,'Last year'],[5,'Last 5 Fridays']].map(([n,label]) => `<option value="${n}" ${rateSpan===n?'selected':''}>${label}</option>`).join('');
    const controls = `<div class="controls-inline">
      ${rolling ? `<label>Window <select id="rate-weeks">${windowChoices}</select></label>` : ''}
      <label>Show <select id="rate-span">${spanChoices}</select></label>
      <span class="fine-print">${rolling ? 'Each Friday, one week drops out and a new one comes in.' : `Each Friday adds a week to the sample starting ${dateText(dates[0])}.`}</span></div>`;
    const count = w.capped.filter((flag,i) => i >= first && flag && Number.isFinite(w.rbar[i])).length;
    const traces = parameters.map(p => {
      const values = w[p.key].slice(first), ref = report.rate[p.key];
      const valid = values.filter(Number.isFinite);
      const low = Math.min(ref,...valid), high = Math.max(ref,...valid);
      const Y = v => rateY(v,low,high);
      let line = '', marks = '', drawing = false;
      for (let i=0; i<weeks.length; i++) {
        if (!Number.isFinite(values[i])) { drawing=false; continue; }
        const x = (X(i)*8).toFixed(2), y = Y(values[i]).toFixed(2);
        const gap = bounds[i]-bounds[i-1] > 7*86400000;
        line += `${drawing && !gap ? 'L':'M'}${x},${y}`;
        drawing=true;
        if (p.key==='rbar' && w.capped[first+i]) marks+=`<circle cx="${x}" cy="${y}" r="2.2" fill="var(--amber)"/>`;
        else if (weeks.length <= 12 || valid.length===1) marks+=`<circle cx="${x}" cy="${y}" r="3" fill="currentColor"/>`;
      }
      return `<div class="rate-row" data-low="${low}" data-high="${high}" style="--ink:var(--${p.color})">
        <div class="rate-meta"><h3>${p.title}</h3><strong id="estimate-${p.key}"></strong><small>${p.unit}</small></div>
        <div class="rate-graph"><div class="rate-scale"><span>${rateValue(p,high)}</span><span>${low===high ? '' : rateValue(p,low)}</span></div>
        <div class="rate-track"><svg viewBox="0 0 800 100" preserveAspectRatio="none" role="img" aria-label="${p.title} through time">
        <path d="M0 8 H800 M0 92 H800" stroke="var(--grid)" fill="none"/>
        <path d="M0 ${Y(ref)} H800" stroke="var(--muted)" stroke-dasharray="5 4" vector-effect="non-scaling-stroke" />
        <path d="${line}" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" vector-effect="non-scaling-stroke"/>${marks}</svg>
        <span class="rate-pointer"><i id="marker-${p.key}"></i></span></div></div></div>`;
    });
    const ticks = [...new Set([0,.25,.5,.75,1].map(f=>Math.round(f*(weeks.length-1))))].map(i=>{
      const label = weeks.length>220 ? weeks[i].slice(0,4) : weeks.length>40 ? dateText(weeks[i]).replace(/^\d+ /,'') : dateText(weeks[i]).replace(/ \d{4}$/,'');
      return `<span style="left:${X(i)}%">${esc(label)}</span>`;
    }).join('');
    const info = count ? ` · Orange dots mark capped fits (${count}). When θ is small, r̄ can jump.` : '';
    return `${controls}<div id="rate-history" class="plot">
      <div class="rate-date"><strong id="rate-period"></strong><span>Dashed lines show the full sample</span></div>
      ${traces.join('')}
      <div class="rate-scrub"><div class="rate-ticks">${ticks}</div>
      <input id="rate-index" type="range" min="${first}" max="${dates.length-1}" step="1" aria-label="Week ending" /></div>
      <div class="rate-caption"><span id="rate-status"></span><span>${esc(report.settings.estimator)}${info}</span></div></div>
      <p class="takeaway">Move the slider to compare the three estimates on the same Friday. The full sample still sets the bond prices and term premiums.</p>`;
  }

  function inspectFriday() {
    const slider = $('rate-index');
    if (!slider) return;
    const dates = report.sample.shortRateDates, i = Number(slider.value), first = Number(slider.min);
    const w = selectedHistory();
    rateIndex = i;
    const start = rateView===1 ? i-w.weeks+1 : 0;
    const percent = first===dates.length-1 ? 100 : 100*(Date.parse(dates[i])-Date.parse(dates[first]))/(Date.parse(dates.at(-1))-Date.parse(dates[first]));
    $('rate-history').style.setProperty('--cursor',`${percent}%`);
    $('rate-period').textContent = `${dateText(dates[start])} – ${dateText(dates[i])}`;
    slider.setAttribute('aria-valuetext',dateText(dates[i]));
    for (const p of parameters) {
      const value=w[p.key][i], dot=$('marker-'+p.key);
      $('estimate-'+p.key).textContent=rateValue(p,value);
      dot.hidden=!Number.isFinite(value);
      if (!dot.hidden) {
        const scale=dot.closest('.rate-row').dataset;
        dot.style.top=rateY(value,Number(scale.low),Number(scale.high))+'%';
      }
    }
    $('rate-status').textContent = !Number.isFinite(w.theta[i]) ? 'Too little variation or missing weeks.' :
      !Number.isFinite(w.rbar[i]) ? 'No stable long-run rate for this fit.' :
      `${i-start+1} observations${w.capped[i] ? ' · Persistence capped' : ''}`;
  }

  function vasicekView() {
    if (rateView) {
      return chapter('03', 'How stable are the Vasicek estimates?', 'Each Friday we refit the model using only the one-month rates available by then.') +
        rateControls() + rateHistory();
    }
    const c = colors(), r = report.rate, s = report.sample;
    const series = [{ label: 'Observed 1M rate', color: c.blue, values: s.shortRate.map(v => v * 100) }, { label: 'Estimated long-run rate', color: c.sage, values: s.shortRate.map(() => r.rbar * 100), dashed: true }];
    return chapter('03', 'Mean reversion of the short rate', 'The weekly model estimates how persistent the one-month rate is, where it tends to return, and the size of its unexpected movements.') +
      rateControls() +
      `<div class="formula"><math display="block"><msub><mi>r</mi><mrow><mi>t</mi><mo>+</mo><mn>1</mn></mrow></msub><mo>−</mo><msub><mi>r</mi><mi>t</mi></msub><mo>=</mo><mi>θ</mi><mo>(</mo><mover><mi>r</mi><mo>¯</mo></mover><mo>−</mo><msub><mi>r</mi><mi>t</mi></msub><mo>)</mo><mo>+</mo><mi>σ</mi><msub><mi>ε</mi><mrow><mi>t</mi><mo>+</mo><mn>1</mn></mrow></msub></math></div>` +
      stats([['Long-run rate · r̄', pct(r.rbar), 'Annual rate level; not multiplied by 52'], ['Weekly mean reversion · θ', num(r.theta, 6), `${num(r.theta * 100, 2)}% of the gap closed per week`], ['Weekly shock size · σ', bp(r.sigma * 1e4), 'Standard deviation, not variance'], ['Half-life', `${num(r.halfLifeYears, 1)} years`, 'Time for an expected gap to halve']]) +
      plot('The short rate and its estimated long-run level', 'Annual rate · %', lineChart(s.shortRateDates, series, { label: 'One-month weekly short rate and fitted long-run rate' })) +
      `<p class="takeaway"><strong>How to read it:</strong> a rate above r̄ is expected to fall; a rate below r̄ is expected to rise. A small θ means that this pull is slow. The unexpected weekly shock has standard deviation σ.</p>` +
      `<details><summary>From the regression to the parameters</summary><div class="detail-body"><div class="formula"><math display="block"><msub><mi>r</mi><mrow><mi>t</mi><mo>+</mo><mn>1</mn></mrow></msub><mo>=</mo><mi>a</mi><mo>+</mo><mi>b</mi><msub><mi>r</mi><mi>t</mi></msub><mo>+</mo><msub><mi>u</mi><mrow><mi>t</mi><mo>+</mo><mn>1</mn></mrow></msub><mspace width="2em"/><mi>θ</mi><mo>=</mo><mn>1</mn><mo>−</mo><mi>b</mi><mspace width="2em"/><mover><mi>r</mi><mo>¯</mo></mover><mo>=</mo><mfrac><mi>a</mi><mrow><mn>1</mn><mo>−</mo><mi>b</mi></mrow></mfrac></math></div><p>${report.settings.estimator === 'Anchored OLS' ? 'Anchored OLS fixes r̄ to the sample average and estimates the pull toward that level without a separate intercept.' : 'Plain OLS estimates both the intercept a and persistence b. A value of b close to one makes the long-run mean uncertain.'} Here a = ${num(r.intercept, 8)} and b = ${num(r.persistence, 7)}. ${r.capped ? `The original persistence was ${num(r.rawPersistence, 6)}; the selected stability cap was applied.` : 'The stability cap did not change this estimate.'}</p><div class="table-wrap small-table"><table><thead><tr><th>Parameter</th><th>Estimate</th><th>Standard error</th></tr></thead><tbody><tr><td>r̄ · annual rate</td><td>${pct(r.rbar, 4)}</td><td>${pct(r.standardErrors.rbar, 4)}</td></tr><tr><td>θ · weekly</td><td>${num(r.theta, 7)}</td><td>${num(r.standardErrors.theta, 7)}</td></tr><tr><td>σ · weekly shock</td><td>${bp(r.sigma * 1e4)}</td><td>${bp(r.standardErrors.sigma * 1e4)}</td></tr></tbody></table></div><p>Dividing θ by Δ and σ by √Δ gives approximate annual units: ${num(r.theta * 52, 4)} per year and ${num(r.sigma * Math.sqrt(52) * 100, 3)} percentage points per √year. This is a change of units, not a separate continuous-time calibration.</p><p>The fitted next-week rate RMSE is ${bp(r.rmseBP)}. Past-only forecast tests are available in the full workspace and are separate from this sample fit.</p></div></details>`;
  }
  function theoryView() {
    const fields = [['Kappa', 'κ · mean reversion / year', .02, 1, .01, 1], ['Rbar', 'r̄ · long-run rate, %', 0, 12, .1, 100], ['Sigma', 'σ · pp per √year', 0, 6, .1, 100], ['Lambda', 'λ · continuous-time risk price', -.15, .15, .005, 1]];
    return chapter('04', 'What does Vasicek theory predict?', 'These continuous-time Vasicek curves use chosen parameters, as in the lecture example. Move a control to see how the predicted curve changes. Nothing is estimated from data in this view.') +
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
    const [level, slope] = report.models.slice(1);
    const comparison = [level, slope].every(item => Number.isFinite(item.allShocksRMSE))
      ? `<p>When we estimate every constant risk price, the error for the short rate and PC1 goes from ${bp(level.yieldRMSE)} to ${bp(level.allShocksRMSE)}. With PC2 added, it goes from ${bp(slope.yieldRMSE)} to ${bp(slope.allShocksRMSE)}. ${slope.yieldRMSE > level.yieldRMSE && slope.allShocksRMSE > level.allShocksRMSE ? 'The model with PC2 still fits worse, so pricing only the level shock cannot explain the gap.' : ''}</p>` : '';
    return chapter('05', 'Does adding a factor improve the fit?', 'We first estimate how the short rate and the factors move together each week. We then keep those estimates fixed and fit the prices of risk to bond yields.') +
      `<div class="controls-inline"><label>Model ${modelChoices()}</label><label>History maturity ${maturityChoices()}</label></div>` +
      `<div class="formula"><math display="block"><msub><mi mathvariant="bold">X</mi><mrow><mi>t</mi><mo>+</mo><mn>1</mn></mrow></msub><mo>=</mo><mi mathvariant="bold">A</mi><mo>+</mo><mi mathvariant="bold">B</mi><msub><mi mathvariant="bold">X</mi><mi>t</mi></msub><mo>+</mo><msub><mi mathvariant="bold">u</mi><mrow><mi>t</mi><mo>+</mo><mn>1</mn></mrow></msub></math></div>` +
      `<div class="equation-key"><span>X contains ${esc(m.stateNames.map(name => name === 'ShortRate' ? 'the short rate' : name).join(', '))}</span><span>A: intercepts</span><span>B: persistence and links</span><span>Ω: shock covariance</span></div>` +
      stats([['States', `${m.stateNames.length}`, m.stateNames.map(name => name === 'ShortRate' ? 'r' : name).join(' + ')], ['Largest root magnitude', num(m.spectralRadius, 5), m.spectralRadius < 1 ? 'Below one: stable applied dynamics' : 'At or above one: unstable dynamics'], ['Yield RMSE', bp(m.yieldRMSE), 'Historical fit across the same maturities'], ['Risk-price model', m.stateDependent ? 'State dependent' : 'Constant', modelIndex === 0 ? 'Short-rate shock' : esc(report.settings.riskSelection)]]) +
      `<div class="chart-row equal">${plot('Average observed and model curves', 'Annual yield · %', lineChart(tau, series))}${plot(`${maturity(tau[maturityIndex])} yield through time`, 'Annual yield · %', lineChart(s.dates, [{ label: 'Observed yield', color: c.blue, values: column(s.yields, maturityIndex).map(v => v * 100) }, { label: 'Model yield', color: c.amber, values: column(m.modelYields, maturityIndex).map(v => v * 100) }], { label: 'Observed and fitted yield history at the selected maturity' }))}</div>` +
      `<p class="takeaway"><strong>PC1 tracks the level of the curve.</strong> Adding PC2 brings in the slope and changes the weekly dynamics we estimate. The pricing error ${slope.yieldRMSE > level.yieldRMSE ? 'rises' : slope.yieldRMSE < level.yieldRMSE ? 'falls' : 'stays the same'} from ${bp(level.yieldRMSE)} to ${bp(slope.yieldRMSE)}.</p>` +
      `<details><summary>How do the risk prices affect the fit?</summary><div class="detail-body">${comparison}<p>At each maturity, a constant price of risk shifts the bond intercept a<sub>n</sub>. The first step determines the weights b<sub>n</sub> on the rate and factors. State-dependent risk prices can also change those weights.</p><p>${m.capped ? 'The stability cap adjusted at least one root for the selected model.' : 'The stability cap left the selected model unchanged.'}</p></div></details>` +
      `<details><summary>Estimated coefficients and prices of risk</summary><div class="detail-body"><p>VAR(1) means one lag. It does not mean one factor. The shock order is short rate, PC1, PC2. With a lower-triangular Cholesky factor, later shocks represent variation left after the earlier shocks.</p>${coefficientTables(m)}<p>${m.stateDependent ? 'Capital Λ is diagonal and its selected slopes are estimated. The market prices of risk can therefore depend on today’s states.' : 'Capital Λ is zero in this baseline; risk prices do not depend on today’s states.'} ${report.settings.rolling ? `The ${report.settings.windowWeeks}-week windows refit the intercept λ⁰ while PCA, physical dynamics and Λ stay fixed.` : 'Pricing parameters are fitted over the whole sample.'} Lambda prices a standard-normal shock; it is not an interest-rate percentage.</p></div></details>` +
      riskPriceDetails(m) + forwardSection(m) +
      `<details><summary>How the models compare on the same observations</summary>${comparisonTable()}</details>` +
      ((report.settings.rolling || m.stateDependent) ? plot('Market prices of risk through time', 'Weekly shock-price convention', lineChart(s.dates, m.stateNames.map((label, j) => ({ label: `λ${j + 1} · ${label === 'ShortRate' ? 'short-rate shock' : label}`, color: [c.blue, c.sage, c.plum][j], values: m.appliedLambda.map(row => Array.isArray(row) ? row[j] : row) })).concat(m.stateNames.map((_, j) => ({ label: `Mean λ${j + 1}`, color: [c.blue, c.sage, c.plum][j], values: s.dates.map(() => vector(m.lambda)[j]), dashed: true }))), { label: report.settings.rolling ? 'Market prices of risk with rolling intercepts and dashed means' : 'State-dependent market prices of risk with dashed means' }), 'Historical calibration: PCA and physical dynamics use the fixed sample. Dashed lines are mean shock prices; state prices also change with today’s states.') : '');
  }
  function coefficientTables(m) {
    const names = m.stateNames.map(name => name === 'ShortRate' ? 'r' : name), K = names.length;
    const matrix = value => K === 1 ? [[Array.isArray(value) ? vector(value)[0] : value]] : value;
    const B = matrix(m.B), O = matrix(m.omega);
    return `<div class="table-wrap"><table><thead><tr><th>State / shock</th><th>A · decimal / week</th><th>Long-run state · % / pp</th><th>Mean λ</th><th>Risk price</th></tr></thead><tbody>${names.map((name, j) => `<tr><td>${esc(name)}</td><td>${num(vector(m.A)[j], 7)}</td><td>${num(vector(m.meanState)[j] * 100, 3)}</td><td>${num(vector(m.lambda)[j], 5)}</td><td>${vector(m.free)[j] ? 'Estimated' : 'Fixed at zero'}</td></tr>`).join('')}</tbody></table></div><div class="chart-row equal"><div><h3>Transition B · unitless</h3><div class="table-wrap"><table><thead><tr><th>Next state</th>${names.map(name => `<th>${esc(name)} now</th>`).join('')}</tr></thead><tbody>${B.map((row, j) => `<tr><td>${names[j]}</td>${row.map(v => `<td>${num(v, 5)}</td>`).join('')}</tr>`).join('')}</tbody></table></div></div><div><h3>Shock covariance Ω · bp² / week</h3><div class="table-wrap"><table><thead><tr><th>State</th>${names.map(name => `<th>${esc(name)}</th>`).join('')}</tr></thead><tbody>${O.map((row, j) => `<tr><td>${names[j]}</td>${row.map(v => `<td>${num(v * 1e8, 2)}</td>`).join('')}</tr>`).join('')}</tbody></table></div></div></div>`;
  }
  function dateChoices() {
    return `<select id="component-date" aria-label="Breakdown date"><option value="-1"${componentDateIndex < 0 ? ' selected' : ''}>Sample average</option>${report.sample.dates.map((date, i) => `<option value="${i}"${i === componentDateIndex ? ' selected' : ''}>${dateText(date)}</option>`).join('')}</select>`;
  }
  function selectedValue(matrix, j) {
    return componentDateIndex < 0 ? mean(column(matrix, j)) : matrix[componentDateIndex][j];
  }
  function riskPriceDetails(m) {
    if (m.statePrices == null) return '<p>This saved run uses constant risk prices. Estimate a new run for the full handout controls.</p>';
    const names = m.stateNames.map(n => n === 'ShortRate' ? 'r' : n), K = names.length;
    const L = K === 1 ? [[Number(m.statePrices)]] : m.statePrices;
    const rows = names.map((name, j) => `<tr><td>${esc(name)} shock</td><td>${num(vector(m.lambda0)[j], 6)}</td><td>${num(L[j][j], 4)}</td><td>${vector(m.free)[j] ? 'Estimated' : 'Fixed'}</td><td>${vector(m.stateFree)[j] ? 'Estimated' : 'Fixed'}</td></tr>`).join('');
    return `<details><summary>Handout (10)–(12): risk prices and the bond recursion</summary><div class="detail-body"><div class="formula"><math display="block"><msub><mi>λ</mi><mi>t</mi></msub><mo>=</mo><msup><mi>λ</mi><mn>0</mn></msup><mo>+</mo><mi>Λ</mi><msub><mi>X</mi><mi>t</mi></msub><mspace width="2em"/><mi>Λ</mi><mo>=</mo><mi>diag</mi><mo>(</mo><msub><mi>ℓ</mi><mn>1</mn></msub><mo>,</mo><mo>…</mo><mo>,</mo><msub><mi>ℓ</mi><mi>K</mi></msub><mo>)</mo></math></div><p>${m.stateDependent ? 'Each selected shock price has an intercept and a slope on its own state. The physical rate dynamics are held fixed while these pricing parameters are fitted.' : 'The baseline sets every state slope to zero. Choose State dependent in Sample & method to fit the diagonal version of the handout.'} Vasicek retains the constant-price specification in section 2.</p><p>The pricing dynamics are A − Σλ⁰ and B − ΣΛ. Their largest root magnitude is ${num(m.pricingRadius, 5)}. No additional cap is applied to the pricing roots. A finite-maturity price can exist even when these pricing dynamics are not stationary.</p><div class="formula"><math display="block"><msub><mi>b</mi><mrow><mi>n</mi><mo>+</mo><mn>1</mn></mrow></msub><mo>=</mo><msup><mrow><mo>(</mo><mi>B</mi><mo>−</mo><mi>ΣΛ</mi><mo>)</mo></mrow><mi>⊤</mi></msup><msub><mi>b</mi><mi>n</mi></msub><mo>−</mo><msub><mi>e</mi><mn>1</mn></msub><mi>Δ</mi></math></div><div class="formula"><math display="block"><msub><mi>a</mi><mrow><mi>n</mi><mo>+</mo><mn>1</mn></mrow></msub><mo>=</mo><msub><mi>a</mi><mi>n</mi></msub><mo>+</mo><msubsup><mi>b</mi><mi>n</mi><mi>⊤</mi></msubsup><mo>(</mo><mi>A</mi><mo>−</mo><mi>Σ</mi><msup><mi>λ</mi><mn>0</mn></msup><mo>)</mo><mo>+</mo><mfrac><mn>1</mn><mn>2</mn></mfrac><msubsup><mi>b</mi><mi>n</mi><mi>⊤</mi></msubsup><mi>Ω</mi><msub><mi>b</mi><mi>n</mi></msub></math></div><p>Here A and B are the fitted VAR intercept and transition; the handout calls them μ and Φ. Lower-case aₙ and bₙ are bond coefficients. The recursion starts at a₀ = 0, b₀ = 0, so a₁ = 0 and b₁ = −e₁Δ.</p><p>λ⁰ prices one standard-normal weekly shock. Each diagonal slope multiplies a state expressed as an annual decimal. Slopes and risk prices are not interest-rate percentages.</p></div><div class="table-wrap"><table><thead><tr><th>Shock</th><th>λ⁰</th><th>Λ diagonal</th><th>λ⁰ choice</th><th>Slope choice</th></tr></thead><tbody>${rows}</tbody></table></div></details>`;
  }
  function stateBreakdown(m) {
    if (!m.rateByState || !m.premiumByStateBP) return '<p class="fine-print">This saved run predates the individual-factor breakdown. Estimate a new run to add it.</p>';
    const j = maturityIndex;
    const { rate, premium } = componentRows(m, j, componentDateIndex);
    const names = ['Constant', ...m.stateNames.map(n => n === 'ShortRate' ? 'Short-rate state' : n)];
    const totalR = rate.reduce((a, b) => a + b, 0), totalP = premium.reduce((a, b) => a + b, 0);
    return `<details><summary>Handout 3.3: contribution of each state</summary><div class="detail-body"><div class="controls-inline"><label>Date ${dateChoices()}</label><label>Maturity ${maturityChoices('component-maturity', 'Breakdown maturity')}</label></div><p>These are contributions of today’s states. They differ from the attribution by priced shocks below. Each column includes a constant and one contribution per state.</p><div class="formula"><math display="block"><mi>q</mi><mo>=</mo><msub><mi>C</mi><mrow><mi>q</mi><mo>,</mo><mn>0</mn></mrow></msub><mo>+</mo><munderover><mo>∑</mo><mrow><mi>i</mi><mo>=</mo><mn>1</mn></mrow><mi>K</mi></munderover><msub><mi>C</mi><mrow><mi>q</mi><mo>,</mo><mi>i</mi></mrow></msub><mspace width="2em"/><mi>TP</mi><mo>=</mo><msub><mi>C</mi><mn>0</mn></msub><mo>+</mo><munderover><mo>∑</mo><mrow><mi>i</mi><mo>=</mo><mn>1</mn></mrow><mi>K</mi></munderover><msub><mi>C</mi><mi>i</mi></msub></math></div><p>At ${maturity(report.sample.maturities[j])}: ${pct(totalR / 1e4)} rate component + ${bp(totalP)} premium = ${pct((totalR + totalP) / 1e4)} model yield. ${!m.stateDependent ? 'With capital Λ = 0, the premium’s state contributions are zero: its entire value sits in the constant.' : 'With nonzero Λ, the state contributions to the premium can change over time.'}</p></div><div class="table-wrap"><table><thead><tr><th>Contribution</th><th>Rate · annual bp</th><th>Premium · annual bp</th><th>Combined · annual bp</th></tr></thead><tbody>${names.map((name, i) => `<tr><td>${esc(name)}</td><td>${num(rate[i], 2)}</td><td>${num(premium[i], 2)}</td><td>${num(rate[i] + premium[i], 2)}</td></tr>`).join('')}<tr class="best"><td>Total</td><td>${num(totalR, 2)}</td><td>${num(totalP, 2)}</td><td>${num(totalR + totalP, 2)}</td></tr></tbody></table></div><div class="detail-body"><p>The physical coefficients α and β come from setting both λ⁰ and Λ to zero, with τ = nΔ.</p><div class="formula"><math display="block"><msub><mi>C</mi><mrow><mi>q</mi><mo>,</mo><mn>0</mn></mrow></msub><mo>=</mo><mo>−</mo><mfrac><msub><mi>α</mi><mi>n</mi></msub><mi>τ</mi></mfrac><mspace width="2em"/><msub><mi>C</mi><mrow><mi>q</mi><mo>,</mo><mi>i</mi></mrow></msub><mo>=</mo><mo>−</mo><mfrac><mrow><msub><mi>β</mi><mrow><mi>n</mi><mo>,</mo><mi>i</mi></mrow></msub><msub><mi>X</mi><mi>i</mi></msub></mrow><mi>τ</mi></mfrac></math></div><div class="formula"><math display="block"><msub><mi>C</mi><mn>0</mn></msub><mo>=</mo><mfrac><mrow><msub><mi>α</mi><mi>n</mi></msub><mo>−</mo><msub><mi>a</mi><mi>n</mi></msub></mrow><mi>τ</mi></mfrac><mspace width="2em"/><msub><mi>C</mi><mi>i</mi></msub><mo>=</mo><mfrac><mrow><mo>(</mo><msub><mi>β</mi><mrow><mi>n</mi><mo>,</mo><mi>i</mi></mrow></msub><mo>−</mo><msub><mi>b</mi><mrow><mi>n</mi><mo>,</mo><mi>i</mi></mrow></msub><mo>)</mo><msub><mi>X</mi><mi>i</mi></msub></mrow><mi>τ</mi></mfrac></math></div></div></details>`;
  }
  function forwardSection(m) {
    if (!m.forwardRates) return '';
    const c = colors(), tau = report.sample.maturities;
    const forward = tau.map((_, j) => selectedValue(m.forwardRates, j));
    const spot = tau.map((_, j) => selectedValue(m.modelYields, j));
    return `<details><summary>Bond prices and one-week forward rates</summary><div class="detail-body"><div class="controls-inline"><label>Date ${dateChoices()}</label></div><p>The forward ending at τ is the annual rate for the last week, from τ − Δ to τ. It differs from the average rate over the bond’s whole life.</p><div class="formula"><math display="block"><msubsup><mi>f</mi><mi>t</mi><mi>n</mi></msubsup><mo>=</mo><mo>−</mo><mfrac><mrow><mo>ln</mo><msubsup><mi>P</mi><mi>t</mi><mi>n</mi></msubsup><mo>−</mo><mo>ln</mo><msubsup><mi>P</mi><mi>t</mi><mrow><mi>n</mi><mo>−</mo><mn>1</mn></mrow></msubsup></mrow><mi>Δ</mi></mfrac><mo>=</mo><mi>n</mi><msubsup><mi>y</mi><mi>t</mi><mi>n</mi></msubsup><mo>−</mo><mo>(</mo><mi>n</mi><mo>−</mo><mn>1</mn><mo>)</mo><msubsup><mi>y</mi><mi>t</mi><mrow><mi>n</mi><mo>−</mo><mn>1</mn></mrow></msubsup></math></div>${plot('Whole-life yield and last-week forward', 'Annual rate · %', lineChart(tau, [{ label: 'Model yield', color: c.amber, values: spot.map(v => v * 100) }, { label: 'One-week forward', color: c.sage, values: forward.map(v => v * 100) }]))}</div><div class="table-wrap"><table><thead><tr><th>End maturity</th><th>Forward starts · years</th><th>Yield · %</th><th>Forward · %</th><th>Bond price per 1 face value</th></tr></thead><tbody>${tau.map((t, j) => { const prices = column(m.modelYields, j).map(v => Math.exp(-t * v)); const price = componentDateIndex < 0 ? mean(prices) : prices[componentDateIndex]; return `<tr><td>${maturity(t)}</td><td>${num(t - report.sample.delta, 4)}</td><td>${num(spot[j] * 100, 3)}</td><td>${num(forward[j] * 100, 3)}</td><td>${num(price, 5)}</td></tr>`; }).join('')}</tbody></table></div></details>`;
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
      `<details><summary>Why is the rate component different from the average expected rate?</summary><div class="detail-body"><p>Bond prices depend on the exponential of future rates. Averaging those discounted prices and then taking a logarithm differs from simply averaging the expected rates. The Gaussian uncertainty adjustment bridges the two.</p><p>At this maturity: average expected short rate ${pct(m.averageExpected[j])}, minus uncertainty adjustment ${bp((m.averageExpected[j] - m.averageRateComponent[j]) * 1e4)}, plus risk premium ${bp(m.averagePremiumBP[j])}, gives model yield ${pct(m.averageYield[j])}.</p><p>${m.stateDependent ? 'With nonzero capital Λ, the exact premium can change with today’s states even without rolling windows.' : report.settings.rolling ? 'With rolling intercepts, the premium changes with each fitted window.' : 'With a constant risk-price vector and capital Λ = 0, the exact premium is constant through time at a given maturity. It can still differ across maturities.'}</p></div></details>` +
      `<details><summary>Values by maturity</summary><div class="table-wrap"><table><thead><tr><th>Maturity</th><th>Observed · %</th><th>Model · %</th><th>Rate component · %</th><th>Premium · bp</th><th>Fit gap · bp</th></tr></thead><tbody>${tau.map((t, k) => { const observed = mean(column(s.yields, k)); return `<tr><td>${maturity(t)}</td><td>${num(observed * 100)}</td><td>${num(m.averageYield[k] * 100)}</td><td>${num(m.averageRateComponent[k] * 100)}</td><td>${num(m.averagePremiumBP[k], 1)}</td><td>${num((observed - m.averageYield[k]) * 1e4, 1)}</td></tr>`; }).join('')}</tbody></table></div></details>` +
      stateBreakdown(m) +
      `<details><summary>Which priced shocks make up the premium?</summary><div class="detail-body"><p>${m.stateDependent ? 'Each contribution averages the extra premium from introducing that priced shock across all possible inclusion orders (Shapley attribution). This includes changes in bond loadings from Λ.' : 'Each contribution is a constant shock price multiplied by the bond’s sensitivity to that price.'} Contributions add to the total premium. The Cholesky shock order still affects what each shock represents; this is different from the handout’s state breakdown above.</p></div>${premiumAttribution(m, tau)}</details>` +
      `<details><summary>Yield volatility across maturities</summary><div class="detail-body"><p>These Gaussian models have a fixed shock covariance. Their conditional volatility does not move with the state, but it can vary by bond maturity. This curve is not a stochastic-volatility model.</p></div>${plot('Size of an unexpected weekly yield movement', 'Standard deviation · bp / week', lineChart(tau, [{ label: 'Model yield shock', color: c.blue, values: vector(m.volatilityBP) }]))}</details>`;
  }
  function premiumAttribution(model, tau) {
    const components = model.stateNames.length === 1 ? vector(model.averagePremiumByShockBP).map(value => [value]) : model.averagePremiumByShockBP;
    return `<div class="table-wrap"><table><thead><tr><th>Maturity</th>${model.stateNames.map((name, k) => `<th>λ${k + 1} · ${esc(name === 'ShortRate' ? 'short-rate shock' : name)} · bp</th>`).join('')}<th>Total · bp</th></tr></thead><tbody>${tau.map((t, j) => `<tr><td>${maturity(t)}</td>${components[j].map(value => `<td>${num(value, 1)}</td>`).join('')}<td>${num(model.averagePremiumBP[j], 1)}</td></tr>`).join('')}</tbody></table></div>`;
  }
  function spreadSection(c, p) {
    const sp = p.spreads;
    if (!sp) return '';
    const z = v => { const m = mean(v), s = Math.sqrt(mean(v.map(x => (x - m) ** 2))) || 1; return v.map(x => (x - m) / s); };
    const hues = [c.blue, c.sage, c.plum];
    const rows = sp.factors.map((f, j) => `<tr><td>${esc(f)}</td><td>${esc(sp.names[j])}</td><td>${num(sp.correlation[j], 2)}</td></tr>`).join('');
    const charts = sp.factors.map((f, j) => {
      const sign = sp.correlation[j] < 0 ? -1 : 1;
      return plot(`${f} and the ${sp.names[j].charAt(0).toLowerCase()}${sp.names[j].slice(1)}`, 'Standardised units', lineChart(sp.dates, [
        { label: f, color: hues[j], values: z(column(sp.scores, j)) },
        { label: `${sign < 0 ? '−1 × ' : ''}${sp.names[j]}`, color: c.amber, values: z(column(sp.measures, j).map(v => sign * v)), dashed: true }
      ], { label: `${f} against ${sp.names[j]}` }));
    }).join('');
    return `<div class="table-wrap small-table"><table><thead><tr><th>Factor</th><th>Familiar curve measure</th><th>Correlation</th></tr></thead><tbody>${rows}</tbody></table></div>` +
      `<p class="takeaway"><strong>Economic reading:</strong> each factor tracks a curve measure that is already quoted in markets. A negative correlation only reflects the sign chosen for that eigenvector; it does not change the factor’s meaning.</p>` +
      `<details><summary>Factors next to the familiar measures</summary><div class="detail-body"><p>Each factor history projects yield levels onto the main PCA weights. Both lines are standardised to mean zero and unit standard deviation; a measure with a negative correlation is multiplied by −1 so the two lines can be compared. The correlations use the full daily history.</p></div>${charts}</details>`;
  }
  function scatterChart(xv, yv, options = {}) {
    if (xv.length < 2) return '<p class="empty-state">Use a longer sample to compare rate levels and volatility.</p>';
    const c = colors(), width = 640, height = 290, p = { left: 60, right: 20, top: 18, bottom: 48 };
    const xmin = Math.min(0, ...xv), xmax = Math.max(...xv) * 1.05;
    const ymin = 0, ymax = Math.max(...yv, options.hline ?? 0) * 1.1;
    const X = v => p.left + (v - xmin) / (xmax - xmin || 1) * (width - p.left - p.right);
    const Y = v => height - p.bottom - (v - ymin) / (ymax - ymin || 1) * (height - p.top - p.bottom);
    let m = '';
    for (let j = 0; j < 5; j++) {
      const v = ymin + (ymax - ymin) * j / 4, xv2 = xmin + (xmax - xmin) * j / 4;
      m += `<line x1="${p.left}" x2="${width - p.right}" y1="${Y(v)}" y2="${Y(v)}" stroke="${c.grid}"/><text x="${p.left - 12}" y="${Y(v) + 4}" text-anchor="end">${num(v, 0)}</text>`;
      m += `<text x="${X(xv2)}" y="${height - 22}" text-anchor="middle">${num(xv2, 1)}</text>`;
    }
    xv.forEach((x, j) => { m += `<circle cx="${X(x).toFixed(2)}" cy="${Y(yv[j]).toFixed(2)}" r="4" fill="${options.color || c.blue}" fill-opacity=".72"/>`; });
    if (Number.isFinite(options.hline)) m += `<line x1="${p.left}" x2="${width - p.right}" y1="${Y(options.hline)}" y2="${Y(options.hline)}" stroke="${c.amber}" stroke-width="2" stroke-dasharray="6 5"/>`;
    m += `<text x="${(width + p.left - p.right) / 2}" y="${height - 2}" text-anchor="middle">${esc(options.xLabel || '')}</text>`;
    const keys = [{ label: options.pointLabel || 'Observations', color: options.color || c.blue }];
    if (Number.isFinite(options.hline)) keys.push({ label: options.hlineLabel || 'Reference', color: c.amber, dashed: true });
    return `<svg viewBox="0 0 ${width} ${height}" role="img" aria-label="${esc(options.label || 'Scatter chart')}" style="font:16px Public Sans,sans-serif;fill:${c['chart-text']}">${m}</svg>${legend(keys)}`;
  }
  function forecastView() {
    const c = colors(), f = report.forecast;
    const heading = chapter('07', 'Can the model forecast the curve?', 'Fit the model on the first part of the sample, freeze it, and compare its predictions with later observed yields.');
    if (!f?.available) return heading + `<p class="empty-state">${esc(f?.message || 'This saved run predates the curve test. Estimate a new run in MATLAB to add it.')}</p>`;
    const x = vector(f.maturities), m = f.models[modelIndex], j = maturityIndex, h = f.horizonWeeks;
    const completed = forecastCase === 'completed';
    const sd = vector(completed ? m.sd : m.latestSD).map(v => v * 100);
    const expected = vector(completed ? m.completedExpected : m.latestExpected).map(v => v * 100);
    const start = vector(completed ? f.completedStart : f.latestObserved).map(v => v * 100);
    const series = [{ label: `${dateText(completed ? f.completedOrigin : f.latestDate)} · observed`, color: c.text, values: start, dashed: true },
      { label: `Expected ${h} weeks later`, color: c.blue, values: expected }];
    if (completed) series.push({ label: `${dateText(f.completedTarget)} · what happened`, color: c.amber, values: vector(f.completedRealized).map(v => v * 100) });
    const band = { color: c.blue, lower: expected.map((v, k) => v - sd[k]), upper: expected.map((v, k) => v + sd[k]) };
    const rmse = vector(m.rmseBP), walk = vector(m.randomWalkBP), coverage = vector(m.coverageObserved)[j];
    const wins = rmse.filter((v, k) => v < walk[k]).length;
    const errors = f.models.map((mm, i) => ({ label: mm.name, color: [c.amber, c.blue, c.sage][i], values: vector(mm.rmseBP) }))
      .concat({ label: 'No change in yields', color: c.text, values: walk, dashed: true });
    const pathExpected = column(m.pathExpected, j).map(v => v * 100), pathSD = vector(m.sd)[j] * 100;
    const history = lineChart(f.pathDates, [{ label: 'Observed yield', color: c.text, values: column(f.pathObserved, j).map(v => v * 100) },
      { label: `Prediction from ${h} weeks earlier`, color: c.blue, values: pathExpected, width: 1.6 }],
      { bands: [{ color: c.blue, opacity: .16, lower: pathExpected.map(v => v - pathSD), upper: pathExpected.map(v => v + pathSD) }], label: 'Held-out observed yield and its past-only prediction' });
    return heading +
      `<p class="method-note"><strong>Past-only test:</strong> PCA, rate dynamics and risk prices were learned from ${dateText(f.trainingFrom)} to ${dateText(f.trainingTo)}, then held fixed. Every scored outcome comes later. Rolling pricing is off in this test.</p>` +
      `<div class="controls-inline"><label>Model ${modelChoices()}</label><label>Curve<select id="forecast-case" aria-label="Forecast"><option value="completed"${completed ? ' selected' : ''}>Last completed test prediction</option><option value="latest"${completed ? '' : ' selected'}>Latest fitted model · future curve</option></select></label><label>Maturity ${maturityChoices()}</label></div>` +
      (!completed ? `<p class="fine-print">This future curve uses the latest full-sample fit through ${dateText(f.latestDate)}, rather than the older frozen training fit. Its target is ${dateText(f.latestTarget)}. Historical scores below still refer to the past-only test.</p>` : '') +
      stats([[`${maturity(x[j])} · observed yields inside band`, pct(coverage, 0), `${pct(f.nominalCoverage, 0)} is the model’s nominal ±1 standard-deviation coverage`], ['Better than no change', `${wins} of ${x.length}`, 'maturities in the held-out test; no claim of statistical significance'], [`${maturity(x[j])} · test RMSE`, bp(rmse[j]), `no-change prediction: ${bp(walk[j])}`]]) +
      `<div class="chart-row equal">${plot(completed ? 'The prediction and the later curve' : 'Expected future curve from the latest fit', 'Annual yield · %', lineChart(x, series, { bands: [band], label: 'Expected curve with a pointwise one-standard-deviation band' }), 'The shaded band covers model uncertainty at each maturity separately; it is not a band for the whole curve jointly.')}${plot(`${h}-week prediction errors · unseen outcomes`, 'RMSE · bp', lineChart(x, errors))}</div>` +
      plot(`${maturity(x[j])} predictions over the test period`, 'Annual yield · %', history) +
      `<p class="takeaway"><strong>What this test says:</strong> ${esc(m.name)} ${wins ? `has lower RMSE than no change at ${wins} of ${x.length} maturities.` : 'does not beat keeping yields unchanged at any displayed maturity.'} At ${maturity(x[j])}, actual yields fall inside the band ${pct(coverage, 0)} of the time. The band excludes parameter uncertainty and the model’s remaining pricing error.</p>` +
      `<details><summary>Calculation and results by maturity</summary><div class="detail-body"><div class="formula"><math display="block"><mi>E</mi><mo>[</mo><msub><mi>X</mi><mrow><mi>t</mi><mo>+</mo><mi>h</mi></mrow></msub><mo>]</mo><mo>=</mo><msup><mi>B</mi><mi>h</mi></msup><msub><mi>X</mi><mi>t</mi></msub><mo>+</mo><munderover><mo>∑</mo><mrow><mi>j</mi><mo>=</mo><mn>0</mn></mrow><mrow><mi>h</mi><mo>−</mo><mn>1</mn></mrow></munderover><msup><mi>B</mi><mi>j</mi></msup><mi>A</mi></math></div><p>The state covariance is the sum of BʲΩ(Bʲ)ᵀ over the same h steps. Applying the affine bond-yield formula gives the expected yield and its standard deviation. The no-change comparison uses exactly the same dates and maturities.</p><p>The extra model-yield coverage below is a diagnostic of fitted state dynamics. It is separate from coverage of actual market yields, which is the headline above. The latest future curve freezes any rolling risk-price intercept at its last known value.</p></div><div class="table-wrap"><table><thead><tr><th>Maturity</th><th>Test band · ± bp</th><th>Test RMSE · bp</th><th>No change · bp</th><th>Bias · bp</th><th>Inside band · actual</th><th>Inside band · fitted model</th></tr></thead><tbody>${x.map((t, k) => `<tr><td>${maturity(t)}</td><td>${num(vector(m.sd)[k] * 1e4, 1)}</td><td>${num(rmse[k], 1)}</td><td>${num(walk[k], 1)}</td><td>${num(vector(m.biasBP)[k], 1)}</td><td>${pct(vector(m.coverageObserved)[k], 0)}</td><td>${pct(vector(m.coverageModel)[k], 0)}</td></tr>`).join('')}</tbody></table></div></details>`;
  }
  function factsView() {
    if (!report.facts) return chapter('08', 'Does the model match the data?', 'Compare how yields move in the data and in each model.') + '<p class="empty-state">This saved run predates these checks. Estimate a new run to add them.</p>';
    const c = colors(), s = report.facts, x = vector(s.maturities), d = s.data, L = s.levelEffect, palette = [c.amber, c.blue, c.sage];
    const lines = key => [{ label: 'Data', color: c.text, values: vector(d[key]), dashed: true }]
      .concat(s.models.map((m, i) => ({ label: m.name, color: palette[i], values: vector(m[key]) })));
    const last = x.length - 1, two = x.indexOf(2);
    const pairs = [[0, last], [two, last], [0, two]].filter(([i, k]) => i >= 0 && k >= 0 && i !== k);
    const vol = vector(d.changeVolBP), humped = vol[0] < Math.max(...vol);
    return chapter('08', 'Does the model match the data?', 'Compare how long rate movements last, how maturities move together, and how much yields vary. Both sides use total weekly changes, including the predictable part.') +
      `<div class="chart-row equal">${plot('Volatility of weekly yield changes', 'Standard deviation · bp / week', lineChart(x, lines('changeVolBP'), { label: 'Volatility of weekly yield changes, data and models' }))}${plot('Volatility of yield levels', 'Standard deviation · pp', lineChart(x, lines('levelSDpp'), { label: 'Standard deviation of yield levels, data and models' }))}</div>` +
      `<div class="table-wrap"><table><thead><tr><th>Moment</th><th>Data</th>${s.models.map(m => `<th>${esc(m.name)}</th>`).join('')}</tr></thead><tbody>` +
      pairs.map(([i, k]) => `<tr><td>Correlation of weekly changes · ${maturity(x[i])} and ${maturity(x[k])}</td><td>${num(d.changeCorrelation[i][k])}</td>${s.models.map(m => `<td>${num(m.changeCorrelation[i][k])}</td>`).join('')}</tr>`).join('') +
      [0, last].map(i => `<tr><td>Weekly persistence · ${maturity(x[i])}</td><td>${num(vector(d.persistence)[i], 4)}</td>${s.models.map(m => `<td>${num(vector(m.persistence)[i], 4)}</td>`).join('')}</tr>`).join('') +
      `</tbody></table></div>` +
      `<p class="takeaway"><strong>What we find:</strong> The models produce persistent yields, but their volatility and correlations need checking against the data. A one-factor Vasicek model makes all yields move together, with correlation ${num(s.models[0].changeCorrelation[0][last])}; in the data, weekly changes of ${maturity(x[0])} and ${maturity(x[last])} yields have correlation ${num(d.changeCorrelation[0][last])}. Extra factors allow correlations below one, although some pairs still differ substantially from the data. ${humped ? 'In this sample the volatility of weekly changes is humped rather than falling: this is consistent with the long periods of very low short rates in this sample.' : ''}</p>` +
      plot('Level effect · short-rate volatility against its level', 'Volatility · bp / week', scatterChart(vector(L.levelPct), vector(L.volBP), { xLabel: 'Average one-month rate in the block · %', pointLabel: `${L.blockWeeks}-week block`, hline: L.vasicekChangeVolBP ?? L.vasicekVolBP, hlineLabel: 'Vasicek total weekly-change SD', label: 'Short-rate volatility against the short-rate level' }), `Each point is one non-overlapping ${L.blockWeeks}-week block of the weekly one-month rate. Correlation between level and volatility: ${num(L.correlation)}.`) +
      `<p class="takeaway"><strong>Why this matters:</strong> when the one-month rate was below 1%, its average block standard deviation was ${bp(L.lowRateMeanVolBP)}; above 1%, ${bp(L.highRateMeanVolBP)}. Gaussian models such as Vasicek and the VARs use fixed shock covariance; Vasicek’s total weekly-change standard deviation is ${bp(L.vasicekChangeVolBP ?? L.vasicekVolBP)}. This pattern motivates studying models with changing volatility (Chapter II.5), which this project does not estimate.</p>` +
      `<details><summary>How the model moments are computed</summary><div class="detail-body"><p>With X<sub>t+1</sub> = A + BX<sub>t</sub> + ε<sub>t+1</sub>, Var(ε) = Ω, and yield loadings b<sub>n</sub> = −B<sub>n</sub>/(nΔ): total weekly state-change covariance is D = (B − I)S(B − I)<sup>⊤</sup> + Ω. Weekly yield-change volatility is √(b<sub>n</sub><sup>⊤</sup>Db<sub>n</sub>), and correlation uses b<sub>i</sub><sup>⊤</sup>Db<sub>j</sub> divided by both change volatilities, the level volatility is √(b<sub>n</sub><sup>⊤</sup>Sb<sub>n</sub>) with S = BSB<sup>⊤</sup> + Ω, and the persistence is b<sub>n</sub><sup>⊤</sup>BSb<sub>n</sub> / b<sub>n</sub><sup>⊤</sup>Sb<sub>n</sub>.</p><p>Data moments use ${d.pairs.toLocaleString()} pairs of consecutive weekly observations. Very persistent samples make level volatilities imprecise, so compare their shape across maturities rather than their exact size.</p></div></details>`;
  }
  function renderMain(focus = false) {
    const expanded = focus ? [] : [...$('main').querySelectorAll('details[open]')].map(item => item.querySelector('summary')?.textContent);
    const views = { overview, pca: pcaView, vasicek: vasicekView, theory: theoryView, factors: factorsView, premium: premiumView, forecast: forecastView, facts: factsView };
    const index = topics.findIndex(t => t[0] === activeTopic), next = topics[index + 1];
    $('main').innerHTML = views[activeTopic]() + `<div class="next-row"><p>${next ? 'Next topic' : 'Review the results'}</p><button class="next-button" data-topic="${next ? next[0] : 'overview'}" type="button">${next ? `${esc(next[1])} →` : 'Back to the question ↗'}</button></div>`;
    $('navigation').innerHTML = topics.map(([id, label], i) => `${id === 'forecast' ? '<div class="nav-group-label">Model evaluation</div>' : ''}<button type="button" class="nav-item${activeTopic === id ? ' active' : ''}" data-topic="${id}"${activeTopic === id ? ' aria-current="step"' : ''}><span class="nav-num">0${i + 1}</span>${label}</button>`).join('');
    for (const detail of $('main').querySelectorAll('details')) detail.open = expanded.includes(detail.querySelector('summary')?.textContent);
    const paired = $('paired-view');
    if (!paired.hidden) {
      const choices = new URLSearchParams();
      if (modelIndex !== 1) choices.set('model', report.models[modelIndex].key);
      if (report.sample.maturities[maturityIndex] !== 10) choices.set('years', report.sample.maturities[maturityIndex]);
      if (componentDateIndex >= 0) choices.set('date', report.sample.dates[componentDateIndex]);
      if (forecastCase === 'latest') choices.set('forecast', forecastCase);
      if (document.documentElement.dataset.theme === 'light') choices.set('theme', 'light');
      paired.hash = activeTopic + (choices.toString() ? '?' + choices : '');
    }
    if (activeTopic === 'theory') drawTheory();
    const slider = $('rate-index');
    if (slider) {
      slider.value = rateIndex ?? slider.max;
      inspectFriday();
    }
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
    if (![1, 2].includes(value.schemaVersion) || !Array.isArray(value.models) || value.models.length !== 3 || !Array.isArray(value.sample?.dates) || !value.sample.dates.length) throw new Error('Choose a presentation-data.json file exported by this project.');
    report = value;
    rateIndex = null;
    if (!Array.isArray(report.rateWindows) || !report.rateWindows.length) rateView = 0;
    maturityIndex = Math.min(maturityIndex, report.sample.maturities.length - 1);
    $('course-data').textContent = JSON.stringify(report).replace(/</g, '\\u003c');
    const s = report.settings;
    $('sample-line').textContent = `${s.source === 'GSW' ? 'GSW zero-coupon' : 'FRED'} · ${dateText(report.sample.from)} – ${dateText(report.sample.to)} · weekly 1M`;
    $('source-label').textContent = `${s.source === 'GSW' ? 'Zero-coupon yields' : 'Converted par yields used as pricing proxies'} · ${s.estimator} · saved ${report.generatedAt}`;
    const form = $('settings-form');
    for (const key of ['source', 'from', 'to', 'estimator', 'riskSelection', 'windowWeeks']) form.elements[key].value = s[key];
    form.elements.riskPriceModel.value = s.riskPriceModel || 'Constant';
    componentDateIndex = Math.min(componentDateIndex, report.sample.dates.length - 1);
    form.elements.rolling.checked = s.rolling;
    updateConnection();
    renderMain();
  }
  function updateConnection() {
    document.querySelectorAll('.matlab-only').forEach(item => { item.hidden = !bridge; });
    document.querySelectorAll('.offline-only').forEach(item => { item.hidden = Boolean(bridge); });
    $('connection-label').textContent = bridge ? 'MATLAB calculations connected' : 'Offline presentation';
    const state = report.settings.riskPriceModel === 'State dependent';
    document.querySelector('.eyebrow').textContent = state ? 'USI · Handout model · state-dependent VAR risk prices'
      : report.settings.rolling ? 'USI · Rolling risk prices' : 'USI · Baseline · constant risk prices';
    $('settings-help').textContent = bridge ? 'Changes apply to all three models. Re-estimate explicitly; existing saved runs stay available.' : 'This report uses saved MATLAB results. Open the dashboard to recalculate a different sample.';
    [...$('settings-form').elements].forEach(element => { if (element.tagName !== 'BUTTON') element.disabled = !bridge; });
    $('save-button').textContent = bridge ? 'Save run' : 'Download results';
    const paired = $('paired-view'); paired.hidden = Boolean(bridge) || !report.offlinePair;
    if (!paired.hidden) {
      const inStateFolder = /\/state-dependent\/(?:index\.html)?$/.test(location.pathname);
      paired.hidden = state !== inStateFolder;
      paired.href = state ? '../index.html' : 'state-dependent/index.html';
      paired.textContent = state ? 'Constant baseline ↗' : 'Handout model ↗';
    }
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
    const view = event.target.closest('[data-rate-view]');
    if (view) {
      rateView = Number(view.dataset.rateView);
      renderMain();
      document.querySelector('.rate-switch [aria-pressed=true]').focus({preventScroll:true});
    }
    const track = event.target.closest('.rate-track');
    if (track) {
      const box = track.getBoundingClientRect(), slider = $('rate-index');
      const from = Number(slider.min), dates = report.sample.shortRateDates;
      const start = Date.parse(dates[from]), end = Date.parse(dates.at(-1));
      const target = start + (end-start) * (event.clientX-box.left)/box.width;
      let nearest = from;
      for (let i=from+1; i<dates.length; i++) {
        if (Math.abs(Date.parse(dates[i])-target) < Math.abs(Date.parse(dates[nearest])-target)) nearest=i;
      }
      slider.value = nearest;
      inspectFriday();
    }
    const topic = event.target.closest('[data-topic]');
    if (topic) { activeTopic = topic.dataset.topic; renderMain(true); }
    if (event.target.closest('#reset-theory')) { theoryParameters = { ...report.theory.parameters }; renderMain(); }
  });
  $('main').addEventListener('change', event => {
    if (event.target.id === 'model-choice') modelIndex = Number(event.target.value);
    else if (['maturity-choice', 'component-maturity'].includes(event.target.id)) maturityIndex = Number(event.target.value);
    else if (event.target.id === 'forecast-case') forecastCase = event.target.value;
    else if (event.target.id === 'component-date') componentDateIndex = Number(event.target.value);
    else if (event.target.id === 'rate-weeks') rateWeeks = Number(event.target.value);
    else if (event.target.id === 'rate-span') rateSpan = Number(event.target.value);
    else return;
    renderMain();
  });
  $('main').addEventListener('input', event => {
    if (event.target.id === 'rate-index') { inspectFriday(); return; }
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
    const settings = Object.fromEntries(['source', 'from', 'to', 'estimator', 'riskSelection', 'riskPriceModel'].map(key => [key, form.elements[key].value]));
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
    try {
      if (!event.target.files[0]) return;
      setReport(JSON.parse(await event.target.files[0].text()));
      // The neighbouring HTML belongs to the original export, not the imported run.
      $('paired-view').hidden = true;
      showNotice('Saved results opened. The charts use that run’s data and settings.');
    }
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

'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { theoryCurve } = require('../atelier/presentation/web/presentation.js');

const root = path.resolve(__dirname, '..');
const file = process.argv[2] || path.join(root, 'presentation/presentation-data.json');
const report = JSON.parse(fs.readFileSync(file, 'utf8'));
const curve = theoryCurve(report.theory.tau, report.theory.rates, report.theory.parameters);
let largestDifference = 0;
for (let i = 0; i < curve.yields.length; i++) {
  for (let j = 0; j < curve.yields[i].length; j++) {
    largestDifference = Math.max(largestDifference, Math.abs(curve.yields[i][j] - report.theory.yields[i][j]));
  }
}
assert(largestDifference < 1e-12, 'The browser theory differs from the MATLAB export.');
assert(Math.abs(curve.longYield - report.theory.longYield) < 1e-12);
for (const model of report.models) {
  assert.equal(model.modelYields.length, report.sample.pricingWeeks);
  assert.equal(model.rateComponent.length, report.sample.pricingWeeks);
}
console.log(`PASS: browser theory matches MATLAB; largest yield difference ${largestDifference}`);

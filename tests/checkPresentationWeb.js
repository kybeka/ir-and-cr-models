'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { theoryCurve, componentRows } = require('../atelier/presentation/web/presentation.js');

const root = path.resolve(__dirname, '..');
const file = process.argv[2] || path.join(root, 'presentation/presentation-data.json');
if (!process.argv[2] && !fs.existsSync(file)) {
  // The lecture example also works in a fresh checkout without a MATLAB export.
  const example = theoryCurve([0, 10], [0.03], { Kappa: 0.2, Rbar: 0.06, Sigma: 0.03, Lambda: -0.015 });
  assert.equal(example.yields[0][0], 0.03);
  assert(Math.abs(example.yields[0][1] - 0.04402377224015306) < 1e-12);
  assert(Math.abs(example.longYield - 0.051) < 1e-12);

  const model = {
    stateNames: ['Short rate'], rateConstant: [0.01], rateByState: [[[0.01], [0.02]]],
    premiumConstantBP: [[50], [50]], premiumByStateBP: [[[10], [20]]]
  };
  assert.equal(componentRows(model, 0).rateTotal, 250);
  assert.equal(componentRows(model, 0).premiumTotal, 65);
  assert.equal(componentRows(model, 0, 1).premiumTotal, 70);
  console.log('PASS: browser theory and yield split examples. Run exportCoursePresentationPair in MATLAB for the full comparison.');
  return;
}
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
  if (report.schemaVersion >= 2) {
    for (const row of [-1, 0, model.modelYields.length - 1]) {
      for (let j = 0; j < report.sample.maturities.length; j++) {
        const parts = componentRows(model, j, row);
        const average = matrix => matrix.reduce((sum, item) => sum + item[j], 0) / matrix.length;
        const rate = row < 0 ? average(model.rateComponent) : model.rateComponent[row][j];
        const yieldValue = row < 0 ? average(model.modelYields) : model.modelYields[row][j];
        assert(Math.abs(parts.rateTotal - rate * 1e4) < 1e-7, 'Browser state contributions do not reconstruct the physical rate component.');
        assert(Math.abs(parts.rateTotal + parts.premiumTotal - yieldValue * 1e4) < 1e-7, 'Browser state contributions do not reconstruct the model yield.');
      }
    }
    assert.equal(model.forwardRates.length, report.sample.pricingWeeks);
  }
}
if (report.schemaVersion >= 2 && report.forecast.available) {
  assert(report.forecast.pathDates.every(date => date > report.forecast.trainingTo));
  assert(report.forecast.models.every(model => model.coverageObserved.every(value => value >= 0 && value <= 1)));
}
console.log(`PASS: browser theory matches MATLAB; largest yield difference ${largestDifference}`);

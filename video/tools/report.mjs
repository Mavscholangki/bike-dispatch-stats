import { readFileSync, writeFileSync } from 'node:fs';
import { marked } from 'marked';
import { strict as assert } from 'node:assert';

function table(file) {
  const md = readFileSync('../docs/' + file + '.md', 'utf8');
  const t = marked.lexer(md).find((x) => x.type === 'table');
  return t.rows.map((row) => row.map((cell) => cell.text));
}
const scores = table('classify-roc').map(([name, auc, accuracy, precision, recall]) => ({
  name: name.split(' ')[0],
  auc: Number(auc),
  accuracy: Number(accuracy),
  precision: Number(precision),
  recall: Number(recall),
}));
assert.equal(scores.length, 3);
const data = JSON.parse(readFileSync('src/data.json', 'utf8'));
table('strategy-test').forEach(([name, target, bikes, rate, shortage, surplus], i) => {
  const result = data.comparison[i];
  assert.deepEqual(
    [target, bikes, rate, shortage, surplus],
    [
      result.level * 100 + '%',
      result.mean_allocated.toFixed(2),
      (result.fulfill_rate * 100).toFixed(1) + '%',
      result.mean_shortage.toFixed(2),
      result.mean_surplus.toFixed(2),
    ],
    name,
  );
});
const trade = table('tradeoff');
const recommended = trade[1][0];
for (const [level, bikes, shortage, surplus] of trade) {
  const sample = data.service.find((d) => (100 * d.service_level).toFixed(0) + '%' === level);
  assert.deepEqual(
    [bikes, shortage, surplus],
    [sample.bikes, sample.mean_shortage, sample.mean_surplus].map((x) => x.toFixed(2)),
  );
}
assert.deepEqual(
  data.reductions.map((x) => x.toFixed(1)),
  ['44.7', '67.8', '75.3'],
);
writeFileSync('src/report.json', JSON.stringify({ scores, recommended }, null, 2) + '\n');
console.log('Verified strategy results, service levels and reductions. Recommended target', recommended);

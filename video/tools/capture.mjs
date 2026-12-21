// Capture Chrome's actual compositor frames and clock. Keep pointer motion separate
// so it can be drawn at output resolution, including during camera moves.
import { chromium } from 'playwright-core';
import { mkdirSync, writeFileSync } from 'node:fs';
import { setTimeout as pause } from 'node:timers/promises';
import { resolve, join } from 'node:path';
import { strict as assert } from 'node:assert';

const cuts = [
  [0, 'decision'],
  [28, 'profile'],
  [37, 'alert'],
  [42.5, 'capacity'],
  [52, 'eval'],
  [58, 'end'],
];
const scratch = resolve('.work/capture');
const dest = resolve('public/shiny');
mkdirSync(scratch, { recursive: true });
mkdirSync(dest, { recursive: true });
const browser = await chromium.launch({
  headless: true,
  ...(process.env.CHROME_BIN ? { executablePath: process.env.CHROME_BIN } : { channel: 'chrome' }),
});
const width = 1080,
  height = 906,
  dpi = 2;
const page = await browser.newPage({
  viewport: { width, height },
  deviceScaleFactor: dpi,
  locale: 'zh-CN',
});
page.setDefaultTimeout(6500);
page.on('pageerror', (err) => {
  throw err;
});
const nav = (name) => page.locator('#main_nav').getByText(name, { exact: true });
const date = page.locator('#decision-date_type + .selectize-control');
await page.goto('http://127.0.0.1:48176');
await page.locator('#decision-kpi_bikes').filter({ hasText: '826.4' }).waitFor();
await page.evaluate(() => document.fonts.ready);
// Warm the plot outputs to avoid a cold R process during a screen take.
for (const label of ['数据画像', '预警分析', '运力分析', '策略评估', '决策台']) {
  await nav(label).click();
  if (label === '预警分析') await page.locator('#alert-label_slot_plot img').waitFor();
  if (label === '策略评估') await page.locator('#eval-strategy_table tr').first().waitFor();
  if (label === '数据画像') {
    await page.getByText('探索性图表', { exact: true }).click();
    await page.locator('#profile-figures img').last().waitFor();
    await page.getByText('缺失分布', { exact: true }).click();
  }
  if (label === '运力分析') await page.locator('#capacity-service_level tr').first().waitFor();
  await pause(350);
  assert.equal(await page.locator('.shiny-output-error:visible').count(), 0);
}
await page.mouse.move(890, 227);
await pause(750);

const mouse = [],
  clicks = [],
  frames = [];
const client = await page.context().newCDPSession(page);
const epoch = Date.now() + 1200;
const sec = () => (Date.now() - epoch) / 1000;
const at = async (t) => {
  const gap = t - sec();
  if (gap < -0.45) throw new Error('Missed cue at ' + t + ' s by ' + -gap);
  if (gap > 0) await pause(gap * 1000);
};
let dirty = false;
let capture;
async function deviceFrames() {
  while (dirty) {
    dirty = false;
    const t = sec();
    const path = join(scratch, 'frame' + frames.length + '.png');
    // The screencast event is CSS resolution. Re-sample the displayed frame at 2x.
    await page.screenshot({ path, scale: 'device', type: 'png' });
    frames.push({ t, path });
  }
  capture = undefined;
}
client.on('Page.screencastFrame', async (ev) => {
  await client.send('Page.screencastFrameAck', { sessionId: ev.sessionId });
  dirty = true;
  if (!capture) capture = deviceFrames();
});
await client.send('Page.startScreencast', {
  format: 'png',
  everyNthFrame: 1,
  maxWidth: width * dpi,
  maxHeight: height * dpi,
});
let x = 890,
  y = 227;
mouse.push([0, x, y]);
async function to(t, duration, target, dx = 0, dy = 0) {
  await at(t);
  let tx, ty;
  if (Array.isArray(target)) [tx, ty] = target;
  else {
    const box = await target.boundingBox();
    assert(box);
    tx = box.x + box.width / 2 + dx;
    ty = box.y + box.height / 2 + dy;
  }
  const sx = x,
    sy = y;
  mouse.push([sec(), sx, sy]);
  do {
    const p = Math.min(1, Math.max(0, (sec() - t) / duration));
    const q = p * p * (3 - 2 * p);
    x = sx + (tx - sx) * q;
    y = sy + (ty - sy) * q + (Math.abs(tx - sx) > 80 ? -14 * Math.sin(q * Math.PI) : 0);
    await page.mouse.move(x, y);
    mouse.push([sec(), x, y]);
    if (p === 1) break;
    await pause(14);
  } while (sec() < t + duration + 0.4);
}
async function press(t) {
  await at(t);
  clicks.push([sec(), x, y]);
  await page.mouse.click(x, y, { delay: 80 });
}
await to(1.45, 1.28, [376, 190]);
await to(5.55, 1.17, [205, 304]);
await to(9.2, 1.05, [173, 453]);
await to(14.15, 1.3, date, 94, 0);
await press(15.85);
await to(16.52, 1.06, page.locator('.option[data-value="周末"]'));
await press(17.97);
await page.locator('#decision-kpi_bikes').filter({ hasText: '211.8' }).waitFor();
await to(19.1, 0.91, [168, 456]);
await to(23.0, 0.96, [529, 457]);
await to(26.8, 1.03, nav('数据画像'));
await press(28.03);
await to(28.62, 0.68, page.getByText('探索性图表', { exact: true }));
await press(29.55);
await page.locator('#profile-figures img').last().waitFor();
await to(30.3, 1.27, [540, 557]);
await to(33.15, 1.12, [662, 501]);
await to(35.55, 1.07, nav('预警分析'));
await press(37.03);
await page.locator('#alert-label_slot_table tr').first().waitFor();
await to(37.9, 0.91, [105, 500]);
await to(39.35, 1.17, [363, 500]);
await to(41.32, 1.04, nav('运力分析'));
await press(42.53);
const thumb = page.locator('.tab-pane.active .irs-handle:visible').first();
await to(43.6, 1.06, thumb);
const trough = await page.locator('.tab-pane.active .irs-line:visible').first().boundingBox();
const handle = await thumb.boundingBox();
await at(45.04);
clicks.push([sec(), x, y]);
await page.mouse.down();
await to(45.23, 1.75, [x + ((trough.width - handle.width) * 8) / 49, y]);
await page.mouse.up();
await page.locator('#capacity-service_level tr').filter({ hasText: '325.41' }).waitFor();
await to(47.85, 1.05, [260, 488]);
await to(50.69, 1.08, nav('策略评估'));
await press(52.03);
await page.locator('#eval-strategy_table tr').first().waitFor();
await to(52.9, 1.12, [123, 315]);
await to(54.62, 1.42, [421, 318]);
await at(58.12);
await client.send('Page.stopScreencast');
await capture;
assert.equal(await page.locator('.shiny-output-error:visible').count(), 0);
await browser.close();
assert(frames.length > 12 && frames[0].t < 0 && frames.at(-1).t > 52);
writeFileSync(join(scratch, 'frames.json'), JSON.stringify(frames));
writeFileSync(
  'src/recording.json',
  JSON.stringify({
    width,
    height,
    cuts,
    mouse: mouse.map((pt) => pt.map((n) => +n.toFixed(3))),
    clicks: clicks.map((pt) => pt.map((n) => +n.toFixed(3))),
  }),
);
console.log('Recorded', frames.length, 'changed frames', frames[0], frames.at(-1));
await import('./encode.mjs');

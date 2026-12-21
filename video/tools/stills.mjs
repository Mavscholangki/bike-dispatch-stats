import { bundle } from '@remotion/bundler';
import { openBrowser, renderStill, selectComposition } from '@remotion/renderer';
import { resolve } from 'node:path';
import { mkdirSync, rmSync } from 'node:fs';
const seconds = process.argv.slice(2).map(Number);
const place = resolve('.work/stills');
mkdirSync(place, { recursive: true });
const serveUrl = await bundle({ entryPoint: resolve('src/index.ts') });
const executable = process.env.CHROME_BIN;
const browser = await openBrowser('chrome', { browserExecutable: executable });
try {
  const args = { serveUrl, puppeteerInstance: browser, browserExecutable: executable };
  const composition = await selectComposition({ ...args, id: 'Dispatch' });
  for (let i = 0; i < seconds.length; i += 4) {
    await Promise.all(
      seconds.slice(i, i + 4).map(async (t) => {
        await renderStill({
          ...args,
          composition,
          frame: Math.round(t * composition.fps),
          scale: Number(process.env.SCALE || 0.5),
          imageFormat: 'png',
          output: resolve(place, String(t) + '.png'),
          overwrite: true,
        });
        console.log(t);
      }),
    );
  }
} finally {
  await browser.close({ silent: true });
  rmSync(serveUrl, { recursive: true, force: true });
}

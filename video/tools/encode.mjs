import { execFileSync } from 'node:child_process';
import { resolve, dirname, join } from 'node:path';
import { createRequire } from 'node:module';
import { readFileSync, writeFileSync } from 'node:fs';
import { strict as assert } from 'node:assert';
const scratch = resolve('.work/capture'),
  dest = resolve('public/shiny');
const frames = JSON.parse(readFileSync(join(scratch, 'frames.json')));
const { cuts } = JSON.parse(readFileSync('src/recording.json'));
const require = createRequire(import.meta.url);
const dir = dirname(require.resolve('@remotion/compositor-' + process.platform + '-' + process.arch));
const env = { ...process.env, DYLD_LIBRARY_PATH: dir, LD_LIBRARY_PATH: dir };
const fps = 30;
for (let i = 0; i < cuts.length - 1; i++) {
  const [start, name] = cuts[i],
    [end] = cuts[i + 1];
  const n = (end - start) * fps;
  const selected = frames.filter((f) => f.t >= start && f.t < end);
  const previous = frames.filter((f) => f.t < start).at(-1);
  selected.unshift({ ...previous, t: start });
  const manifest =
    selected
      .map(({ path, t }, k) => {
        const next = selected[k + 1]?.t ?? end;
        return "file '" + path + "'\noption framerate 30\nduration " + (next - t).toFixed(6);
      })
      .join('\n') +
    "\nfile '" +
    selected.at(-1).path +
    "'\noption framerate 30\n";
  const list = join(scratch, name + '.ffconcat');
  writeFileSync(list, manifest);
  const target = join(dest, name + '.mp4');
  execFileSync(
    join(dir, 'ffmpeg'),
    [
      '-v',
      'error',
      '-y',
      '-f',
      'concat',
      '-safe',
      '0',
      '-i',
      list,
      '-r',
      '30',
      '-fps_mode',
      'cfr',
      '-pix_fmt',
      'yuv420p',
      '-frames:v',
      String(n),
      '-c:v',
      'libx264',
      '-threads',
      '5',
      '-preset',
      'veryfast',
      '-tune',
      'stillimage',
      '-g',
      '60',
      '-crf',
      '12',
      '-movflags',
      '+faststart',
      target,
    ],
    { env, stdio: 'inherit' },
  );
  const info = JSON.parse(
    execFileSync(join(dir, 'ffprobe'), ['-v', 'error', '-show_streams', '-of', 'json', target], { env }),
  );
  const stream = info.streams[0];
  console.log(name, stream.width, stream.height, stream.nb_frames);
  assert.equal(Number(stream.nb_frames), n);
}

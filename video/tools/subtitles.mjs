import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { strict as assert } from 'node:assert';
const { seconds } = JSON.parse(readFileSync('src/timeline.json', 'utf8'));
const track = JSON.parse(readFileSync('src/subtitles.json', 'utf8'));
const number = (n, k = 2) => String(n).padStart(k, '0');
function time(t) {
  const ms = Math.round(t * 1000);
  return (
    [
      number(Math.floor(ms / 3600000)),
      number(Math.floor(ms / 60000) % 60),
      number(Math.floor(ms / 1000) % 60),
    ].join(':') +
    ',' +
    number(ms % 1000, 3)
  );
}
const srt = track
  .map(([start, end, text], i) => {
    assert(start >= 0 && start < end && end <= seconds && (i === 0 || start >= track[i - 1][1]));
    return [i + 1, time(start) + ' --> ' + time(end), text, ''].join('\n');
  })
  .join('\n');
mkdirSync('out', { recursive: true });
writeFileSync('out/bike-dispatch.srt', srt + '\n');
console.log(track.length, 'captions written');

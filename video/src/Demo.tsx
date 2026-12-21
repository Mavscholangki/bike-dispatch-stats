import { OffthreadVideo, Sequence, staticFile } from 'remotion';
import { c, ease, enter, follow, FPS, L, lin, mix, Stage, WheelMark } from './motion';
import clip from './recording.json';

// [seconds from opening the app, visible CSS width, left, top, visible CSS height].
// The 5 clips form one continuous take, with no camera reset on tab changes.
const views = [
  [0, 1080, 0, 0, 550],
  [9, 1080, 0, 0, 550],
  [10.53, 699, 12, 228, 328],
  [13.3, 699, 12, 228, 328],
  [15.58, 1080, 0, 0, 550],
  [18.7, 1080, 0, 0, 550],
  [20.65, 699, 12, 228, 328],
  [25.45, 699, 12, 228, 328],
  [27.82, 1080, 0, 0, 550],
  [29.01, 1080, 0, 0, 700],
  [30.9, 1080, 0, 0, 700],
  [32.89, 348, 366, 395, 244],
  [35.13, 348, 366, 395, 244],
  [36.95, 1080, 0, 0, 590],
  [37.61, 1080, 0, 0, 590],
  [38.92, 470, 0, 361, 230],
  [40.98, 470, 0, 361, 230],
  [42.45, 1080, 0, 0, 550],
  [42.93, 1080, 0, 0, 550],
  [44.92, 561, 14, 242, 302],
  [49.98, 561, 14, 242, 302],
  [51.96, 1080, 0, 0, 584],
  [52.62, 1080, 0, 0, 584],
  [54.86, 539, 5, 178, 168],
  [58, 539, 5, 178, 168],
];
const times = views.map((v) => v[0]);
const pageLabels = ['决策台', '数据画像', '预警分析', '运力分析', '策略评估'];

function Pointer({ t, k }: { t: number; k: number }) {
  const i = clip.mouse.findLastIndex((d) => d[0] <= t);
  const a = clip.mouse[Math.max(0, i)];
  const b = clip.mouse[Math.min(i + 1, clip.mouse.length - 1)];
  const q = a[0] === b[0] ? 1 : lin(t, a[0], b[0]);
  const x = mix(a[1], b[1], q),
    y = mix(a[2], b[2], q);
  const down = clip.clicks.findLast((d) => d[0] < t);
  const tap = down ? lin(t, down[0], down[0] + 0.61) : 1;
  return (
    <svg
      width={clip.width}
      height={clip.height}
      style={{ position: 'absolute', inset: 0, pointerEvents: 'none' }}
    >
      {down && tap < 1 && (
        <circle
          cx={down[1]}
          cy={down[2]}
          r={(7 + 27 * tap) / k}
          stroke={c.red}
          strokeWidth={4 / k}
          fill="none"
          opacity={1 - tap}
        />
      )}
      <g
        transform={`translate(${x} ${y}) scale(${(1 - 0.36 * Math.sin(tap * Math.PI)) / k})`}
        opacity={ease(t, 0.89, 1.7) * (1 - ease(t, 56.36, 57.47))}
      >
        <circle r={22} fill={c.red} opacity=".16" />
        <circle r={8} fill={c.red} stroke="#fff" strokeWidth="2.5" />
      </g>
    </svg>
  );
}

export function Demo({ t: time }: { t: number }) {
  const t = time - 165;
  const current = clip.cuts.findLastIndex((a) => Number(a[0]) + 0.15 < t);
  const page = Math.min(4, Math.max(current, 0));
  const [width, left, top, height] = [1, 2, 3, 4].map((i) =>
    follow(
      t,
      times,
      views.map((v) => v[i]),
    ),
  );
  const k = Math.min(1600 / width, 810 / height);
  const show = enter(t, -0.23, 1.06);
  return (
    <>
      <Stage>
        <g transform="translate(185 69)">
          <WheelMark t={time} size={20} />
        </g>
        <L x={224} y={80} s={32} w={610} fill={c.sea}>
          系统实录
        </L>
        <L x={387} y={80} s={31} w={525}>
          R Shiny　/　{pageLabels[page]}
        </L>
        {pageLabels.map((l, i) => (
          <g key={l}>
            <path
              d={`M${1440 + i * 64} 69h46`}
              strokeWidth={6}
              stroke={i === page ? c.red : i < page ? c.sea : c.hair}
              strokeLinecap="round"
            />
          </g>
        ))}
      </Stage>
      <div
        style={{
          position: 'absolute',
          left: 960 - (width * k) / 2,
          top: 528 - (height * k) / 2,
          width: width * k,
          height: height * k,
          background: '#ecf2f5',
          overflow: 'hidden',
          borderRadius: 20,
          boxShadow: '0 18px 48px rgba(30,67,65,.12),0 2px 5px rgba(30,67,65,.1)',
          transform: `translateY(${(1 - show) * 70}px) scale(${0.945 + 0.055 * show})`,
          opacity: show,
        }}
      >
        <div
          style={{
            position: 'absolute',
            left: 0,
            top: 0,
            width: clip.width,
            height: clip.height,
            transformOrigin: 'left top',
            transform: `scale(${k}) translate(${-left}px,${-top}px)`,
          }}
        >
          {clip.cuts.slice(0, -1).map(([start, name], i) => (
            <Sequence
              key={name}
              name={pageLabels[i]}
              from={Math.round((165 + Number(start)) * FPS)}
              durationInFrames={Math.round((Number(clip.cuts[i + 1][0]) - Number(start)) * FPS)}
              layout="none"
            >
              <OffthreadVideo
                src={staticFile('shiny/' + name + '.mp4')}
                muted
                style={{ height: clip.height, width: clip.width, display: 'block' }}
              />
            </Sequence>
          ))}
          <Pointer t={t} k={k} />
        </div>
      </div>
    </>
  );
}

import React from 'react';
import { AbsoluteFill, Easing, interpolate, spring } from 'remotion';
import { curveMonotoneX, line } from 'd3-shape';

import timing from './timeline.json';

export const FPS = timing.fps,
  SECONDS = timing.seconds,
  W = 1920,
  H = 1080;
export const c = {
  paper: '#F8F8F2',
  ink: '#112E3A',
  slate: '#516A72',
  hair: '#CDD9D4',
  grid: '#DEE6E1',
  sea: '#007C70',
  mint: '#A1E0C9',
  lake: '#3D9992',
  ice: '#D9F1E7',
  pale: '#E9F2F0',
  sun: '#FFBF50',
  red: '#E75B35',
  rust: '#C04120',
  apricot: '#FFDFB6',
  blue: '#4868A0',
  grayBlue: '#91AAB3',
  navy: '#153E4A',
  white: '#FFFFFF',
};
export const body = '"Manrope Variable","Noto Sans SC Variable",sans-serif';
export const digits = '"IBM Plex Sans Variable","Noto Sans SC Variable",sans-serif';
export const serif = '"Noto Serif SC Variable",serif';
export const r = (n: number) => Array.from({ length: n }, (_, i) => i);
export const clamp = (x: number, a = 0, b = 1) => Math.min(b, Math.max(a, x));
export const mix = (a: number, b: number, p: number) => a + (b - a) * p;
export const lin = (v: number, a: number, b: number) => clamp((v - a) / (b - a));
export const ease = (t: number, a: number, b: number) =>
  Easing.bezier(0.68, 0.02, 0.22, 1)(lin(t, a, b));
export const out = (t: number, a: number, b: number) => 1 - (1 - lin(t, a, b)) ** 3;
export const pulse = (t: number, a: number, b: number, edge = 0.48) =>
  ease(t, a, a + edge) * (1 - ease(t, b - edge, b));
export const enter = (t: number, a: number, d = 1, elastic = false) =>
  spring({
    fps: FPS,
    frame: Math.max(0, (t - a) * FPS),
    durationInFrames: Math.round(d * FPS),
    config: elastic
      ? { mass: 0.86, damping: 13.3, stiffness: 139 }
      : { mass: 1, damping: 21, stiffness: 142 },
  });
export const follow = (t: number, keys: number[], vals: number[]) =>
  interpolate(t, keys, vals, {
    extrapolateLeft: 'clamp',
    extrapolateRight: 'clamp',
    easing: Easing.bezier(0.56, 0.01, 0.26, 1),
  });
export const drift = (t: number, amount = 1) =>
  `translate(${Math.sin(t * 0.51) * 3 * amount} ${Math.sin(t * 0.7) * 2 * amount}) scale(${1 + (0.004 + 0.004 * Math.sin(t * 0.52)) * amount})`;
export const scaleAt = (x: number, y: number, s: number) =>
  `translate(${x} ${y}) scale(${s}) translate(${-x} ${-y})`;
export const points = (a: number[], x: (n: number) => number, y: (n: number) => number) =>
  line<number>()
    .x((_, i) => x(i))
    .y((v) => y(v))
    .curve(curveMonotoneX)(a)!;
export const nfmt = (v: number, dp = 0) =>
  v.toLocaleString('en-US', { minimumFractionDigits: dp, maximumFractionDigits: dp });
export const L: React.FC<{
  x: number;
  y: number;
  s?: number;
  w?: number;
  fill?: string;
  anchor?: 'start' | 'middle' | 'end';
  face?: string;
  ls?: number;
  alpha?: number;
  children: React.ReactNode;
}> = ({
  x,
  y,
  s = 32,
  w = 520,
  fill = c.ink,
  face = body,
  anchor = 'start',
  ls = 0,
  alpha = 1,
  children,
}) => (
  <text
    x={x}
    y={y}
    fontSize={s}
    fontWeight={w}
    fill={fill}
    fontFamily={face}
    opacity={alpha}
    textAnchor={anchor}
    letterSpacing={ls}
    style={{ fontVariantNumeric: 'tabular-nums' }}
  >
    {children}
  </text>
);

export const Rise: React.FC<{ p: number; dy?: number; dx?: number; children: React.ReactNode }> = ({
  p,
  dy = 32,
  dx = 0,
  children,
}) =>
  p <= 0 ? null : (
    <g transform={`translate(${dx * (1 - p)} ${dy * (1 - p)})`} opacity={clamp(p)}>
      {children}
    </g>
  );

export const Trace: React.FC<{
  d: string;
  color?: string;
  width?: number;
  p?: number;
  opacity?: number;
}> = ({ d, color = c.sea, width = 8, p = 1, opacity = 1 }) => (
  <path
    d={d}
    fill="none"
    pathLength={1}
    strokeDasharray="1 1.1"
    strokeDashoffset={1 - clamp(p)}
    stroke={color}
    strokeWidth={width}
    strokeLinejoin="round"
    strokeLinecap="round"
    opacity={p <= 0 ? 0 : opacity}
  />
);

export const Dot: React.FC<{
  x: number;
  y: number;
  t: number;
  color?: string;
  k?: number;
  sz?: number;
}> = ({ x, y, t, color = c.red, k = 1, sz = 12 }) =>
  k <= 0 ? null : (
    <g transform={`translate(${x} ${y}) scale(${k})`}>
      <circle r={sz * (1.92 + 0.22 * Math.sin(t * 3.4))} fill={color} opacity=".13" />
      <circle r={sz} fill={color} stroke={c.paper} strokeWidth={4} />
    </g>
  );

export const Grid: React.FC<{ t: number }> = ({ t }) => (
  <AbsoluteFill style={{ background: c.paper }}>
    <svg width={W} height={H}>
      <defs>
        <radialGradient id="pool">
          <stop stopColor="#CCEBE3" stopOpacity=".44" />
          <stop offset="1" stopColor="#D9EDE5" stopOpacity="0" />
        </radialGradient>
        <radialGradient id="paperLight">
          <stop stopColor="#FFF1CD" stopOpacity=".55" />
          <stop offset="1" stopColor="#FFF1CD" stopOpacity="0" />
        </radialGradient>
        <pattern
          width="68"
          height="68"
          patternUnits="userSpaceOnUse"
          id="raster"
          x={(t * 3.2) % 68}
          y={6 * Math.sin(0.23 * t)}
        >
          <circle r={1.35} cx={3} cy={3} fill="#759A98" opacity=".18" />
        </pattern>
        <linearGradient id="fadeGrid" x1="0" x2="0" y1="0" y2="1">
          <stop stopColor="white" />
          <stop offset=".82" stopColor="white" stopOpacity=".9" />
          <stop offset="1" stopColor="white" stopOpacity="0" />
        </linearGradient>
        <mask id="gridzone">
          <rect width={W} height={928} fill="url(#fadeGrid)" />
        </mask>
      </defs>
      <ellipse
        cx={1680 + Math.cos(t * 0.12) * 158}
        cy={130 + Math.sin(t * 0.17) * 110}
        rx="730"
        ry="620"
        fill="url(#pool)"
      />
      <ellipse
        cx={-155 + Math.sin(t * 0.11) * 135}
        cy={654 + Math.cos(t * 0.24) * 80}
        rx="700"
        ry="535"
        fill="url(#paperLight)"
      />
      <rect width={W} height={928} mask="url(#gridzone)" fill="url(#raster)" />
    </svg>
  </AbsoluteFill>
);

export const WheelMark: React.FC<{ t: number; size?: number; color?: string }> = ({
  t,
  size = 23,
  color = c.sea,
}) => (
  <g transform={`rotate(${t * 24}) scale(${size / 23})`} stroke={color} fill="none">
    <circle r={21} strokeWidth={3.6} />
    {r(6).map((i) => (
      <path key={i} transform={`rotate(${30 * i})`} d="M0 -19V19" strokeWidth={1.5} />
    ))}
    <circle r={4.4} fill={color} />
    <circle cx={21} r={5.2} fill={c.red} stroke="none" />
  </g>
);

export const Eyebrow: React.FC<{ t: number; title: string; right?: string }> = ({ t, title, right }) => (
  <g>
    <g transform="translate(147 92)">
      <WheelMark t={t} size={20} />
    </g>
    <L x={187} y={102} s={29} w={620} ls={2} fill={c.sea}>
      {title}
    </L>
    {right && (
      <L x={1790} y={101} anchor="end" s={26} fill={c.slate} face={digits} w={500} ls={1}>
        {right}
      </L>
    )}
  </g>
);

export const Caption: React.FC<{ line: React.ReactNode }> = ({ line }) => (
  <div
    style={{
      position: 'absolute',
      left: 0,
      bottom: 0,
      width: W,
      height: 150,
      display: 'flex',
      alignItems: 'center',
      justifyContent: 'center',
      background: `linear-gradient(180deg,rgba(248,248,242,0),${c.paper} 20%)`,
      fontFamily: body,
      fontSize: 42,
      color: c.ink,
      fontWeight: 530,
      letterSpacing: 1,
      paddingBottom: 12,
      whiteSpace: 'nowrap',
      textAlign: 'center',
    }}
  >
    {line}
  </div>
);

export const Stage: React.FC<{ children: React.ReactNode; style?: React.CSSProperties }> = ({
  children,
  style,
}) => (
  <svg
    style={{ position: 'absolute', inset: 0, overflow: 'hidden', ...style }}
    viewBox="0 0 1920 1080"
    width={W}
    height={H}
  >
    {children}
  </svg>
);

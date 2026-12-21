import React from 'react';
import { AbsoluteFill, Composition, Html5Audio, staticFile, useCurrentFrame } from 'remotion';
import '@fontsource-variable/noto-sans-sc';
import '@fontsource-variable/noto-serif-sc';
import '@fontsource-variable/ibm-plex-sans';
import '@fontsource-variable/manrope';
import { body, c, Caption, ease, FPS, Grid, H, lin, mix, out, r, SECONDS, Stage, W } from './motion';
import { Opening, Finale } from './Street';
import { Backtest, beats } from './Backtest';
import { Demo } from './Demo';
import { Capacity } from './Capacity';
import { Alert } from './Alert';
import { Patterns } from './Patterns';
import { useTypesetting } from './type';
import subs from './subtitles.json';
import timing from './timeline.json';

const flags = { captions: true, voice: true, music: true };
type Options = typeof flags;
type Time = { t: number };

// The front wheel opens into the data, and the last circle resolves to the sun.
const Aperture: React.FC<Time & { x: number; y: number; rev?: boolean; children: React.ReactNode }> = ({
  t,
  x,
  y,
  rev = false,
  children,
}) => {
  const radius = rev ? mix(1810, 0, ease(t, 0, 1.23)) : mix(0, 1910, ease(t, 0, 1.24));
  const opacity = lin(radius, 20, 95) * (1 - lin(radius, 1650, 1850));
  return (
    <>
      <AbsoluteFill style={{ clipPath: `circle(${radius}px at ${x}px ${y}px)`, overflow: 'hidden' }}>
        {children}
      </AbsoluteFill>
      <Stage>
        <g opacity={opacity} transform={`translate(${x} ${y}) rotate(${t * 34})`}>
          <circle r={radius} stroke={rev ? c.sun : c.sea} strokeWidth={14} fill="none" />
          <circle r={radius + 24} stroke={rev ? c.red : c.ink} strokeWidth={3} fill="none" />
          {r(60).map((i) => (
            <path
              key={i}
              transform={`rotate(${i * 6})`}
              d={`M0 ${-radius - 32}v${i % 5 === 0 ? -32 : -12}`}
              stroke={rev ? c.rust : c.sea}
              strokeWidth={3.1}
            />
          ))}
        </g>
      </Stage>
    </>
  );
};

const DataStory = ({ t }: Time) => {
  const snap = ease(t, 67.89, 68.68);
  const link = ease(t, 105.93, 107.51);
  const intoApp = ease(t, 165.02, 165.5);
  const away = ease(t, 222.65, 223.03);
  const shift = mix(-80, 2020, link);
  return (
    <>
      <Grid t={t} />
      {t < 68.69 && (
        <AbsoluteFill
          style={{ clipPath: `inset(${snap * 1080}px 0px 0px 0px)`, opacity: 1 - snap ** 3 }}
        >
          <Patterns t={t} />
        </AbsoluteFill>
      )}
      {t > 67.89 && t < 107.54 && (
        <AbsoluteFill
          style={{ clipPath: `inset(0px 0px ${(1 - snap) * 1080}px ${Math.max(0, shift)}px)` }}
        >
          <Alert t={t} />
        </AbsoluteFill>
      )}
      {t > 106.25 && t < 165.5 && (
        <AbsoluteFill
          style={{
            clipPath: `inset(0px ${Math.max(0, W - shift)}px 0px 0px)`,
            transform: `translateY(${intoApp * -42}px) scale(${1 + intoApp * 0.04})`,
            opacity: 1 - intoApp,
          }}
        >
          <Capacity t={t} />
        </AbsoluteFill>
      )}
      {snap > 0.13 && snap < 0.86 && (
        <Stage>
          <path
            d={`M0 ${1080 * snap}H1920`}
            stroke={c.sea}
            opacity={Math.sin(Math.PI * snap) * 0.42}
            strokeWidth={2}
          />
          <circle r="13" cx={W * snap} cy={1080 * snap} fill={c.red} />
        </Stage>
      )}
      {link > 0 && link < 1 && (
        <Stage>
          <path d={`M${shift} 0V940`} stroke={c.paper} strokeWidth={54} />
          <circle cx={shift} cy={452 - 196 * Math.sin(link * Math.PI)} r={19} fill={c.red} />
        </Stage>
      )}
      {t >= 165 && t < 223 && (
        <AbsoluteFill
          style={{
            background: c.paper,
            clipPath: `circle(${ease(t, 164.98, 165.65) * 1600}px at 630px 565px)`,
            transform: `scale(${1 - 0.08 * away}) translateY(${away * -157}px)`,
            opacity: 1 - away,
          }}
        >
          <Demo t={t} />
        </AbsoluteFill>
      )}
      {t >= 223 && (
        <AbsoluteFill style={{ opacity: away }}>
          <Backtest t={t} />
        </AbsoluteFill>
      )}
    </>
  );
};

function Shots({ t }: Time) {
  if (t < 18.31) return <Opening t={t} />;
  if (t < 19.57)
    return (
      <>
        <Opening t={t} />
        <Aperture x={1545 + Math.min(t - 18.31, 0.37) * 285} y={776} t={t - 18.31}>
          <DataStory t={t} />
        </Aperture>
      </>
    );
  if (t < timing.outroStart) return <DataStory t={t} />;
  if (t < timing.outroStart + 1.24)
    return (
      <>
        <Finale t={t} />
        <Aperture rev x={1440} y={385} t={t - timing.outroStart}>
          <DataStory t={t} />
        </Aperture>
      </>
    );
  return <Finale t={t} />;
}

function Subtitles({ t }: Time) {
  const sub = subs.find(([from, to]) => t >= Number(from) && t < Number(to));
  // The last spoken line is typeset on the street itself.
  if (!sub || t >= timing.thanksAt) return null;
  const text = String(sub[2]);
  const reveal = beats.find((b) => t > b - 2.1 && t < b + 0.27);
  const word = text.indexOf('减少 ');
  if (word !== -1 && reveal) {
    const p = out(t, reveal, reveal + 0.26);
    return (
      <Caption
        line={
          <>
            {text.slice(0, word + 3)}
            <span
              style={{ display: 'inline-block', opacity: p, transform: `translateY(${(1 - p) * 7}px)` }}
            >
              {text.slice(word + 3)}
            </span>
          </>
        }
      />
    );
  }
  return <Caption line={text} />;
}

const Film: React.FC<Options> = ({ captions, voice, music }) => {
  const frame = useCurrentFrame();
  useTypesetting(frame);
  const t = frame / FPS;
  return (
    <AbsoluteFill style={{ background: c.paper, fontFamily: body, color: c.ink }}>
      <Shots t={t} />
      {captions && <Subtitles t={t} />}
      {voice && <Html5Audio src={staticFile('mandarin.m4a')} />}
      {music && <Html5Audio src={staticFile('score.m4a')} />}
    </AbsoluteFill>
  );
};
export const Root = () => (
  <Composition
    id="Dispatch"
    component={Film}
    defaultProps={flags}
    durationInFrames={SECONDS * FPS}
    fps={FPS}
    width={W}
    height={H}
  />
);

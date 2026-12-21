import React from 'react';
import { c, r } from './motion';

const tire = '#142F3A',
  steel = '#426170',
  skin = '#C96F46',
  shoe = '#FCF1CD';
const Wheel = ({ spin = 0 }: { spin: number }) => (
  <g transform={`rotate(${spin})`}>
    <circle r="40" stroke={tire} strokeWidth="6.3" fill="none" />
    <circle r="35.6" stroke="#F3EFE1" strokeWidth="2.2" fill="none" />
    {r(9).map((i) => (
      <path
        key={i}
        transform={`rotate(${20 * i})`}
        d="M-1 -35L1 35"
        stroke={steel}
        strokeWidth=".82"
        opacity=".62"
      />
    ))}
    <path d="M-5 -34H4 M-5 34H4" stroke="#F2AE3E" strokeWidth="3.5" />
    <circle r="5" fill={steel} />
  </g>
);

// Two fixed-length segments connect the hip to a pedal on the turning crank.
function Leg({ phase, front }: { phase: number; front: boolean }) {
  const [ax, ay] = [17 * Math.cos(phase) - 5, 17 * Math.sin(phase) - 3];
  const [hx, hy] = [-22, -65];
  const dx = ax - hx,
    dy = ay - hy,
    l = Math.hypot(dx, dy);
  const h = Math.sqrt(44.7 ** 2 - (l * 0.5) ** 2);
  const kx = hx + dx / 2 + (h * dy) / l,
    ky = hy + dy / 2 - (h * dx) / l;
  return (
    <g strokeLinecap="round" strokeLinejoin="round">
      <path d={`M-3 3L${ax + 2} ${ay + 6}`} stroke={steel} strokeWidth={4} />
      <path
        d={`M${hx} ${hy}L${kx} ${ky}L${ax} ${ay}`}
        fill="none"
        stroke={front ? tire : '#385669'}
        strokeWidth={14.8}
      />
      <path
        d={`M${hx} ${hy}L${kx} ${ky}`}
        fill="none"
        stroke={front ? tire : '#385669'}
        strokeWidth={19}
      />
      <g transform={`translate(${ax} ${ay}) rotate(${12 * Math.cos(phase + 0.8)})`}>
        <path d="M-7 -4L4 -5Q9 0 16 0Q20 2 18 6L-8 6Z" fill={shoe} />
        <path d="M-7 6L18 6" stroke={front ? c.red : c.rust} strokeWidth={3} />
        <path d="M-4 9H9" stroke={tire} strokeWidth={3.5} />
      </g>
    </g>
  );
}

export const Bike: React.FC<{
  travel?: number;
  paint?: string;
  rider?: boolean;
  coat?: string;
  bag?: string;
}> = ({ travel = 0, paint = c.red, rider = false, coat = '#017E74', bag = '#FFB646' }) => {
  const angle = travel / 40,
    phase = angle * 0.46,
    shift = Math.sin(phase * 2) * 1.4;
  return (
    <g strokeLinejoin="round" strokeLinecap="round">
      <ellipse cy={44} rx={106} ry={5} fill="#355D5D" opacity={0.16} />
      {rider && <Leg phase={phase + Math.PI} front={false} />}
      {[-61, 61].map((x) => (
        <g key={x} transform={`translate(${x} 0)`}>
          <Wheel spin={(angle * 180) / Math.PI} />
        </g>
      ))}
      <path
        d="M-103 -15 A45 45 0 0 1 -20 -18 M22 -24 A45 45 0 0 1 99 -24"
        fill="none"
        stroke={steel}
        strokeWidth={3}
      />
      <path d="M-98 -28A45 45 0 0 1 -25 -29L-61 -2Z" fill={paint} />
      <path d="M-84 -34L-64 -14" stroke="#FFF8E9" strokeWidth="4.8" />
      <path d="M-20 -62L-16 -42 M46 -42L39 -76 24 -79" fill="none" stroke={steel} strokeWidth={5} />
      <path
        d="M-62 0L-17 -45L-4 3L-62 0 M-5 2L47 -42 M43 -57L55 -9Q56 0 61 0"
        fill="none"
        stroke={paint}
        strokeWidth={6}
      />
      <path d="M-7 -3L44 -51" stroke={paint} strokeWidth={10} />
      <path d="M9 -18L22 -30" stroke="#FFF4D7" strokeWidth={3} />
      <path d="M-76 -4L-8 -9Q6 -9 7 3Q6 14 -6 14L-67 6Z" fill="#365361" />
      <circle cx={-4} cy={3} r={8.2} fill="#B6D0C8" />
      <circle cx={-4} cy={3} r={4.5} fill={steel} />
      <path d="M-32 -63Q-38 -71 -25 -69L-5 -66Q0 -64 -5 -61H-29Z" fill={tire} />
      <path d="M20 -79L31 -78" stroke={tire} strokeWidth={5.4} />
      <path d="M51 -42L48 -61H82L77 -42Z" fill={tire} />
      <path
        d="M55 -57L57 -46M62 -57L63 -46M70 -57L69 -46M77 -57L75 -46"
        stroke="#B9D5CC"
        strokeWidth={1.7}
        opacity=".72"
      />
      <path d="M48 -62H83" stroke={steel} strokeWidth={3} />
      <circle r={3.6} cx={78} cy={-39} fill="#FFD27B" stroke={steel} strokeWidth={1.5} />
      {rider && (
        <>
          <g transform={`translate(0 ${shift})`}>
            <path d="M7 -116L19 -93L38 -78" stroke="#B76140" strokeWidth={10} fill="none" />
            <path d="M-5 -116L10 -92" stroke="#164451" strokeWidth={16} fill="none" />
            <path d="M-17 -109Q-42 -117 -49 -98L-53 -77Q-53 -69 -44 -68L-27 -65Z" fill="#99503B" />
            <path d="M-17 -113Q-36 -120 -44 -106L-49 -85Q-51 -72 -44 -72L-29 -70Z" fill={bag} />
            <path d="M-45 -92L-37 -89 M-44 -80L-41 -90" stroke="#94604A" strokeWidth="2.5" fill="none" />
            <path d="M-7 -114L-1 -136L13 -131L5 -111Z" fill={skin} />
            <path d="M-36 -67Q-33 -92 -21 -111Q-10 -128 4 -121Q20 -116 10 -95L-7 -61Z" fill={coat} />
            <path d="M-7 -119L-25 -95" stroke="#153D49" strokeWidth="5" fill="none" />
            <path d="M-23 -94L-30 -82" stroke="#153D49" strokeWidth="3" />
            <path
              d="M4 -119Q14 -134 22 -121L37 -128L32 -121L40 -120Q22 -106 4 -119"
              transform="translate(-8 0) scale(-1 1)"
              fill={c.red}
            />
            <path d="M-4 -118L6 -117" stroke="#FFB348" strokeWidth="6" />
            <g transform="translate(8 -139) rotate(12)">
              <path d="M-10 -7Q8 -17 14 -5L15 -1L20 4L15 5L14 11Q11 17 0 14L-10 7Z" fill="#E39263" />
              <path d="M-3 1L2 -6H13L15 -9L6 -15Q-18 -17 -15 1L-9 10L-5 9Z" fill={tire} />
              <circle cx={-5} cy={3} r={3.8} fill={skin} />
              <circle cx={10} cy={0} r={1.35} fill={tire} />
              <path d="M-2 5L7 13L13 8" stroke={tire} strokeWidth={1.5} fill="none" />
              <path d="M-18 0C-24 -22 9 -29 15 -10L18 -5L-9 -2Z" fill={bag} />
              <path d="M-19 0L21 -6" stroke={tire} strokeWidth={2.9} />
              <path d="M-14 -8L-7 -11M-3 -13L3 -14" stroke="#996D37" strokeWidth={2.5} />
            </g>
            <path d={`M11 -91L22 -78L36 ${-77 - shift}`} stroke="#DF8554" fill="none" strokeWidth={10} />
            <path d="M-1 -112L11 -92" stroke={coat} strokeWidth={17} />
            <path d="M5 -88L17 -95" stroke="#F4EEE0" strokeWidth={3.5} />
            <path d="M-9 -111L0 -94" stroke="#0E4651" opacity=".6" strokeWidth="3" />
          </g>
          <circle cx={36} cy={-77} r={5.5} fill="#CB7451" />
          <Leg phase={phase} front />
        </>
      )}
    </g>
  );
};

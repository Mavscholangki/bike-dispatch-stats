import React from 'react';
import data from './data.json';
import {
  c,
  clamp,
  digits,
  Dot,
  ease,
  enter,
  Eyebrow,
  follow,
  L,
  lin,
  mix,
  nfmt,
  out,
  points,
  pulse,
  Rise,
  scaleAt,
  serif,
  Stage,
  Trace,
} from './motion';

const hx = (h: number) => 813 + h * 41;
const hy = (m: number) => 213 + 25 * m;
const baseline = 789;
const px = (hr: number) => 174 + 66.8 * hr;
const py = (n: number) => baseline - n * 0.877;
const palette = [
  '#E1EAE3',
  '#C8E5D7',
  '#ADDBCA',
  '#88CBBB',
  '#62B8AC',
  '#3DACA0',
  '#22958F',
  '#168580',
  '#04716C',
  '#105960',
  '#154D58',
  '#113944',
];

function Calendar({ t }: { t: number }) {
  const morph = ease(t, 32.8, 35.2),
    active = pulse(t, 27.5, 32.8, 0.85);
  const h = follow(t, [27.35, 28.8, 30.35, 32.45], [1, 8, 8, 17]);
  return (
    <g>
      <g opacity={1 - ease(t, 32.5, 33.32)} transform={`translate(${-120 * morph} 0)`}>
        <Rise p={enter(t, 19.25, 1.25)}>
          <L x={126} y={280} s={74} w={790} face={serif}>
            华盛顿特区
          </L>
          <L x={129} y={346} s={36} w={600} fill={c.slate} ls={1}>
            Capital Bikeshare
          </L>
        </Rise>
        <Rise p={enter(t, 20.55, 1)}>
          <L x={122} y={555} s={145} w={690} ls={-6} fill={c.sea}>
            {nfmt(Math.round(out(t, 20.56, 23.4) * data.total))}
          </L>
          <L x={133} y={626} s={39} w={500}>
            条小时租借记录
          </L>
        </Rise>
        <Rise p={enter(t, 23.5, 0.9)}>
          <L x={134} y={779} s={26} w={560} fill={c.slate}>
            每小时平均租借次数
          </L>
          {palette.map((color, i) => (
            <rect key={i} x={134 + i * 30} y={801} width={27} height={17} rx={3} fill={color} />
          ))}
          <L x={134} y={855} s={24} fill={c.slate}>
            少
          </L>
          <L x={491} y={855} s={24} fill={c.slate} anchor="end">
            多
          </L>
        </Rise>
        <L x={130} y={904} s={23} w={490} fill={c.slate}>
          UCI Bike Sharing Dataset　·　CC BY 4.0
        </L>
      </g>
      <g opacity={1 - ease(t, 32.47, 33.23)}>
        {[0, 4, 8, 12, 16, 20, 23].map((i) => (
          <L key={i} x={hx(i) + 20} y={185} s={25} face={digits} anchor="middle" w={550} fill={c.slate}>
            {String(i).padStart(2, '0')} 时
          </L>
        ))}
        {[0, 3, 6, 9, 12, 15, 18, 21].map((i) => (
          <L
            key={i}
            x={hx(0) - 20}
            y={hy(i) + 21}
            face={digits}
            s={25}
            anchor="end"
            fill={i % 12 === 0 ? c.ink : c.slate}
          >
            {i % 12 === 0 ? 2011 + i / 12 + ' 年 1 月' : (i % 12) + 1 + ' 月'}
          </L>
        ))}
        <path d="M809 511H1810" stroke={c.paper} strokeWidth={5} />
      </g>
      {data.monthHour.map((row, m) =>
        row.map((v, i) => {
          const born = out(t, 19 + 0.056 * m + 0.058 * i, 20.45 + 0.056 * m + 0.058 * i);
          const point = lin((v / 752) ** 0.74, 0, 1);
          const fade = ease(t, 33.72 + Math.abs(11.5 - m) * 0.045, 34.6 + Math.abs(11.5 - m) * 0.045);
          const collapse = ease(t, 32.88 + 0.02 * i, 34.64 + 0.02 * i);
          const show = active * (1 - clamp(Math.abs(i - h) - 0.25, 0, 1));
          const x = mix(hx(i) + 20, px(i), morph);
          const y = mix(hy(m) + 10, py(data.work[i]), collapse);
          const width = mix(37, 11, collapse) * born;
          return (
            <rect
              key={m * 24 + i}
              x={x - width / 2}
              y={y - 10 * born}
              width={width}
              height={20 * born}
              rx={3}
              opacity={born * (1 - fade) * (1 - 0.45 * active + 0.45 * show)}
              fill={palette[Math.floor(point * 11.5)]}
            />
          );
        }),
      )}
      <g opacity={active} transform={`translate(${hx(h) - 6} 203)`}>
        <rect width="54" height="615" rx="9" fill="none" stroke={c.red} strokeWidth={4} />
        <path d="M27 617v35" stroke={c.red} strokeWidth={4} />
        <L x={27} y={690} s={32} w={640} anchor="middle" fill={c.rust} face={digits}>
          {String(Math.round(h)).padStart(2, '0')}:00
        </L>
      </g>
    </g>
  );
}

export const Axis: React.FC<{
  opacity?: number;
  ys?: number[];
  x?: (v: number) => number;
  y?: (v: number) => number;
  hours?: number[];
  end?: number;
}> = ({
  opacity = 1,
  ys = [0, 100, 200, 300, 400, 500],
  x = px,
  y = py,
  hours = [0, 4, 8, 12, 16, 20, 23],
  end = 23,
}) => (
  <g opacity={opacity}>
    {ys.map((v) => (
      <g key={v}>
        <path
          d={`M${x(0)} ${y(v)}H${x(end)}`}
          stroke={v === 0 ? '#A8BEBB' : c.hair}
          strokeWidth={v === 0 ? 2.8 : 1.8}
          strokeDasharray={v === 0 ? '' : '6 8'}
        />
        <L x={x(0) - 22} y={y(v) + 9} anchor="end" fill={c.slate} face={digits} w={450} s={27}>
          {v}
        </L>
      </g>
    ))}
    {hours.map((v) => (
      <g key={v}>
        <path d={`M${x(v)} ${y(0) + 4}v9`} stroke="#A8BEBB" strokeWidth={2} />
        <L x={x(v)} y={y(0) + 51} s={27} w={470} anchor="middle" face={digits} fill={c.slate}>
          {String(v).padStart(2, '0')}:00
        </L>
      </g>
    ))}
  </g>
);

const Legend: React.FC<{ x: number; y: number; label: string; color: string; opacity: number }> = ({
  x,
  y,
  label,
  color,
  opacity,
}) => (
  <g opacity={opacity}>
    <path d={`M${x} ${y - 10}h56`} strokeWidth={8} stroke={color} strokeLinecap="round" />
    <circle cx={x + 28} cy={y - 10} r={8} fill={color} stroke={c.paper} strokeWidth={3} />
    <L x={x + 77} y={y} s={32} w={600}>
      {label}
    </L>
  </g>
);

function Daily({ t }: { t: number }) {
  const groups = ease(t, 55.76, 57.54),
    both = ease(t, 45.63, 47.32);
  const v = data.work.map((n, i) => mix(n, data.registered[i], groups));
  const w = data.weekend.map((n, i) => mix(n, data.casual[i], groups));
  const user = groups > 0.5;
  const h = follow(
    t,
    [34.4, 38.55, 41.1, 44.2, 45.25, 48.42, 50.55, 53.71, 56.05, 58.97, 59.35, 61, 63.17, 65.45, 68.42],
    [0, 8, 8, 17, 17, 8, 8, 13, 13, 8, 8, 17, 17, 14, 14],
  );
  const xh = px(h);
  const reveal = follow(t, [33.5, 38.45, 43.9, 45.6], [0, 8, 17, 23]);
  const col = (t > 47.9 && t < 55.9) || t > 63.58 ? c.red : c.sea;
  const areas = [
    {
      id: 'work',
      color: c.sea,
      vals: v,
      p: reveal,
      opacity: 1 - 0.58 * pulse(t, 51.73, 56.65, 0.89) - 0.49 * pulse(t, 63.42, 68.3, 0.82),
    },
    {
      id: 'weekend',
      color: c.red,
      vals: w,
      p: 23 * out(t, 45.75, 49),
      opacity: both * (1 - 0.63 * pulse(t, 57.5, 64.12, 0.86)),
    },
  ];
  const labels: [number, number, number, number, string][] = [
    [37.43, 42.6, 8, 0, '08:00'],
    [43.03, 46.64, 17, 0, '17:00'],
    [47.34, 52, 8, 0, '工作日'],
    [47.8, 52, 8, 1, '周末'],
    [52.06, 55.95, 13, 1, '13:00'],
    [58.36, 64, 8, 0, '08:00'],
    [60.02, 64, 17, 0, '17:00'],
    [64.08, 68.55, 14, 1, '14:00'],
  ];
  const scan = pulse(t, 35, 55.62, 0.61) + pulse(t, 57.55, 68.4, 0.66);
  const focus = ease(t, 34.75, 40) * 0.011 - ease(t, 49, 56) * 0.011;
  return (
    <>
      <g opacity={ease(t, 33.68, 34.94)}>
        <Rise p={enter(t, 33.73, 1.1)}>
          <g opacity={1 - ease(groups, 0, 0.48)} transform={`translate(0 ${-28 * groups})`}>
            <L x={125} y={220} s={76} w={730} ls={-1.6}>
              同一个钟点，两种节奏
            </L>
          </g>
          <g opacity={ease(groups, 0.48, 1)} transform={`translate(0 ${26 * (1 - groups)})`}>
            <L x={125} y={220} s={76} w={730} ls={-1.6}>
              谁在早晚高峰骑车？
            </L>
          </g>
        </Rise>
        <L x={130} y={294} s={27} w={500} fill={c.slate}>
          平均租借次数 / 小时
        </L>
        <g opacity={1 - Math.sin(groups * Math.PI)}>
          <Legend x={1256} y={210} color={c.sea} label={user ? '注册用户' : '普通工作日'} opacity={1} />
          <Legend x={1552} y={210} color={c.red} label={user ? '临时用户' : '周末'} opacity={both} />
        </g>
      </g>
      <g transform={scaleAt(px(11), 560, 1 + focus + 0.003 * Math.sin(t))}>
        <Axis opacity={ease(t, 33.78, 35)} />
        <defs>
          {areas.map((a) => (
            <React.Fragment key={a.id}>
              <clipPath id={a.id}>
                <rect x={px(0) - 10} y="280" width={px(a.p) - px(0) + 11} height="540" />
              </clipPath>
              <linearGradient id={a.id + 'area'} x1="0" y1="0" x2="0" y2="1">
                <stop stopColor={a.color} stopOpacity=".24" />
                <stop offset="1" stopColor={a.color} stopOpacity=".012" />
              </linearGradient>
            </React.Fragment>
          ))}
        </defs>
        <g opacity={scan}>
          <rect x={xh - 29} y={310} width={58} height={479} rx={9} fill={col} opacity=".06" />
          <path d={`M${xh} 310V789`} stroke={col} strokeWidth="2" strokeDasharray="6 7" opacity=".55" />
        </g>
        {areas.map(({ id, color, vals, p, opacity }) => {
          const d = points(vals, px, py);
          return (
            <g key={id} opacity={opacity}>
              <g clipPath={`url(#${id})`}>
                <path d={d + `L${px(23)} ${baseline}H${px(0)}Z`} fill={`url(#${id}area)`} />
                <Trace d={d} width={8} color={color} />
              </g>
              {vals.map((a, i) => (
                <circle
                  key={i}
                  cx={px(i)}
                  cy={py(a)}
                  r={5.5 * enter(t, 34.1 + i * 0.026, 0.72, true)}
                  fill={c.paper}
                  stroke={color}
                  strokeWidth={3.5}
                  opacity={lin(p, i - 0.2, i + 0.1)}
                />
              ))}
            </g>
          );
        })}
        {labels.map(([from, to, hr, j, title]) => {
          const opacity = pulse(t, from, to, 0.49);
          const y = py(areas[j].vals[hr]),
            x = px(hr),
            color = areas[j].color;
          const onLeft = j === 1 && hr !== 13;
          const dx = onLeft ? -297 : 82,
            dy = onLeft ? (hr === 14 ? -155 : -123) : -40;
          const left = x + dx,
            top = y + dy;
          return opacity <= 0 ? null : (
            <g key={from} opacity={opacity}>
              <Dot x={x} y={y} t={t} color={color} k={enter(t, from, 0.72, true)} sz={13} />
              <path
                d={`M${x + (onLeft ? -17 : 17)} ${y - 6} L${left + (onLeft ? 221 : -14)} ${top + 11}`}
                stroke={color}
                strokeWidth={2.3}
                fill="none"
              />
              <Rise p={enter(t, from, 0.95, true)} dy={12}>
                <rect
                  x={left - 8}
                  y={top - 39}
                  width={234}
                  height={68}
                  fill={c.paper}
                  opacity=".95"
                  rx={9}
                />
                <L x={left} y={top + 9} s={26} face={digits} fill={c.slate}>
                  {title}
                </L>
                <L x={left + 100} y={top + 14} s={49} w={715} fill={j ? c.rust : c.sea}>
                  {nfmt(Math.round(areas[j].vals[hr]))}
                </L>
              </Rise>
            </g>
          );
        })}
      </g>
      <g opacity={ease(t, 35.4, 37.1)}>
        <L x={129} y={905} s={25} w={450} fill={c.slate}>
          {user ? '全部日期，按用户类型分别计算' : '按日期类型分组，使用有记录的小时计算平均值'}
        </L>
        <L x={1775} y={905} anchor="end" s={25} w={500} fill={c.slate}>
          华盛顿特区当地时间
        </L>
      </g>
    </>
  );
}

export function Patterns({ t }: { t: number }) {
  return (
    <Stage>
      <Eyebrow t={t} title="骑行规律" right="Capital Bikeshare　/　2011 至 2012 年" />
      {t < 35.3 && <Calendar t={t} />}
      {t > 32.95 && <Daily t={t} />}
    </Stage>
  );
}

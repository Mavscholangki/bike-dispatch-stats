import React from 'react';
import { line } from 'd3-shape';
import d from './data.json';
import { scores } from './report.json';
import {
  c,
  digits,
  Dot,
  ease,
  enter,
  Eyebrow,
  L,
  lin,
  mix,
  nfmt,
  out,
  pulse,
  r,
  Rise,
  scaleAt,
  Stage,
  Trace,
} from './motion';

function Threshold({ t }: { t: number }) {
  const x = (n: number) => 151 + n * 16.15;
  const floor = 775;
  const y = (n: number) => floor - n * 0.505;
  const level = y(d.cutoff);
  const mark = enter(t, 78.1, 1.13, true);
  const divide = ease(t, 72.35, 74.35);
  const focus = ease(t, 77.3, 79.5);
  const p = out(t, 69.25, 72.66);
  return (
    <>
      <Rise p={enter(t, 67.96, 1.04)}>
        <L x={125} y={214} s={74} w={726}>
          多忙才算高峰？
        </L>
      </Rise>
      <g opacity={divide}>
        <path d="M135 275H814" stroke={c.hair} strokeWidth="7" strokeLinecap="round" />
        <path
          d={`M135 275H${135 + 679 * (d.train / d.total) * divide}`}
          stroke={c.sea}
          strokeWidth="8"
          strokeLinecap="round"
        />
        <L x={133} y={337} s={31} fill={c.sea} w={620}>
          训练集　{nfmt(d.train)} 小时
        </L>
        <L x={516} y={337} s={31} fill={c.slate}>
          测试集　{nfmt(d.test)} 小时
        </L>
      </g>
      <g transform={scaleAt(x(75), 600, 1 + 0.013 * focus)}>
        <path d={`M${x(0) - 8} ${floor}H${x(100) + 9}`} stroke="#9FB6B5" strokeWidth={2} />
        <L x={x(0) - 5} y={floor + 51} s={27} fill={c.slate}>
          最少
        </L>
        <L x={x(100) + 8} y={floor + 51} s={27} fill={c.slate} anchor="end">
          最多
        </L>
        <L x={x(50)} y={floor + 51} anchor="middle" fill={c.slate} s={27}>
          租借次数从少到多
        </L>
        {d.quantiles.map((v, i) => {
          const h = Math.max(2, floor - y(v)) * enter(t, 68.46 + 0.035 * i, 1.05, true);
          const sel = i >= 75 && focus > 0;
          return (
            <g key={i}>
              <rect
                x={x(i) - 5.4}
                y={floor - h}
                width={10.8}
                height={h}
                rx={4}
                fill={c.sea}
                opacity={sel ? 1 - focus : 0.66}
              />
              {sel && (
                <rect
                  x={x(i) - 5.4}
                  y={floor - h}
                  width={10.8}
                  height={h}
                  rx={4}
                  fill={c.red}
                  opacity={focus}
                />
              )}
            </g>
          );
        })}
        <g opacity={p * (1 - ease(t, 76.7, 78.1))}>
          <L
            alpha={out(t, 72.52, 73.27)}
            x={x(100) - 33}
            y={y(d.quantiles[100]) + 3}
            s={34}
            w={600}
            anchor="end"
            fill={c.sea}
          >
            {d.quantiles[100]} 次
          </L>
          <L x={x(50)} y={y(d.quantiles[50]) - 29} s={28} w={540} fill={c.sea} anchor="middle">
            中位数　{d.quantiles[50]} 次
          </L>
        </g>
        <g opacity={focus}>
          <path
            d={`M${x(0)} ${level}H${mix(x(0), x(75), focus)}V${floor + 7}`}
            fill="none"
            stroke={c.rust}
            strokeWidth="3"
            strokeDasharray="10 8"
          />
          <Dot t={t} x={x(75)} y={level} k={mark} color={c.red} sz={14} />
          <L x={x(75)} y={floor + 52} s={30} w={660} fill={c.rust} anchor="middle">
            第 75 百分位
          </L>
        </g>
        <Rise p={mark}>
          <L x={136} y={level - 38} s={145} w={710} ls={-4} fill={c.rust}>
            {d.cutoff}
          </L>
          <L x={419} y={level - 49} s={41} w={550}>
            次 / 小时
          </L>
          <L x={133} y={level + 63} s={29} fill={c.slate}>
            达到这条线就记为高负荷
          </L>
        </Rise>
        <Rise p={enter(t, 82.42, 0.9, true)}>
          <path d={`M${x(75)} 432V393H${x(100)}V432`} stroke={c.red} strokeWidth={3} fill="none" />
          <rect x={x(75) - 10} y={315} width={390} height={66} fill={c.paper} rx={9} />
          <L x={x(86.4)} y={361} s={36} w={600} anchor="middle" fill={c.rust}>
            最忙的约四分之一
          </L>
        </Rise>
      </g>
      <L x={129} y={905} s={25} w={470} fill={c.slate}>
        训练集每小时租借量的百分位数
      </L>
    </>
  );
}

export const ClockFace = ({ t }: { t: number }) => (
  <g stroke={c.ink} fill="none" strokeLinecap="round">
    <circle r="49" strokeWidth="4.5" fill={c.paper} />
    {r(12).map((i) => (
      <path key={i} d="M0 -42V-36" transform={`rotate(${30 * i})`} strokeWidth={i % 3 === 0 ? 4 : 2.5} />
    ))}
    <path d="M0 0V-25" strokeWidth={6} transform={`rotate(${240 + t / 12})`} />
    <path d="M0 0V-34" strokeWidth={4.5} transform={`rotate(${t})`} />
    <circle r={5} fill={c.red} stroke="none" />
  </g>
);
const Weather = ({ t }: { t: number }) => (
  <g>
    <g transform={`translate(11 -11) rotate(${t * 10})`}>
      <circle r="28" fill={c.sun} />
      {r(12).map((i) => (
        <path
          key={i}
          d="M0 -38V-47"
          stroke={c.red}
          strokeWidth={4}
          transform={`rotate(${i * 30})`}
          strokeLinecap="round"
        />
      ))}
    </g>
    <path
      d="M-37 37A17 17 0 0 1 -38 3A26 26 0 0 1 13 1A19 19 0 1 1 16 37Z"
      fill="#D7EBE6"
      stroke={c.ink}
      strokeWidth="4"
    />
  </g>
);
const DateIcon = () => (
  <g fill={c.paper} stroke={c.ink} strokeWidth={4} strokeLinecap="round">
    <rect x="-48" y="-38" width="96" height="82" rx="12" />
    <path d="M-47 -12H47 M-24 -48V-28 M24 -48V-28" />
    {r(6).map((i) => (
      <circle
        key={i}
        cx={-22 + (i % 3) * 22}
        cy={i > 2 ? 25 : 5}
        r={5}
        fill={i === 1 ? c.red : c.sea}
        stroke="none"
      />
    ))}
  </g>
);

const fx = (x: number) => 191 + x * 617,
  fy = (y: number) => 799 - 456 * y;
const roc = line<number[]>()
  .x((p) => fx(p[0]))
  .y((p) => fy(p[1]))(d.roc)!;

function Models({ t }: { t: number }) {
  const result = ease(t, 93.55, 95.28),
    recall = ease(t, 99.94, 101.41);
  const label = ['时段', '日期类型', '天气'];
  const y = [365, 539, 713];
  const ch = lin(t, 86.5, 87.13);
  return (
    <>
      <g opacity={ch}>
        <g opacity={1 - ease(t, 93.55, 94.37)} transform={`translate(0 ${-26 * result})`}>
          <L x={125} y={218} s={73} w={720}>
            提前估计高负荷概率
          </L>
        </g>
        <Rise p={enter(t, 94.35, 0.9)}>
          <L x={125} y={218} s={71} w={720}>
            哪种模型最能识别高峰？
          </L>
        </Rise>
      </g>
      <g opacity={1 - ease(t, 93.65, 94.35)}>
        {label.map((name, i) => (
          <Rise key={name} p={enter(t, 86.74 + i * 1.01, 1.01, true)} dy={22}>
            <g transform={`translate(224 ${y[i]})`}>
              {
                [
                  <ClockFace key="clock" t={Math.min(360, Math.max(0, 90 * (t - 86.7)))} />,
                  <DateIcon key="date" />,
                  <Weather key="weather" t={t} />,
                ][i]
              }
              <L x={92} y={16} s={47} w={560}>
                {name}
              </L>
            </g>
            <Trace
              d={`M554 ${y[i]}C674 ${y[i]} 698 539 820 539`}
              width={5}
              color="#7EB1A8"
              p={out(t, 87.4 + i * 0.98, 88.99 + i * 0.98)}
            />
          </Rise>
        ))}
        {scores.map((model, i) => {
          const p = out(t, 90.1 + i * 0.27, 91.64 + i * 0.27);
          const flow = ((t - 90) * 0.53 + i * 0.19) % 1;
          return (
            <React.Fragment key={model.name}>
              <Trace
                d={`M820 539C998 539 994 ${y[i]} 1156 ${y[i]}`}
                width={5}
                color={i === 0 ? c.sea : c.lake}
                p={p}
              />
              {p > 0.98 && (
                <circle
                  cx={mix(820, 1156, flow)}
                  cy={mix(539, y[i], ease(flow, 0.05, 0.95))}
                  r={8}
                  fill={c.red}
                  opacity={Math.sin(flow * Math.PI)}
                />
              )}
            </React.Fragment>
          );
        })}
        <Dot t={t} x={820} y={539} k={enter(t, 89.65, 1, true)} color={c.red} sz={18} />
        <L x={130} y={892} s={27} fill={c.slate}>
          其他输入包括季节、年份、温度、湿度和风速
        </L>
      </g>
      {scores.map((model, i) => {
        const y0 = y[i] + 14,
          yp = mix(y0, 362 + i * 171, result);
        const count = out(t, 94.4 + i * 0.24, 96.14 + i * 0.24);
        const x = mix(1217, 1003, result);
        const color = i === 0 ? c.sea : c.slate;
        return (
          <g
            key={i}
            opacity={out(t, 90.78 + i * 0.36, 91.66 + i * 0.36) * (1 - (i === 0 ? 0 : 0.68 * recall))}
            transform={`translate(${x} ${yp})`}
          >
            <L
              x={0}
              y={0}
              s={50}
              w={i === 0 && result > 0.8 ? 640 : 535}
              fill={i === 0 && result > 0.8 ? c.sea : c.ink}
            >
              {model.name}
            </L>
            <g opacity={ease(t, 94.39, 95.13)}>
              <L x={717} y={0} s={55} w={670} face={digits} anchor="end" fill={color}>
                {(model.auc * count).toFixed(4)}
              </L>
              <path d="M0 46H717" stroke="#DBE4DF" strokeWidth={12} strokeLinecap="round" />
              <path
                d={`M0 46H${717 * model.auc * count}`}
                stroke={i === 0 ? c.sea : c.grayBlue}
                strokeWidth={12}
                strokeLinecap="round"
              />
            </g>
          </g>
        );
      })}
      <g opacity={ease(t, 94.39, 95.13)}>
        <L x={1720} y={273} s={26} face={digits} w={530} anchor="end" fill={c.slate}>
          AUC　越大，区分能力越强
        </L>
        <L x={138} y={297} s={29} fill={c.sea} w={600}>
          逻辑回归的 ROC 曲线
        </L>
        {[0, 0.25, 0.5, 0.75, 1].map((n) => (
          <g key={n}>
            <path
              d={`M191 ${fy(n)}H808M${fx(n)} 343V799`}
              stroke={c.hair}
              strokeWidth={1.9}
              fill="none"
            />
            <L x={164} y={fy(n) + 9} s={25} face={digits} anchor="end" fill={c.slate}>
              {n * 100}%
            </L>
            <L x={fx(n)} y={839} s={25} face={digits} anchor="middle" fill={c.slate}>
              {n * 100}%
            </L>
          </g>
        ))}
        <path d="M191 799L808 343" strokeDasharray="8 9" stroke={c.grayBlue} strokeWidth={2.5} />
        <Trace d={roc} p={out(t, 94.03, 97.54)} width={6.6} />
        <L x={498} y={893} s={26} anchor="middle" fill={c.slate}>
          横轴为误报率，纵轴为召回率
        </L>
        <g opacity={recall}>
          <rect x={420} y={543} width={346} height={188} rx="13" fill={c.paper} opacity=".96" />
          <path
            d={`M${fx(d.fpr)} ${fy(d.recall)}Q298 602 420 606`}
            stroke={c.red}
            strokeWidth={3}
            fill="none"
          />
          <Dot x={fx(d.fpr)} y={fy(d.recall)} t={t} k={enter(t, 100, 1, true)} color={c.red} sz={14} />
          <L x={453} y={604} s={31} w={600} fill={c.rust}>
            召回率
          </L>
          <L x={448} y={697} s={80} w={700} fill={c.rust}>
            {(d.recall * 100).toFixed(2)}%
          </L>
          <L x={1003} y={881} s={36} fill={c.ink} w={560}>
            预测概率达到{' '}
            <tspan fill={c.rust} fontWeight={700}>
              50%
            </tspan>{' '}
            时启动预警
          </L>
        </g>
        <g opacity={1 - recall}>
          <L x={1004} y={881} s={30} fill={c.slate}>
            三种模型使用同一份测试数据
          </L>
        </g>
      </g>
    </>
  );
}

export const Alert = ({ t }: { t: number }) => {
  const change = ease(t, 85.96, 87.01);
  return (
    <Stage>
      <Eyebrow
        title="高峰预警"
        t={t}
        right={t < 86.5 ? '按天随机划分训练集与测试集' : `测试集　${nfmt(d.test)} 小时`}
      />
      {change < 1 && (
        <g opacity={1 - ease(t, 86.04, 86.5)} transform={`translate(0 ${change * 60})`}>
          <Threshold t={t} />
        </g>
      )}
      {t > 86.34 && <Models t={t} />}
      {t > 85.83 && t < 88.75 && (
        <g opacity={pulse(t, 85.83, 88.75, 0.47)}>
          {d.quantiles.map((v, i) => {
            const f = ease(t, 85.87 + i * 0.004, 87.53 + i * 0.008);
            const lift = Math.sin(f * Math.PI);
            const sx = 151 + 16.15 * i,
              sy = 775 - v * 0.505;
            const cy = 539 + ((i % 3) - 1) * 160;
            const height = mix(0.505 * v, 11, out(f, 0, 0.37));
            return (
              <rect
                key={i}
                x={mix(sx, 826, f) - 5}
                y={mix(sy, cy, f) - lift * 175}
                width={10}
                height={height}
                rx={5}
                fill={i < 75 ? c.sea : c.red}
                opacity={0.8 * (1 - ease(f, 0.78, 1))}
              />
            );
          })}
        </g>
      )}
    </Stage>
  );
};

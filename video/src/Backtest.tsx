import d from './data.json';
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
  Stage,
  Trace,
} from './motion';

const day = d.hourly;
const strategies = ['全年固定', '分小时历史', '模型动态'];
const colors = ['#547185', '#596EAE', c.sea];
const back = d.comparison;

function Example({ t }: { t: number }) {
  const pick = t < 235.44 ? 0 : t < 239.58 ? 1 : 2;
  const p1 = ease(t, 235.15, 236.69),
    p2 = ease(t, 239.31, 241.07);
  const initial = out(t, 229.73, 231.25);
  const vals = day.fixed.map((v, i) => mix(mix(v, day.hourly[i], p1), day.dynamic[i], p2));
  const y = (v: number) => 794 - v * 0.49;
  const x = (j: number) => 204 + 40.9 * j;
  const hour = 17,
    actual = day.actual[hour],
    gap = actual - vals[hour];
  const marker = out(t, 226.32, 227.38);
  const show = enter(t, 222.78, 1.13);
  const clocks = follow(t, [223.05, 225.39, 226.39], [0, 16, 17]);
  const step = lin(t, 229.58, 230.45);
  const info = 1 - Math.sin(Math.PI * p1) - Math.sin(Math.PI * p2);
  const draw = t < 229.6 ? 0 : out(t, 229.8, 231.56);
  const achieved = gap <= 0;
  return (
    <>
      <Rise p={show}>
        <L x={125} y={217} w={715} s={68}>
          把三种方案放进同一个小时
        </L>
        <L x={132} y={295} s={27} fill={c.slate}>
          租借次数与模拟备车量
        </L>
        <L x={1156} y={295} s={27} anchor="end" fill={c.slate}>
          {d.exampleDate}　普通工作日
        </L>
      </Rise>
      <g transform={scaleAt(x(17), 560, 1 + 0.006 * Math.sin(t * 0.8))}>
        {[0, 200, 400, 600, 800].map((v) => (
          <g key={v} opacity={show}>
            <path d={`M178 ${y(v)}H1171`} stroke={c.hair} strokeDasharray="6 7" strokeWidth={2} />
            <L x={156} y={y(v) + 8} s={25} fill={c.slate} anchor="end" face={digits}>
              {v}
            </L>
          </g>
        ))}
        {day.actual.map((v, i) => {
          const height = enter(t, 223.01 + 0.098 * i, 1.25, true) * 0.49 * v;
          return (
            <g key={i}>
              <rect
                x={x(i) - 13.8}
                y={794 - height}
                width={27.6}
                height={height}
                rx={5}
                fill="#ADCAC6"
              />
              {i === hour && (
                <rect
                  x={x(i) - 13.8}
                  y={794 - height}
                  width={27.6}
                  height={height}
                  rx={5}
                  fill={c.red}
                  opacity={marker}
                />
              )}
              {i % 4 === 0 && (
                <L x={x(i)} y={841} s={25} w={500} fill={c.slate} face={digits} anchor="middle">
                  {String(i).padStart(2, '0')}:00
                </L>
              )}
            </g>
          );
        })}
        <g opacity={marker}>
          <rect x={x(17) - 26} y={338} width="52" height="456" fill={c.red} opacity=".068" />
          <L x={x(17)} y={364} s={29} face={digits} w={670} anchor="middle" fill={c.rust}>
            {actual}
          </L>
        </g>
        <Trace d={points(vals, x, y)} color={colors[pick]} width={7.4} p={draw} />
        <g opacity={lin(draw, 0.84, 0.99)}>
          <Dot t={t} x={x(hour)} y={y(vals[hour])} color={colors[pick]} sz={12} />
          {gap > 55 && (
            <path
              d={`M${x(17) + 45} ${y(actual)}h15V${y(vals[17])}h-15`}
              fill="none"
              stroke={c.rust}
              strokeWidth={4}
            />
          )}
        </g>
      </g>
      <g transform="translate(1274 0)">
        <Rise p={show}>
          <L x={0} y={347} s={33} fill={c.slate}>
            当日{' '}
            <tspan fontFamily={digits} fontWeight={660}>
              {String(Math.round(clocks)).padStart(2, '0')}:00
            </tspan>
            　实际租借
          </L>
          <L x={-6} y={487} s={135} w={700} fill={c.rust} ls={-4}>
            {nfmt(day.actual[Math.round(clocks)])}
          </L>
          <L x={279} y={483} s={38}>
            次
          </L>
        </Rise>
        <g opacity={step}>
          <path d="M0 530H465" stroke={c.hair} strokeWidth={2} />
          <g opacity={info}>
            <path d="M0 583H51" stroke={colors[pick]} strokeWidth={7} strokeLinecap="round" />
            <L x={72} y={595} s={34} w={565} fill={colors[pick]}>
              {strategies[pick]}备车
            </L>
          </g>
          <L x={-4} y={704} s={95} w={665} ls={-2} fill={colors[pick]}>
            {nfmt(vals[hour] * initial, 1)}
          </L>
          <L x={274} y={702} s={37}>
            辆
          </L>
        </g>
        <Rise p={enter(t, 231.11, 0.95, true)}>
          <L x={1} y={802} s={39} w={630} fill={achieved ? c.sea : c.rust} alpha={info}>
            {achieved ? '够用，余下 ' : '还差 '}
            {nfmt(Math.abs(gap), 1)} 辆
          </L>
        </Rise>
      </g>
      <L x={131} y={913} s={25} w={460} fill={c.slate}>
        历史模拟　·　以测试集中 2012 年 6 月的第一个普通工作日为例
      </L>
    </>
  );
}

const metricKeys = ['mean_allocated', 'mean_shortage', 'mean_surplus'] as const;
const labels = ['平均备车量', '平均短缺', '平均冗余'];
export const beats = [263.32, 267.16, 271.47];
const cols = [424, 896, 1368];

function Reduction({ t, i }: { t: number; i: number }) {
  const local = t - beats[i];
  const arrival = enter(local, 0, 0.76, true);
  const score = d.reductions[i];
  const number = score * out(local, 0, 0.5);
  const sz = 1 + 0.036 * Math.sin(Math.PI * clamp(local / 0.77));
  const p = clamp(arrival);
  const x = cols[i] + 178;
  return (
    <g opacity={p} transform={`translate(${x} ${404 + (1 - arrival) * 57}) scale(${sz})`}>
      <L x={0} y={10} s={109} w={715} ls={-4.6} fill={c.sea} anchor="middle">
        −{number.toFixed(1)}
        <tspan fontSize={62} dx={5}>
          %
        </tspan>
      </L>
      <path d="M-184 52H184" stroke={c.mint} strokeWidth={4} strokeLinecap="round" />
    </g>
  );
}

function Summary({ t }: { t: number }) {
  const p = ease(t, 258.67, 260.27);
  const verdict = pulse(t, 255.37, 259.4, 0.69);
  const rate = out(t, 248.35, 250.06);
  const show = enter(t, 244.13, 1.1);
  const badge = 1 - ease(t, 258.54, 259.29);
  const old = 1 - ease(t, 258.76, 259.67);
  return (
    <>
      <g opacity={badge}>
        <Rise p={show}>
          <L x={124} y={215} s={68} w={724}>
            有多少小时，备的车够用？
          </L>
          <L x={134} y={301} s={30} fill={c.slate}>
            方案
          </L>
          <L x={448} y={301} s={30} fill={c.slate}>
            平均备车量（辆 / 小时）
          </L>
          <L x={1748} y={301} anchor="end" s={30} fill={c.slate}>
            达标率
          </L>
        </Rise>
        <g opacity={verdict}>
          <path d="M1330 820H1751" stroke={c.red} strokeWidth={3} />
          <L x={1754} y={873} s={38} w={650} fill={c.rust} anchor="end">
            少了 0.5 个百分点
          </L>
        </g>
      </g>
      <Rise p={enter(t, 259.33, 1.02)}>
        <L x={128} y={212} w={725} s={68}>
          从固定备车到动态备车
        </L>
        <L x={1772} y={207} s={27} w={480} anchor="end" fill={c.slate}>
          每小时平均值　/　辆
        </L>
      </Rise>
      {metricKeys.map((key, i) => {
        const growth = enter(t, 259.7 + i * 0.73, 1.03, true);
        const level = i === 0 ? p : growth;
        return (
          <g key={key}>
            <g opacity={clamp(level)}>
              <L x={cols[i] + 178} y={300} s={36} w={620} anchor="middle">
                {labels[i]}
              </L>
              {i > 0 && <path d={`M${cols[i] - 55} 268V781`} stroke={c.hair} strokeWidth={2} />}
            </g>
            {back.map((row, j) => {
              const arrive = enter(t, 245.08 + j * 0.48, 1.35, true);
              const align = enter(t, 259.72 + i * 0.73 + j * 0.1, 1.05, true);
              const progress = i === 0 ? arrive : align;
              const y = mix(410 + j * 162, 539 + j * 103, p);
              const x = i === 0 ? mix(451, cols[i], p) : cols[i];
              const color = colors[j];
              const width = ((mix(695, 201, i === 0 ? p : 1) * row[key]) / back[0][key]) * progress;
              const barHeight = mix(54, 25, p);
              const numX = mix(1452, cols[i] + 376, p);
              const display =
                row[key] *
                out(
                  t,
                  i === 0 ? 245.08 + j * 0.48 : 259.7 + i * 0.73 + j * 0.1,
                  i === 0 ? 246.21 + j * 0.48 : 260.69 + i * 0.73 + j * 0.1,
                );
              const hitRate = out(t, 248.25 + j * 0.82, 249.3 + j * 0.82);
              return (
                <g key={row.strategy} opacity={clamp(progress)}>
                  {i === 0 && (
                    <>
                      <path d={`M132 ${y - 82}H1752`} stroke={c.hair} strokeWidth={2} opacity={old} />
                      <L
                        x={133}
                        y={y + mix(19, 14, p)}
                        s={mix(46, 38, p)}
                        w={j === 2 ? 670 : 550}
                        fill={j === 2 ? c.sea : c.ink}
                      >
                        {strategies[j]}
                      </L>
                    </>
                  )}
                  <rect
                    x={x}
                    y={y - barHeight / 2}
                    width={Math.max(0, width)}
                    height={barHeight}
                    rx={mix(10, 5, p)}
                    fill={color}
                  />
                  <L
                    x={numX}
                    y={y + mix(24, 15, p)}
                    w={640}
                    s={mix(64, 41, p)}
                    face={digits}
                    fill={j === 2 ? c.sea : c.ink}
                    anchor="end"
                  >
                    {display.toFixed(2)}
                  </L>
                  {i === 0 && (
                    <g opacity={old * hitRate}>
                      <L
                        x={1755}
                        y={y + 25}
                        s={70}
                        w={680}
                        fill={j === 2 ? c.sea : c.ink}
                        anchor="end"
                        face={digits}
                      >
                        {(100 * row.fulfill_rate * hitRate).toFixed(1)}%
                      </L>
                    </g>
                  )}
                </g>
              );
            })}
            {level > 0 && <Reduction t={t} i={i} />}
          </g>
        );
      })}
      <g opacity={ease(t, 259.55, 260.27)}>
        <L x={131} y={842} s={33} fill={c.ink} w={560}>
          达标率　<tspan fill={c.slate}>固定 90.7%</tspan>　<tspan fill={c.sea}>动态 90.2%</tspan>
        </L>
        <L x={1770} y={843} anchor="end" s={28} fill={c.slate}>
          降幅以全年固定方案为基准
        </L>
      </g>
      <g opacity={1 - ease(t, 258.63, 259.44)}>
        <L x={132} y={868} w={540} s={32} alpha={rate}>
          达标率　=　没有短缺的小时数　÷　全部测试小时数
        </L>
      </g>
      <L x={131} y={916} s={26} w={500} fill={c.slate} alpha={1 - ease(t, 273.63, 274.02)}>
        历史模拟　·　每小时的备车量降幅不能直接用来缩减实体车队。
      </L>
    </>
  );
}

export function Backtest({ t }: { t: number }) {
  const change = ease(t, 244.07, 245.2);
  return (
    <Stage>
      <Eyebrow
        t={t}
        title="三种备车策略"
        right={`历史回测　/　${nfmt(d.test)} 小时　/　目标保障率 90%`}
      />
      <defs>
        <clipPath id="dayPlot">
          <rect y={1080 * change} width={1920} height={1080} />
        </clipPath>
        <clipPath id="comparePlot">
          <rect width={1920} height={1080 * change} />
        </clipPath>
      </defs>
      {change < 1 && (
        <g clipPath="url(#dayPlot)">
          <Example t={t} />
        </g>
      )}
      {change > 0 && (
        <g clipPath="url(#comparePlot)">
          <Summary t={t} />
        </g>
      )}
      {change > 0.13 && change < 0.86 && (
        <path
          d={`M133 ${1080 * change}H1752`}
          stroke={c.sea}
          strokeWidth={4}
          opacity={Math.sin(Math.PI * change)}
        />
      )}
    </Stage>
  );
}

import { Bike } from './Bike';
import { ClockFace } from './Alert';
import d from './data.json';
import { recommended } from './report.json';
import {
  c,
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
  r,
  Rise,
  scaleAt,
  serif,
  Stage,
  Trace,
} from './motion';

const m = d.morning;

function Forecast({ t }: { t: number }) {
  const scene = ease(t, 110.03, 111.36),
    split = ease(t, 114.28, 114.86);
  const unite = out(t, 118.73, 119.97);
  const pos = follow(t, [107, 110, 111.6, 113.7, 115.11], [1394, 1368, 1410, 1410, 1654]);
  const y = follow(t, [107, 110, 111.6, 113.7, 115.11], [505, 519, 536, 536, 109]);
  const k = follow(t, [106.89, 108.65, 113.61, 115.07], [0.42, 1, 1.025, 0.215]);
  const start = enter(t, 106.34, 1.18, true);
  const p = out(t, 107.2, 109.64);
  const load = m.alert_prob;
  return (
    <>
      <g opacity={1 - ease(t, 110.03, 110.59)} transform={`translate(0 ${-scene * 70})`}>
        <Rise p={start}>
          <L x={119} y={416} s={107} w={780} face={serif}>
            预警之后，
          </L>
          <L x={118} y={574} s={134} w={790} face={serif}>
            备多少车？
          </L>
        </Rise>
        <Trace d="M134 626Q424 606 763 626" color={c.red} p={out(t, 107.9, 109.31)} width={9} />
      </g>
      <g
        opacity={ease(t, 110.62, 111.21) * (1 - ease(t, 113.66, 114.28))}
        transform={`translate(0 ${(1 - scene) * 63})`}
      >
        <g transform="translate(212 347) scale(1.51)">
          <ClockFace t={0} />
        </g>
        <L x={333} y={400} s={163} w={650} ls={-7}>
          08:00
        </L>
        <L x={133} y={553} s={67} w={620}>
          普通工作日　晴
        </L>
        <path d="M132 614H829" stroke={c.hair} strokeWidth={2} />
        <L x={134} y={686} s={34} fill={c.slate}>
          6 月　　15.5 °C　　湿度 63%　　风速 13 km/h
        </L>
        <L x={132} y={888} s={28} fill={c.slate}>
          决策台默认情景　·　2012 年夏季
        </L>
      </g>
      <g
        transform={`translate(${pos} ${y}) scale(${k})`}
        opacity={lin(t, 106.54, 107.12) * (1 - ease(t, 113.98, 114.94))}
      >
        {r(80).map((i) => (
          <path
            key={i}
            d={i % 10 === 0 ? 'M0 -333V-365' : 'M0 -341V-353'}
            transform={`rotate(${4.5 * i})`}
            stroke={c.slate}
            strokeWidth={i % 10 === 0 ? 4 : 2}
            opacity=".66"
          />
        ))}
        <circle r={296} pathLength={1} fill="none" stroke={c.hair} strokeWidth={36} />
        <circle
          r={296}
          pathLength={1}
          fill="none"
          stroke={c.red}
          strokeWidth={36}
          strokeLinecap="round"
          strokeDasharray={`${load * p} 1`}
          transform="rotate(-90)"
        />
        <g transform={`rotate(${load * 360 * p}) translate(0 -296)`}>
          <circle r={23} stroke={c.paper} fill={c.red} strokeWidth={7} />
        </g>
        <L x={0} y={-93} w={570} s={38} anchor="middle" fill={c.slate}>
          高负荷概率
        </L>
        <L x={0} y={57} w={695} s={137} anchor="middle" ls={-4.4} fill={c.ink}>
          {(100 * p * load).toFixed(1)}%
        </L>
        <L x={0} y={157} s={44} anchor="middle" w={680} fill={c.rust} alpha={out(t, 108.45, 109.68)}>
          启动预警
        </L>
      </g>
      {t > 113.75 && (
        <g opacity={split}>
          <L x={121} y={217} s={70} w={715}>
            两群人，分开预测
          </L>
          <L x={1780} y={102} s={29} w={540} fill={c.slate} anchor="end">
            工作日　08:00　晴
          </L>
          {[m.registered_pred, m.casual_pred].map((v, i) => {
            const active = enter(t, 114.24 + i * 1.58, 1.03, true);
            const posY = 423 + i * 304,
              color = i ? c.red : c.sea;
            const draw = out(t, 115.05 + 1.55 * i, 117.35 + 1.55 * i);
            return (
              <g key={i}>
                <Rise p={active} dx={-70} dy={0}>
                  <g transform={`translate(268 ${posY + 68}) scale(1.17)`}>
                    <Bike rider paint={i ? c.sea : c.red} coat={color} travel={82 * (1 - active)} />
                  </g>
                  <L x={473} y={posY - 45} s={34} w={540} fill={c.slate}>
                    {i ? '临时用户' : '注册用户'}
                  </L>
                  <L x={466} y={posY + 64} s={103} w={680} fill={i ? c.rust : c.sea}>
                    {nfmt(v * out(t, 114.81 + i * 1.65, 116.8 + i * 1.65), 1)}
                  </L>
                </Rise>
                <Trace
                  d={`M818 ${posY + 5} C1009 ${posY + 5} 989 573 1180 573`}
                  color={color}
                  width={8}
                  p={draw}
                />
              </g>
            );
          })}
          <g opacity={out(t, 118.35, 119.1)}>
            <circle cx="1175" cy="573" r="45" fill={c.ink} />
            <path
              d="M1154 573H1196M1175 552V594"
              stroke={c.paper}
              strokeWidth={7}
              strokeLinecap="round"
            />
          </g>
          <Rise p={enter(t, 118.81, 1.19, true)}>
            <L x={1300} y={474} s={35} fill={c.slate}>
              这一小时的总需求
            </L>
            {t < 122.5 && (
              <L x={1669} y={614} s={134} w={638} face={digits} anchor="end">
                {nfmt(unite * m.total_pred, 1)}
              </L>
            )}
            <L x={1704} y={610} w={560} s={39}>
              次
            </L>
            <path d="M1300 689H1754" stroke={c.red} strokeWidth={17} strokeLinecap="round" />
            <path
              d={`M1300 689H${1300 + 454 * m.registered_share}`}
              stroke={c.sea}
              strokeWidth={17}
              strokeLinecap="round"
            />
          </Rise>
          <L x={131} y={903} s={27} w={480} fill={c.slate}>
            两个对数线性回归模型分别预测每小时的租借次数
          </L>
        </g>
      )}
    </>
  );
}

function Errors({ t }: { t: number }) {
  const a = enter(t, 123, 1.05),
    show = ease(t, 130.58, 132.43);
  const add = ease(t, 136.62, 138.53),
    finish = out(t, 138.55, 140.1);
  const centre = 715;
  const offset = 1.052;
  const x = (v: number) => centre + v * offset;
  const threshold = centre + show * offset * d.buffer;
  const h0 = 764;
  const max = Math.max(...d.errors.n);
  const headroom = d.buffer;
  return (
    <>
      <Rise p={a}>
        <L x={123} y={216} s={73} w={714}>
          给低估的需求留出余量
        </L>
      </Rise>
      <g opacity={a}>
        <L x={131} y={305} s={30} w={490} fill={c.slate}>
          训练集　·　每根柱子表示落在这个误差区间的小时数
        </L>
        {r(6).map((i) => (
          <g key={i}>
            <path
              d={`M${x(-520)} ${h0 - i * 77}H${x(490)}`}
              strokeWidth={1.6}
              strokeDasharray="7 7"
              stroke={c.hair}
            />
            <L x={x(-520) - 17} y={h0 - i * 77 + 8} anchor="end" face={digits} s={24} fill={c.slate}>
              {nfmt(i * 500)}
            </L>
          </g>
        ))}
        <path d={`M${x(-520)} 764H${x(490)}`} stroke={c.slate} strokeWidth="2.1" />
        {[-400, -200, 0, 200, 400].map((v) => (
          <L key={v} x={x(v)} y={808} s={27} face={digits} fill={c.slate} anchor="middle">
            {v > 0 ? '+' + v : v}
          </L>
        ))}
        {d.errors.n.map((n, i) => {
          const val = d.errors.from + i * d.errors.step;
          const height = enter(t, 123.85 + (1.78 * i) / 101, 1.1, true) * n * 0.154;
          const pct = lin(threshold, x(val), x(val + 10));
          return (
            <g key={i} transform={`translate(${x(val)} ${h0 - height})`}>
              <rect width={offset * 10 - 1.85} height={height} fill={c.red} rx={2.1} opacity={0.78} />
              <rect width={pct * (offset * 10 - 1.85)} height={height} fill={c.sea} rx={2.1} />
            </g>
          );
        })}
        <g opacity={out(t, 125.42, 126.52)}>
          <path
            d={`M${threshold} ${h0 - max * 0.154 - 28}V764`}
            stroke={c.ink}
            strokeWidth="2.6"
            strokeDasharray="8 6"
          />
          <path d={`M${threshold + 14} 414H${threshold + 52}`} stroke={c.red} strokeWidth={3.6} />
          <L x={threshold + 67} y={425} w={630} s={30} fill={c.rust} alpha={1 - show}>
            实际租借量更高
          </L>
          <L x={threshold + 67} y={425} w={630} s={31} fill={c.rust} alpha={show}>
            第 90 百分位
          </L>
          <L x={threshold + 65} y={505} w={670} s={62} fill={c.rust} alpha={show}>
            +{headroom.toFixed(1)}
          </L>
        </g>
        <L x={692} y={886} anchor="middle" w={530} s={31}>
          预测误差　=　实际租借次数　−　预测次数
        </L>
      </g>
      <g transform="translate(1335 350)">
        <Rise p={enter(t, 123.27, 0.86)}>
          <L x={0} y={12} s={32} w={490} fill={c.slate}>
            需求预测
          </L>
          {t >= 124.35 && (
            <L x={434} y={20} anchor="end" s={75} face={digits} w={600}>
              {m.total_pred.toFixed(1)}
            </L>
          )}
        </Rise>
        <Rise p={enter(t, 131.7, 1)}>
          <L x={0} y={147} s={30} w={520} fill={c.slate}>
            九成保障
          </L>
          <L x={434} y={158} s={73} w={620} face={digits} fill={c.sea} anchor="end">
            +{(headroom * out(t, 131.7, 133.4)).toFixed(1)}
          </L>
        </Rise>
        <path d={`M0 221H${434 * add}`} stroke={c.slate} strokeWidth={2.5} />
        <Rise p={enter(t, 138.4, 1.22, true)}>
          <L x={0} y={302} s={33} fill={c.sea} w={580}>
            建议备车量
          </L>
          <L x={-7} y={441} s={125} w={695} ls={-4} fill={c.sea}>
            {mix(m.total_pred, m.bikes, finish).toFixed(1)}
          </L>
          <L x={393} y={441} s={38}>
            辆
          </L>
        </Rise>
      </g>
    </>
  );
}

function Trade({ t }: { t: number }) {
  const index = follow(
    t,
    [142.52, 146.67, 148.76, 152.91, 159.71, 162.69],
    [10, 10, 10, 18, 18, Number.parseInt(recommended) - 80],
  );
  const rec = ease(t, 160.17, 162.02);
  const x = (i: number) => 797 + i * (882 / 18);
  const level = Math.round(index);
  const a = d.service[level];
  const show = out(t, 143.4, 146.35);
  const pick = (field: 'mean_shortage' | 'mean_surplus' | 'bikes') =>
    mix(d.service[Math.floor(index)][field], d.service[Math.ceil(index)][field], index % 1);
  return (
    <>
      <Rise p={enter(t, 142.49, 0.86)}>
        <L x={126} y={211} s={70} w={730}>
          保障率越高，代价有多大？
        </L>
      </Rise>
      <g transform={scaleAt(350, 590, 1 + 0.006 * Math.sin(t * 0.87))}>
        <Rise p={enter(t, 142.67, 1.02)}>
          <L x={135} y={352} s={34} w={520} fill={c.slate}>
            目标保障率
          </L>
          <L x={122} y={515} s={171} ls={-7} w={720} fill={c.ink}>
            {(a.service_level * 100).toFixed(0)}%
          </L>
          <path d="M141 575H585" strokeWidth={12} strokeLinecap="round" stroke={c.hair} />
          <path
            d={`M141 575H${141 + (444 * index) / 18}`}
            strokeWidth={12}
            strokeLinecap="round"
            stroke={c.sea}
          />
          <circle
            cx={141 + (444 * index) / 18}
            cy="575"
            r={19}
            fill={c.paper}
            strokeWidth={8}
            stroke={c.sea}
          />
          <L x={140} y={631} s={25} fill={c.slate}>
            80%
          </L>
          <L x={583} y={631} anchor="end" s={25} fill={c.slate}>
            98%
          </L>
        </Rise>
        <Rise p={enter(t, 144.42, 1.2)}>
          <L x={137} y={720} s={34} w={520} fill={c.slate}>
            平均每小时备车
          </L>
          <L x={129} y={836} s={104} w={670} ls={-3} fill={c.sea}>
            {pick('bikes').toFixed(2)}
            <tspan fontSize={40}>　辆</tspan>
          </L>
        </Rise>
      </g>
      {(['mean_shortage', 'mean_surplus'] as const).map((key, i) => {
        const low = 517 + i * 302,
          top = low - 169;
        const y = (v: number) => low - (v * 169) / (i === 0 ? 10 : 150);
        const ys = d.service.map((s) => s[key]);
        const color = i === 0 ? c.red : c.sea;
        const v = pick(key);
        return (
          <g key={key} opacity={out(t, 142.71 + i * 0.38, 144.16 + i * 0.38)}>
            <L x={788} y={top - 42} w={600} s={35}>
              {i ? '期望冗余' : '期望短缺'}
            </L>
            <L x={1680} y={top - 34} s={65} w={650} face={digits} anchor="end" fill={i ? c.sea : c.rust}>
              {v.toFixed(2)}
            </L>
            <L x={1696} y={top - 36} s={27} fill={c.slate}>
              辆
            </L>
            {r(3).map((j) => (
              <g key={j}>
                <path
                  d={`M797 ${top + j * 84.5}H1679`}
                  stroke={c.hair}
                  strokeDasharray="6 7"
                  strokeWidth={2}
                />
                <L
                  x={772}
                  y={top + j * 84.5 + 9}
                  s={25}
                  w={470}
                  face={digits}
                  anchor="end"
                  fill={c.slate}
                >
                  {(2 - j) * (i === 0 ? 5 : 75)}
                </L>
              </g>
            ))}
            <Trace d={points(ys, x, y)} p={show} color={color} width={7} />
            {ys.map((n, j) => (
              <circle
                key={j}
                r={5.2}
                cx={x(j)}
                cy={y(n)}
                fill={c.paper}
                stroke={color}
                strokeWidth={3}
                opacity={lin(show * 19, j, j + 1)}
              />
            ))}
            <path
              d={`M${x(index)} ${top}V${low}`}
              stroke={c.ink}
              strokeWidth="2.2"
              strokeDasharray="7 8"
              opacity={0.68}
            />
            <Dot x={x(index)} y={y(v)} t={t} sz={12} color={color} k={enter(t, 145.17, 0.89, true)} />
            {i === 1 &&
              [0, 5, 10, 15, 18].map((j) => (
                <L key={j} x={x(j)} y={low + 40} s={25} fill={c.slate} face={digits} anchor="middle">
                  {80 + j}%
                </L>
              ))}
          </g>
        );
      })}
      <L x={132} y={917} s={25} w={450} fill={c.slate}>
        按训练集预测误差模拟，取全部测试小时的平均值
      </L>
      <g opacity={pulse(t, 152.79, 160.52, 0.7)}>
        <L x={1760} y={918} s={28} w={600} anchor="end">
          与 90% 相比　
          <tspan fill={c.rust}>
            短缺 −{(d.service[10].mean_shortage - d.service[18].mean_shortage).toFixed(2)}
          </tspan>
          　
          <tspan fill={c.sea}>
            冗余 +{(d.service[18].mean_surplus - d.service[10].mean_surplus).toFixed(2)}
          </tspan>
          　辆 / 小时
        </L>
      </g>
      <g opacity={rec}>
        <L x={1765} y={918} s={30} w={600} anchor="end" fill={c.sea}>
          报告建议　{recommended}　·　此后额外备车减少短缺的效率降低
        </L>
      </g>
    </>
  );
}

export const Capacity = ({ t }: { t: number }) => {
  const error = ease(t, 122.5, 123.56),
    trade = ease(t, 142.43, 143.55);
  const move = ease(t, 122.5, 124.35);
  return (
    <Stage>
      <Eyebrow
        t={t}
        title={trade > 0.5 ? '保障率与闲置' : '需求预测与备车'}
        right={error > 0.5 ? (trade > 0.5 ? '测试集　3,412 小时' : '普通工作日　08:00　晴') : undefined}
      />
      {error < 1 && (
        <g opacity={1 - ease(t, 122.49, 123.02)} transform={`translate(${-error * 150} 0)`}>
          <Forecast t={t} />
        </g>
      )}
      <defs>
        <clipPath id="afterError">
          <rect width={1920 * trade} height={940} />
        </clipPath>
        <clipPath id="beforeTrade">
          <rect x={1920 * trade} width={1920} height={940} />
        </clipPath>
      </defs>
      {error > 0 && trade < 1 && (
        <g
          clipPath="url(#beforeTrade)"
          opacity={ease(t, 123.04, 123.58)}
          transform={`translate(${80 * (1 - error)} 0)`}
        >
          <Errors t={t} />
        </g>
      )}
      {t >= 122.5 && t < 124.35 && (
        <L
          x={mix(1669, 1769, move)}
          y={mix(614, 370, move)}
          s={mix(134, 75, move)}
          w={mix(638, 600, move)}
          face={digits}
          anchor="end"
        >
          {m.total_pred.toFixed(1)}
        </L>
      )}
      {trade > 0 && (
        <g clipPath="url(#afterError)">
          <Trade t={t} />
        </g>
      )}
      {trade > 0 && trade < 1 && (
        <g opacity={Math.sin(trade * Math.PI)}>
          <path d={`M${1920 * trade} 133V927`} stroke={c.paper} strokeWidth={36} />
          <Dot t={t} x={1920 * trade} y={mix(764, 575, trade)} sz={14} color={c.sea} />
        </g>
      )}
    </Stage>
  );
};

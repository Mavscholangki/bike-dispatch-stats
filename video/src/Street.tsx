import React from 'react';
import {
  c,
  ease,
  enter,
  follow,
  L,
  mix,
  out,
  pulse,
  r,
  Rise,
  serif,
  Stage,
  Trace,
  WheelMark,
} from './motion';
import { Bike } from './Bike';
import timing from './timeline.json';

const Tree = ({
  x,
  y,
  s,
  t,
  kind = 0,
}: {
  x: number;
  y: number;
  s: number;
  t: number;
  kind?: number;
}) => {
  const cols = [
    ['#4AA496', '#188074'],
    ['#85C3A4', '#53A489'],
    ['#E9BD67', '#DA9052'],
    ['#278A80', '#146366'],
  ][kind];
  return (
    <g transform={`translate(${x} ${y}) scale(${s})`}>
      <g transform={`rotate(${1.7 * Math.sin(t * 1.25 + x)})`}>
        <path
          d="M-4 -44Q-52 -43 -46 -90Q-39 -164 -9 -178Q18 -191 39 -127Q72 -41 -4 -44Z"
          fill={cols[0]}
        />
        <path
          d="M-4 -44Q-34 -41 -45 -73Q-17 -55 8 -95Q30 -128 13 -170Q40 -148 46 -99Q55 -42 -4 -44Z"
          fill={cols[1]}
        />
        <path
          d="M0 -2L-1 -140 M0 -77L-24 -103 M0 -95L17 -115 M0 -55L23 -78"
          fill="none"
          stroke="#264E51"
          strokeWidth={4}
          strokeLinecap="round"
        />
        <path
          d="M-15 -135l-7 -10M17 -94l7 -7M-15 -113l-5 -6"
          fill="none"
          stroke="#F4EABF"
          strokeWidth="3.6"
          strokeLinecap="round"
          opacity=".7"
        />
      </g>
    </g>
  );
};

const Capitol = () => (
  <g fill="#88B4B2">
    <path d="M-334 0V-110H-315V-126H-169V-109H-112V-161H112V-109H169V-126H315V-110H334V0Z" />
    {[-1, 1].map((sign) => (
      <g key={sign} transform={`scale(${sign} 1)`}>
        <path d="M158 -115H332V-108H158Z M166 -130H321V-123H166Z M165 -50H329V-43H165Z" fill="#5A8D91" />
        {r(9).map((i) => (
          <path
            key={i}
            transform={`translate(${178 + i * 17} 0)`}
            d="M0 -104H8V-58H0Z M0 -35H8V-14H0Z"
            fill="#E1EFE1"
          />
        ))}
        <path d="M135 -107V-141 M134 -141l34 7l-34 5Z" stroke="#729798" strokeWidth="2" />
      </g>
    ))}
    <path d="M-79 -200Q-79 -278 -15 -302L-13 -318H13L15 -302Q79 -278 79 -200Z" fill="#6B9B9E" />
    {[-57, -44, -27, -9, 9, 27, 44, 57].map((x) => (
      <path
        key={x}
        d={`M${x * 0.18} -299Q${x} -269 ${x * 1.28} -205`}
        stroke="#BCD6CB"
        strokeWidth="4.6"
        fill="none"
      />
    ))}
    <path d="M-12 -298V-331H12V-298Z M-17 -329L0 -342L17 -329Z M-15 -309H15V-304H-15Z" />
    <path d="M0 -338V-365" strokeWidth={5} stroke="#528287" />
    <circle cy={-365} r={4.5} fill="#528287" />
    <path d="M-86 -224H86V-131H-86Z M-91 -220H91V-208H-91Z M-95 -166H95V-156H-95Z" fill="#85AAAA" />
    {r(13).map((i) => (
      <path
        key={i}
        transform={`translate(${-76 + i * 12} -210)`}
        d="M0 43V5Q4 -2 8 5V43Z"
        fill="#F4EBD1"
      />
    ))}
    <path d="M-91 -216H91M-92 -163H92M-79 -231H79" fill="none" strokeWidth="6" stroke="#548589" />
    <path d="M-121 -103L0 -151L121 -103V-94H-121Z" fill="#4E7F83" />
    <path d="M-93 -107L0 -141L93 -107Z" fill="#B5CFC4" />
    {r(10).map((i) => (
      <rect key={i} x={-105 + 22 * i} y={-90} width={13} height={83} fill="#E3EBDD" />
    ))}
  </g>
);

const House = ({ i }: { i: number }) => {
  const h = [124, 176, 150, 146, 195, 130, 104][i % 7],
    color = ['#C58660', '#E7BE88', '#8AB8AE', '#6C9D9F', '#D5906F'][i % 5];
  return (
    <g transform={`translate(${i * 91} ${-h})`}>
      <rect width={91} height={h} fill={color} />
      <path d={`M70 0H91V${h}H70Z`} fill="#0D454F" opacity=".13" />
      <path d="M-2 -6L45 -21L94 -6V3H-2Z" fill="#285764" />
      <path d="M4 8H86" stroke="#FDF0CD" strokeWidth={4} />
      {r(3).map((j) => (
        <g transform={`translate(${12 + 25 * j} 19)`} key={j}>
          <rect width="14" height="27" fill="#345D63" />
          <path d="M0 12H14M-3 27H17" strokeWidth="2.5" stroke="#F5E2BD" />
          {h > 134 && <rect width="14" y="44" height="25" fill="#507777" />}
        </g>
      ))}
    </g>
  );
};

export const City: React.FC<{ t: number; offset: number; sunX?: number; warm?: boolean }> = ({
  t,
  offset,
  sunX = 1440,
  warm = false,
}) => (
  <g>
    <defs>
      <linearGradient id="sunlit" x1="0" x2="0" y1="0" y2="1">
        <stop offset="0" stopColor={warm ? '#FFAD60' : '#FFCA5A'} />
        <stop offset="1" stopColor="#FFE1A1" />
      </linearGradient>
      <linearGradient id="road" x1="0" x2="0" y1="0" y2="1">
        <stop stopColor="#DBE8DB" />
        <stop offset=".66" stopColor="#EFF1E5" />
        <stop offset="1" stopColor={c.paper} />
      </linearGradient>
      <linearGradient id="sky" x1="0" y1="1" x2="1" y2=".2">
        <stop stopColor={c.paper} />
        <stop offset=".65" stopColor="#F5F5E8" />
        <stop offset="1" stopColor="#DDEFE9" />
      </linearGradient>
    </defs>
    <rect width={1920} height={800} fill="url(#sky)" />
    <g transform={`translate(${sunX - offset * 0.04} ${385 - 16 * Math.sin(t * 0.25)})`}>
      <circle r="287" fill="#FFDEA1" opacity=".21" />
      <circle r="239" stroke="#F7D29D" fill="none" strokeWidth={1.8} />
      <circle r="212" fill="url(#sunlit)" />
      {r(28).map((i) => (
        <path
          key={i}
          d="M0 -248v-12"
          transform={`rotate(${12.86 * i + t})`}
          stroke="#CF813F"
          opacity=".53"
          strokeWidth="2"
        />
      ))}
    </g>
    {[
      [-132, 366, 0.84],
      [661, 148, 0.62],
      [1024, 344, 0.88],
      [1476, 233, 1.25],
      [1732, 408, 0.57],
    ].map(([x, y, s]) => (
      <g
        transform={`translate(${x + Math.sin(0.09 * t) * 74 - offset * 0.053} ${y}) scale(${s})`}
        key={x}
      >
        <path
          d="M0 0H254Q248 -24 209 -19Q180 -68 123 -27Q80 -41 57 -14Q22 -17 0 0"
          fill="#FFFFF9"
          opacity=".94"
        />
        <path d="M-22 10H80M109 10H158" stroke="#FEFFFD" strokeWidth="5" />
      </g>
    ))}
    {r(4).map((i) => (
      <path
        key={i}
        d={`M-16 ${-5 + Math.sin(t * 4 + i) * 6} Q-8 -5 0 2Q6 -4 16 ${-5 + Math.sin(t * 4 + i) * 6}`}
        transform={`translate(${1080 + (t % 60) * 8 + i * 61 - offset * 0.15} ${238 - Math.sin(1.4 * i) * 42 + Math.sin(t + i) * 5}) rotate(-13)`}
        fill="none"
        stroke="#517978"
        strokeWidth={3.2}
        strokeLinecap="round"
      />
    ))}
    <g transform={`translate(${-offset * 0.17} 717)`}>
      {r(36).map((i) => (
        <rect
          key={i}
          x={-45 + i * 92}
          width={95}
          y={-130 - 63 * Math.sin(i * 2.4)}
          height={232}
          fill={i % 3 === 0 ? '#CDE0D5' : '#C2DBD1'}
        />
      ))}
      <g transform="translate(1058 0)">
        <path d="M-32 0L-17 -290L0 -338L17 -290L32 0Z" fill="#93AFAC" />
        <path d="M-32 0L-17 -290L0 -338V0Z" fill="#CEE2D8" />
        <path d="M-12 -280H-7M7 -280H12" stroke="#45686F" strokeWidth={5} />
      </g>
      <g transform="translate(1460 0) scale(1.08)">
        <Capitol />
      </g>
      <g transform="translate(2730 0) scale(.86)">
        <Capitol />
      </g>
      <path
        d="M-300 0V-80Q-100 -111 230 -75T900 -61Q1130 -40 1300 -68T2150 -70T3200 -61V0Z"
        fill="#9BBEB2"
      />
    </g>
    <g transform={`translate(${-offset * 0.5} 723)`}>
      {r(4).map((i) => (
        <g key={i} transform={`translate(${i * 955 - 135} 0)`}>
          <g opacity={i % 2 === 0 ? 1 : 0}>
            {r(7).map((j) => (
              <House key={j} i={j + i} />
            ))}
          </g>
          {r(10).map((j) => (
            <circle
              key={j}
              cx={j * 106}
              cy={-10}
              r={j % 3 === 1 ? 83 : 57}
              fill={j % 2 === 0 ? '#639E8C' : '#59958B'}
            />
          ))}
        </g>
      ))}
    </g>
    <path d="M0 698H1920V805H0Z" fill="#BED5C7" />
    <g transform={`translate(${-offset * 0.72} 727)`}>
      {r(7).map((i) => (
        <g key={i}>
          <Tree t={t} x={45 + i * 525} y={0} s={[1.27, 0.97, 1.12, 1.31][i % 4]} kind={i % 4} />
          <Tree t={t} x={133 + i * 525} y={0} s={0.79} kind={(i + 1) % 4} />
        </g>
      ))}
      <path d="M-200 5H3570" stroke="#799F8C" strokeWidth={7} />
    </g>
    <path d="M0 770H1920V935H0Z" fill="url(#road)" />
    <path d="M0 769H1920" stroke="#779C92" strokeWidth={4} />
    <path
      d="M0 804H1920"
      stroke="white"
      strokeWidth={7}
      strokeDasharray="96 74"
      strokeDashoffset={offset % 170}
    />
    <path d="M0 902H1920" stroke="#C7DAD2" strokeWidth={2} />
  </g>
);

const Dock = ({ x }: { x: number }) => (
  <g transform={`translate(${x} 759)`}>
    <ellipse cx={12} cy={2} rx="38" ry="5" fill="#5B8B84" opacity=".36" />
    <rect x={-12} y={-92} width={26} height={94} rx={5} fill="#355F65" />
    <path d="M-12 -83H13V-60H-12Z" fill={c.ink} />
    <path d="M-7 -77H7" stroke={c.mint} strokeWidth={5} />
    <path d="M-9 -96H10L15 -86H-14Z" fill="#608885" />
  </g>
);

export function Opening({ t }: { t: number }) {
  const pan = follow(t, [6.4, 10.95, 14.3, 19.8], [0, 1100, 1136, 1410]) + t * 5;
  const heroX = 1037 + 38 * t + Math.max(0, t - 2.3) ** 2 * 54;
  const q = 1 - ease(t, 6.15, 7.28);
  const rise = enter(t, 0.35, 1.35);
  return (
    <Stage>
      <g
        transform={`translate(960 786) scale(${1.017 + 0.013 * Math.sin(t * 0.36) + 0.02 * ease(t, 14, 18.6)}) translate(-960 -786)`}
      >
        <City t={t} offset={pan} />
        <g transform={`translate(${-pan} 0)`}>
          {r(11).map((i) => (
            <Dock x={310 * i + 127} key={i} />
          ))}
          {r(6).map((i) => (
            <g key={i} transform={`translate(${2172 + i * 310} 693) scale(1.54)`}>
              <Bike paint={i % 3 === 0 ? c.sea : c.red} />
            </g>
          ))}
          <g transform="translate(1965 760)">
            <path d="M-27 0V-216H27V0Z" fill={c.navy} />
            <path d="M-27 -216H27V-159H-27Z" fill={c.red} />
            <path d="M-18 -134H18V-100H-18Z" fill="#BADBD1" />
            <path d="M-12 -78H12M-12 -70H7" stroke="#BCD4C6" strokeWidth={3} />
            <g transform="translate(0 -188)">
              <WheelMark t={0} size={17} color="white" />
            </g>
          </g>
        </g>
        {heroX < 2340 && (
          <g transform={`translate(${heroX} 768) scale(2.48)`}>
            <Bike rider travel={(heroX - 1000 + pan) / 2.48} />
          </g>
        )}
        {t > 12.6 && (
          <g transform={`translate(${-360 + 305 * (t - 12.6)} 777) scale(2.28)`}>
            <Bike rider travel={(pan + 305 * (t - 12.6)) / 2.28} coat={c.red} paint={c.sea} />
          </g>
        )}
      </g>
      <g transform="translate(152 103)">
        <WheelMark t={t} size={22} />
      </g>
      <L x={193} y={113} s={28} w={600} ls={2} fill={c.sea}>
        共享单车调度研究
      </L>
      <g opacity={q} transform={`translate(${-115 * (1 - q)} 0)`}>
        <Rise p={rise} dy={39}>
          <L x={120} y={289} s={125} w={823} face={serif} ls={-2}>
            早高峰，
          </L>
        </Rise>
        <Rise p={enter(t, 0.76, 1.25)}>
          <L x={120} y={447} s={120} w={814} face={serif} ls={-3}>
            该备多少车？
          </L>
        </Rise>
        <Trace
          d="M338 480Q523 463 765 475Q704 471 643 483"
          color={c.red}
          width={9}
          p={out(t, 1.48, 2.55)}
        />
      </g>
      <g opacity={pulse(t, 7.5, 14.32, 0.72)}>
        <Rise p={enter(t, 7.5, 1.05)}>
          <L x={125} y={338} s={125} w={780} face={serif}>
            多备一些？
          </L>
        </Rise>
        <Rise p={enter(t, 10.35, 0.87)} dy={19}>
          <L x={132} y={449} s={53} w={550} fill={c.rust}>
            高峰过后，车就闲了下来。
          </L>
        </Rise>
      </g>
      <Rise p={enter(t, 14.35, 1.1)}>
        <L x={125} y={336} s={132} face={serif} w={780}>
          一个小时，
        </L>
        <L x={128} y={463} s={83} w={650} fill={c.sea}>
          多少辆才够用？
        </L>
      </Rise>
    </Stage>
  );
}

export const Finale: React.FC<{ t: number }> = ({ t }) => {
  const time = t - timing.outroStart;
  const travel = time * 95;
  const x = mix(1130, 1540, ease(time, 0.06, 3.8)) + time * 14;
  const thanks = time - (timing.thanksAt - timing.outroStart);
  return (
    <Stage>
      <City t={time} offset={travel} warm />
      {r(6).map((i) => (
        <Dock key={i} x={i * 336 + 318 - travel} />
      ))}
      <g transform={`translate(${x} 775) scale(2.28)`}>
        <Bike travel={(travel + x) / 2.28} rider coat={c.sea} />
      </g>
      <g transform="translate(150 100)">
        <WheelMark t={t} size={20} />
      </g>
      <L x={190} y={110} s={28} fill={c.sea} w={650} ls={1.5}>
        统计分析与建模 · 期末项目
      </L>
      <Rise p={enter(thanks, -0.48, 0.94)} dy={28}>
        <L x={120} y={327} s={145} w={805} face={serif} ls={2}>
          谢谢观看
        </L>
      </Rise>
      <Trace
        d="M132 368 Q375 346 702 360 Q634 359 597 366"
        color={c.red}
        width={8}
        p={out(thanks, -0.09, 0.81)}
      />
      <Rise p={enter(thanks, 0.05, 0.85)} dy={16}>
        <L x={137} y={455} s={31} w={550} fill={c.slate} ls={2}>
          温玳宁　熊庭楷　赵恩泽　郑书宏
        </L>
      </Rise>
    </Stage>
  );
};

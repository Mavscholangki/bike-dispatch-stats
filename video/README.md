# 早高峰，该备多少车？

统计分析与建模期末项目短片，时长 4 分 41 秒。画面为 1920 × 1080，每秒 30 帧。成片带普通话合成旁白、配乐和中文字幕。

[下载完整视频（MP4，约 61 MB）](https://github.com/Mavscholangki/bike-dispatch-stats/releases/download/video-v1.0.0/bike-dispatch.mp4)

## 查看源码与导出字幕

仓库包含 Remotion 源码、图表数据、字幕、旁白文案和制作脚本。下载成片可以直接观看。要查看源码或导出字幕，请在本目录使用 Node.js 24 和 npm。

```sh
npm ci
npm run check
npm run prerender
```

字幕文件为 `out/bike-dispatch.srt`。成片已内嵌中文字幕。

## 预览与导出视频

完整渲染还需要本地音轨 `public/mandarin.m4a`、`public/score.m4a` 和 `public/shiny/` 下的五段录屏。这些二进制素材不随源码分发。下文说明了生成方法。

准备好素材后，运行 `npm run studio` 预览，运行 `npm run render` 导出 `out/bike-dispatch.mp4`。Remotion 合成名称为 `Dispatch`。在 Studio 中可以分别设置 `captions`、`voice` 和 `music`。需要指定本机 Chrome 时，设置环境变量 `CHROME_BIN`。

## 视频内容

| 开始时间 | 画面 | 数据与实现 |
| --- | --- | --- |
| 00:00 | 最后一辆车被人骑走，低谷时又有车闲置 | `src/Street.tsx` 与 `src/Bike.tsx` 绘制街道和骑行人物 |
| 00:19 | 将两年的租借记录按月和小时排列，再比较日期及人群 | [探索分析](../code/scripts/03_eda.R)、[原始图表](../report/figs/) |
| 01:08 | 高峰阈值、三种模型与预警线 | [分类结果](../docs/classify-roc.md)、[逻辑回归](../code/R/fit_lr.R) |
| 01:47 | 两类用户的需求预测、误差分布与保障率 | [场景计算](../code/R/scenario.R)、[保障率](../docs/service-level.md)、[权衡曲线](../docs/tradeoff.md) |
| 02:45 | 依次操作决策台、数据画像、预警分析、运力分析、策略评估 | [Shiny 应用](../code/app/)、`public/shiny/`、`src/Demo.tsx` |
| 03:43 | 先看一个真实小时，再比较测试集的三种方案 | [回测脚本](../code/scripts/25_strategy_compare.R)、[结果](../docs/strategy-test.md) |
| 04:34 | 区域分配假设与致谢 | [区域分配](../code/R/allocation.R) |

## 数字怎么读

数据来自 H. Fanaee-T 的 UCI Bike Sharing Dataset，DOI 为 `10.24432/C5W894`，使用 CC BY 4.0 许可。视频按项目的[日期规则](../docs/date-types.md)重新汇总了华盛顿特区 Capital Bikeshare 在 2011 年和 2012 年的记录。[原始数据说明](../data/README.md)列出了字段和文献。

决策台示例保持天气、时刻等条件相同，只把普通工作日改为周末。保障率画面按训练残差估计预期短缺与冗余。回测画面则把每小时备车量与这一小时实际记录的租借次数比较。两种算法的短缺、冗余数值有区别。

回测示例选取测试集中 2012 年 6 月的第一个普通工作日。6 月 4 日 17 时实际租借 834 次。全年固定、分小时历史和模型动态三种策略分别建议备车 453.0、810.4 和 838.1 辆。全片的三项降幅按全部 3,412 个测试小时的未舍入均值计算，以全年固定策略为基准。

一辆车可以多次出租，不能把平均备车量降低 44.7% 直接解释为实体车队可以缩减 44.7%。数据不含站点位置。注册用户对应通勤区、临时用户对应休闲区是待验证的假设。

## 更新素材

`src/cues.json` 记录每句开始时间、字幕文案及数字的口语读法。`src/subtitles.json` 存放按语音拆分后的字幕起止时间。使用 `npm run stills -- 3.7 50 199 273` 可以预览指定秒数的画面。

五段录屏来自实际运行的 Shiny 页面。录制脚本用 Playwright 操作 Chrome 并以两倍分辨率采集页面，Remotion 按记录的鼠标位置绘制焦点。下表中的时间从视频开头计算。

| 录屏文件 | 播放时间 | 主要动作 |
| --- | --- | --- |
| `decision.mp4` | 02:45 至 03:13 | 把工作日切换为周末 |
| `profile.mp4` | 03:13 至 03:22 | 打开探索性图表 |
| `alert.mp4` | 03:22 至 03:27.5 | 查看分时段的高负荷比例 |
| `capacity.mp4` | 03:27.5 至 03:37 | 将保障率从 90% 调至 98% |
| `eval.mp4` | 03:37 至 03:43 | 查看三种策略的统计表 |

重新计算数字时使用仓库的 R 环境。以下命令在独立工作目录中调用项目脚本，读取已训练的模型，保留原报告和原模型。

```sh
sh tools/prepare.sh
npm run check
```

运行 `sh tools/prepare.sh` 后，在本目录运行以下命令启动 Shiny，然后用另一个终端在本目录执行 `npm run capture`。录屏会更新 `public/shiny/` 和 `src/recording.json`。

```sh
Rscript -e 'shiny::runApp(".work/analysis/code/app", host="127.0.0.1", port=48176, launch.browser=FALSE)'
```

## 合成音轨与检查成片

以下命令使用 Python 3.12 和 uv，在本地创建环境并生成配乐、车铃和交互音效。

```sh
mkdir -p public .work
uv venv --python 3.12 .work/venv
uv pip install --python .work/venv/bin/python -r tools/requirements.txt
.work/venv/bin/python tools/score.py
```

旁白使用 Qwen3 TTS 的预设普通话音色 Serena。以下命令适用于 Apple 芯片的 Mac。将模型 `mlx-community/Qwen3-TTS-12Hz-1.7B-CustomVoice-8bit` 保存到 `.work/voice/` 后运行。

```sh
uv pip install --python .work/venv/bin/python mlx-audio==0.6.12
.work/venv/bin/python tools/speech.py
.work/venv/bin/python tools/voice_mix.py
```

重新合成旁白后，请核对数字读音与字幕时间。完成渲染后，可以检查音画同步并抽取关键帧。

```sh
.work/venv/bin/python tools/verify.py
.work/venv/bin/python tools/contact.py
```

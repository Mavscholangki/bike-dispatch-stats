# 需求回归：注册用户与临时用户

按注册用户与临时用户分别拟合小时级需求回归，输出测试集点预测、预测区间与误差指标。两个模型共用同一套特征、同一套训练/测试划分和同一份 `outputs/predictions.csv`、`outputs/metrics.csv`，只有响应变量不同。

## 数据与划分

- 输入为 `code/scripts/02_clean.R` 生成的 `data/processed/hour_clean.rds`。
- 划分直接复用 `code/R/make_split.R` 的 `make_split()`：`SPLIT_METHOD = "day_random"`、`SPLIT_SEED = 42`，每月按天随机抽取约 20% 进测试集。
- 划分按 `dteday` 匹配到每一行，两个模型使用完全相同的训练集与测试集。

## 模型设定

响应变量取 `log1p(registered)` 与 `log1p(casual)`，在训练集上用 `lm()` 拟合：

```text
log1p(target) ~ yr + mnth + temp_c + temp_c_sq + hum_pct + windspeed + hr + date_type + weathersit + date_type:hr
```

- `target` 为 `registered` 或 `casual`。
- `yr` 为年份指示（0 = 2011，1 = 2012），按数值进入模型。
- `mnth`、`hr`、`date_type`、`weathersit` 为因子。`mnth` 保留 1–12 月，`hr` 保留 0–23 时，`date_type` 的水平取 `code/R/constants.R` 中的 `DATE_TYPES`，`weathersit` 取合并后的 1、2、3 级。保留完整水平可让训练集与测试集的设计矩阵一致。
- `temp_c` 与 `temp_c_sq` 同时进入模型，二次项由 `build_demand_features()` 构造。需求对气温通常不是单调的，保留二次项可以表达一个最适温度；只保留一次项会把曲线压成直线。
- `hum_pct`、`windspeed` 为数值项。
- `date_type:hr` 是日期类型与时段的交互项：不同日期类型的小时曲线形状不同（工作日有早晚高峰、周末是单峰），主效应只能让曲线平移，交互项允许形状不同。该设定来自 `docs/model-selection.md` 的对照实验（`temp_sq_date_hr`）。

选择对数线性设定的理由：租借量是非负计数，分布右偏，取 `log1p` 后残差更接近同方差与正态，也把“气温、湿度等对需求的影响近似为乘性”这层结构写进模型。`log1p` 而非 `log` 是为了容纳 `casual` 中大量为 0 的小时。

## 预测区间与反变换

- 在 `log1p` 尺度上用 `predict(..., interval = "prediction", level = 0.95)` 得到 95% 预测区间。
- 点预测与区间端点都用 `expm1()` 反变换回原尺度。
- 反变换后可能略低于 0，三个数值统一取 `pmax(0, ...)` 截断。`expm1` 单调，截断不破坏 `lower <= pred <= upper`。
- 截断后仍满足 `outputs.R` 的 `assert_predictions()` 契约：四个数值列非负且区间有序。

## 产物

| 产物 | 内容 |
| --- | --- |
| `models/regress_registered.rds` | 注册用户模型，经 `save_model()` 剥壳后存盘 |
| `models/regress_casual.rds` | 临时用户模型，经 `save_model()` 剥壳后存盘 |
| `outputs/predictions.csv` | 两个模型在测试集上的预测，列为 `model, split, dteday, hr, pred, lower, upper, actual` |
| `outputs/metrics.csv` | 两个模型在测试集上的误差，列为 `model, split, rmse, mae` |

`predictions.csv` 中 `model` 取 `registered` 或 `casual`，`split` 固定为 `test`；`pred`、`lower`、`upper`、`actual` 均为原始租借量尺度。`metrics.csv` 中每个模型一行，`split` 固定为 `test`。

两个脚本写入同一份 CSV 时按 `model` 做 upsert：重跑一个脚本只替换该模型的行，保留另一个模型的行，因此脚本执行顺序不影响结果。

## 指标口径

RMSE 与 MAE 都在反变换后的原尺度上、用测试集的实际值与点预测计算：

```text
RMSE = sqrt(mean((actual - pred)^2))
MAE  = mean(abs(actual - pred))
```

预测区间不参与指标计算，只作为不确定性的展示。

## 运行

```sh
Rscript code/scripts/02_clean.R
Rscript code/scripts/17_fit_registered.R
Rscript code/scripts/18_fit_casual.R
```

`data/processed/` 与 `outputs/` 下的产物不入库，按上述顺序重跑即可恢复。

## 局限

- 含 `date_type:hr` 交互项（69 个交互系数）：日期类型与时段的主效应是另一因子取基准水平时的相对变化，交互项不能换算成单变量弹性，系数表里留空。
- 未使用 `season`；季节信息主要由月份、气温与天气等级承担。
- 年份按线性项处理，只有两年数据，不能外推到更远的年份。
- 预测区间基于线性模型的正态误差假设，长尾时段可能偏窄。
- 直接 `expm1()` 反变换得到的是条件中位数附近的值，按 Jensen 不等式会略低估条件均值；若需要无偏的均值预测，可另做 smearing 修正，本模型未做。

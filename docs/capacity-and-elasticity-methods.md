# 运力换算与需求弹性的方法说明

本文件手工维护，说明保障率换算、区域配比与需求弹性三块的计算口径。对应的生成型结果见 `docs/service-level.md` 与 `docs/elasticity.md`。

## 一、保障率换算备车数与短缺冗余（C-5）

### 总需求点预测

两个模型分别预测注册用户与临时用户，逐小时把两个点预测相加得到总需求点预测：

```text
total_pred_h = pred_registered_h + pred_casual_h
```

### 残差的经验分布

残差在**总需求口径**上计算：先把两个人群的实际值与预测值分别相加，再取差。

```text
residual_i = (registered_i + casual_i) - (pred_registered_i + pred_casual_i)
```

残差取训练集全部小时，保留原尺度（辆/小时）。用这组残差的经验分位数构造预测分布，不假设正态。对测试集的每个小时 h 和保障率 p：

```text
allocated_h(p) = max(0, total_pred_h + quantile(residuals, p, type = 7))
```

即把训练残差整体平移到该小时的预测上。`type = 7` 是 R 的默认线性插值分位数。

### 期望短缺与冗余

对每个小时，把该小时的总预测与全部训练残差相加，得到一组需求场景：

```text
demand_{h,i} = max(0, total_pred_h + residual_i)
```

再逐场景调用 `code/R/eval_metrics.R` 的 `eval_metrics(allocated, demand)`，得到该小时的期望短缺与冗余，最后对所有小时取平均：

```text
shortage_{h,i} = max(0, demand_{h,i} - allocated_h)
surplus_{h,i}  = max(0, allocated_h - demand_{h,i})
mean_shortage  = mean_{h,i}(shortage_{h,i})
mean_surplus   = mean_{h,i}(surplus_{h,i})
```

`outputs/service_level.csv` 中的 `bikes` 是各小时 `allocated_h(p)` 的平均值（辆/小时），与短缺、冗余同量纲，便于直接比较。

### 单调性

经验分位数随 p 不减，因此 `allocated_h(p)` 不减；需求场景与 p 无关，所以期望短缺不增、期望冗余不减。该性质由 `code/tests/test-upper-to-service.R` 断言。

### 口径限制

- 残差来自训练集，假设测试集与训练集的需求误差分布一致。
- 各小时的残差分布相同，只随小时预测平移；没有刻画不同时段误差方差的变化。
- 备车数是逐小时口径，不包含跨小时调度成本与车辆周转约束。

## 二、区域配比换算（C-6）

没有地理分区数据，因此这里只能按注册用户与临时用户的**预测需求占比**推断投放配比，不能解释为地理区域的需求分布。`outputs/allocation.csv` 的 `method` 与 `note` 列显式写出这一点。

按小时计算：

```text
registered_share_h = registered_pred_h / (registered_pred_h + casual_pred_h)
casual_share_h     = casual_pred_h     / (registered_pred_h + casual_pred_h)
```

两列之和恒为 1。分母为 0（两个点预测都为 0）时取 `0.5 / 0.5`，并在 `note` 中注明，避免出现 `NaN`。

下游页面展示时必须同时标注「按注册/临时人群占比推断，不是地理数据」。

## 三、需求弹性计算（C-7）

### 模型与半弹性

模型响应为 `log1p(y)`。对连续变量 x：

```text
d log1p(y) / dx = beta_x
```

当 y 较大时 `log1p(y) ≈ log(y)`，该导数可读作半弹性：x 每增加 1 单位，需求约变化 `100 × beta_x` 百分比。y 较小时只是近似。

- 湿度：`beta_hum_pct`，单位为每 1 个百分点。
- 风速：`beta_windspeed`，单位为每 1 km/h。
- 气温：模型含二次项，`d log1p(y) / d temp = beta_temp_c + 2 × beta_temp_c_sq × temp`。报告时按训练集平均气温代入，并说明这是该典型气温处的局部弹性。

### 因子变量

`weathersit` 与 `date_type` 为因子，给相对基准水平的乘性变化：

```text
relative_change = exp(beta_level) - 1
```

基准为 `weathersit = 1`（晴或少云）与 `date_type = 普通工作日`。在 `log1p` 尺度上这是精确的乘性关系；换算成原始需求的百分比时，y 较大才近似成立。

### 复算

`docs/elasticity.md` 同时列出两个模型的全部系数。把系数代入上面的公式即可复算每个弹性值；气温的代入温度也写在文档中。

## 四、运行顺序

```sh
Rscript code/scripts/02_clean.R
Rscript code/scripts/17_fit_registered.R
Rscript code/scripts/18_fit_casual.R
Rscript code/scripts/19_service_level.R
Rscript code/scripts/20_allocation.R
Rscript code/scripts/21_elasticity.R
```

## 五、产物

| 产物 | 内容 |
| --- | --- |
| `outputs/service_level.csv` | 各保障率下的平均备车数、期望短缺、期望冗余 |
| `outputs/allocation.csv` | 测试集逐小时的注册/临时预测与占比，含 `method`、`note` 口径列 |
| `docs/service-level.md` | 保障率换算的生成型结果文档 |
| `docs/elasticity.md` | 需求弹性的生成型结果文档 |

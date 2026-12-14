# 运力分析页说明

本文件手工维护，说明 `code/app/R/mod_capacity.R` 两个标签页的展示内容与数据来源。

## 页面入口

应用启动后从顶部导航进入「运力分析」。页面数据全部在本机读取，不访问外网。

## 标签页一：运力测算

### 双响应需求预测

- 展示注册用户（`registered`）与临时用户（`casual`）两个对数线性模型的测试集预测，以及两者相加的总需求。
- 口径：测试集逐小时预测在一天 24 个时点上的**平均值**（辆/小时）。例如「08:00」一行是该时点全部测试日的平均预测。
- 数据来源：`data/processed/hour_clean.rds` 按 `code/R/constants.R` 的 `SPLIT_METHOD`、`SPLIT_SEED` 划分训练/测试集，再用 `models/regress_registered.rds`、`models/regress_casual.rds` 做点预测（`code/R/fit_demand.R` 的 `predict_demand()`）。

### 保障率与备车数

- 保障率滑块范围 0.50–0.99，步长 0.01，默认 0.90。
- 滑块联动展示平均备车数、期望短缺、期望冗余三项，单位为辆/小时。
- 口径：复用 `code/R/upper_to_service.R` 的经验分布法——训练集总需求残差（总实际值减总点预测）的 `level` 分位数平移到测试集各小时总预测上，得到备车数；期望短缺与冗余按小时 × 残差场景计算后取平均。完整公式见 `docs/capacity-and-elasticity-methods.md`。
- 保障率升高时，备车数与期望冗余不减、期望短缺不增。

### 区域配比

- 用 `code/R/allocation.R` 的 `allocation_share()` 展示注册用户与临时用户的预测需求占比（逐小时计算后取平均）。
- **推断性质**：仓库没有地理分区数据，这里的比例是按注册/临时人群的预测需求占比推断的投放配比，**不是地理数据**，不能解释为某个区域的需求分布。页面与 `method`、`note` 列都会标注这一点（对应 issue #38 的验收要求）。

## 标签页二：系数解读

- 用 `code/R/coef_regress.R` 的 `coef_elasticity_table()` 生成两个模型的系数、标准误、弹性与 p 值，并为每一项动态生成一句话解释。
- 弹性口径：
  - 连续变量为半弹性 `d log1p(y) / dx = beta`；
  - 气温合并一次项与二次项，在训练集平均气温处取 `beta_temp_c + 2 × beta_temp_c_sq × temp`；
  - 因子水平为相对基准的乘性变化 `exp(beta) - 1`（天气基准为等级 1，日期类型基准为普通工作日）。
- 解释文案按系数类型分支生成，数值取自当前模型，不硬编码。参照表述见 `docs/elasticity.md`。
- 入库模型经 `save_model()` 剥掉了 `residuals`，`summary()` 无法再算标准误；页面与 `code/scripts/24_coef_regress.R` 一样，在同一训练集上重拟合，核对系数与入库模型一致后再取系数矩阵。

## 缺失产物时的提示

页面用 `validate(need(...))` 给出提示，不直接报错：

| 缺失产物 | 页面提示 | 生成脚本 |
| --- | --- | --- |
| `data/processed/hour_clean.rds` | 缺少 `data/processed/hour_clean.rds`。请先运行 Rscript code/scripts/02_clean.R。 | `Rscript code/scripts/02_clean.R` |
| `models/regress_registered.rds` 或 `models/regress_casual.rds` | 缺少模型文件：……。请先运行 Rscript code/scripts/17_fit_registered.R 与 Rscript code/scripts/18_fit_casual.R 生成模型。 | `Rscript code/scripts/17_fit_registered.R`、`Rscript code/scripts/18_fit_casual.R` |

## 测试限制

本机与 CI 的 R 环境未安装 `shiny`，无法启动真实 app。`code/tests/test-mod-capacity.R` 始终检查模块语法与「不访问外网」；`shiny` 可用时再断言两个导出函数与两个标签页，否则 `skip()` 跳过。

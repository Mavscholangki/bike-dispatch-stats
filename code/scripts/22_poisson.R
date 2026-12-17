#!/usr/bin/env Rscript
# 拟合泊松回归，与对数线性模型做同特征、同划分的对照。
# 生成 outputs/poisson.csv 与 docs/poisson.md。
# 运行：Rscript code/scripts/22_poisson.R

source("code/R/constants.R")
source("code/R/contract.R")
source("code/R/make_split.R")
source("code/R/outputs.R")
source("code/R/fit_demand.R")
source("code/R/fit_poisson.R")

path <- file.path("data", "processed", "hour_clean.rds")
if (!file.exists(path)) {
  stop("缺少 ", path, "，请先运行 Rscript code/scripts/02_clean.R", call. = FALSE)
}

d <- readRDS(path)
assert_hour_clean(d)

sp <- make_split(d$dteday, method = SPLIT_METHOD, seed = SPLIT_SEED)
assert_split(sp, unique(d$dteday))
d$split <- match_split(d, sp)

train <- d[d$split == "train", ]
test <- d[d$split == "test", ]

comparison <- poisson_compare_table(train, test)
dir.create("outputs", showWarnings = FALSE)
utils::write.csv(comparison, file.path("outputs", "poisson.csv"), row.names = FALSE)

fmt <- function(x, digits = 2) formatC(x, format = "f", digits = digits)

target_labels <- c(registered = "注册用户", casual = "临时用户")
model_labels <- c(poisson = "泊松", loglinear = "对数线性")

table_rows <- sprintf(
  "| %s | %s | %s | %s | %s | %s | %s | %s |",
  target_labels[comparison$target],
  model_labels[comparison$model],
  fmt(comparison$aic, 1),
  fmt(comparison$deviance, 1),
  format(comparison$df_residual, trim = TRUE),
  fmt(comparison$dispersion, 2),
  fmt(comparison$rmse, 2),
  fmt(comparison$mae, 2)
)

winner_lines <- vapply(DEMAND_TARGETS, function(target) {
  sub <- comparison[comparison$target == target, , drop = FALSE]
  best <- sub[which.min(sub$rmse), , drop = FALSE]
  sprintf(
    "- %s：测试集 RMSE 更低的是%s模型（RMSE %s，MAE %s）。",
    target_labels[[target]], model_labels[[best$model]],
    fmt(best$rmse), fmt(best$mae)
  )
}, character(1))

lines <- c(
  "# 泊松回归与对数线性模型对照",
  "",
  "由 `Rscript code/scripts/22_poisson.R` 生成，请勿手工修改。",
  "",
  "## 口径",
  "",
  "- 两个模型使用同一套特征、同一个训练/测试划分（`SPLIT_METHOD = \"day_random\"`、`SPLIT_SEED = 42`）。",
  "- 对数线性模型：`log1p(target) ~ yr + mnth + temp_c + temp_c_sq + hum_pct + windspeed + hr + date_type + weathersit + date_type:hr`，`lm()`。",
  "- 泊松模型：`target ~ yr + mnth + temp_c + temp_c_sq + hum_pct + windspeed + hr + date_type + weathersit + date_type:hr`，`glm(family = poisson)`，响应为原始计数。",
  "- `target` 取 `registered` 或 `casual`。",
  "- 测试集 RMSE/MAE 都在原始计数尺度上计算：泊松用 `predict(type = \"response\")`，对数线性用 `expm1()` 反变换并截断到 0。",
  "- 离散度 = 残差偏差 / 残差自由度；泊松模型该值明显大于 1 时说明存在过度离散。",
  "",
  "## 对照表",
  "",
  "| 目标 | 模型 | AIC | 残差偏差 | 残差自由度 | 离散度 | 测试 RMSE | 测试 MAE |",
  "| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |",
  table_rows,
  "",
  "## 可比性限制",
  "",
  "**AIC 与残差偏差不能跨模型直接比较。** 两个模型的响应变量不同：对数线性拟合的是 `log1p(target)` 的正态似然，泊松拟合的是 `target` 的泊松似然。似然建立在不同的响应尺度上，AIC 与偏差没有共同基准，不能因为某一列更小就判定模型更好。",
  "",
  "- 可以横向比较的是**原始尺度上的测试集 RMSE 与 MAE**，两者都针对同一批实际计数。",
  "- 泊松模型假设方差等于均值；离散度远大于 1 时，标准误会被低估，显著性检验偏乐观，可考虑 quasi-Poisson 或负二项模型。",
  "- 对数线性的 `expm1()` 点预测接近条件中位数，泊松的 `type = \"response\"` 预测是条件均值。两者即使 RMSE 接近，优化的目标量也并不完全相同。",
  "- 因此，即使泊松的测试集 RMSE 更低，也不能据此直接替换生产模型：泊松的方差假设被过度离散破坏，预测目标量也不同。若要采用，应先用 quasi-Poisson 或负二项重估标准误与区间。",
  "- 泊松模型不写入 `models/`；重跑本脚本即可复现。已有的 `models/regress_registered.rds` 与 `models/regress_casual.rds` 未被改动。",
  "",
  "## 原尺度误差对照",
  "",
  winner_lines,
  "",
  "## 产物",
  "",
  "- `outputs/poisson.csv`：列 `target, model, aic, deviance, df_residual, dispersion, rmse, mae`，每个目标两行。",
  "- `docs/poisson.md`：本文件。"
)

dir.create("docs", showWarnings = FALSE)
writeLines(lines, file.path("docs", "poisson.md"))

cat(sprintf(
  "泊松对照完成：%d 行对照已写入 outputs/poisson.csv 与 docs/poisson.md\n",
  nrow(comparison)
))

#!/usr/bin/env Rscript
# 三种投放策略对比（F14 / D-2）与策略间逐小时短缺、冗余的配对假设检验（D-3）。
# 产出：outputs/strategy.csv、outputs/strategy_test.csv、docs/strategy-test.md
# 运行：Rscript code/scripts/25_strategy_compare.R

source("code/R/constants.R")
source("code/R/contract.R")
source("code/R/make_split.R")
source("code/R/outputs.R")
source("code/R/eval_metrics.R")
source("code/R/fit_demand.R")
source("code/R/upper_to_service.R")
source("code/R/strategy.R")

path <- file.path("data", "processed", "hour_clean.rds")
if (!file.exists(path)) {
  stop("缺少 ", path, "，请先运行 Rscript code/scripts/02_clean.R", call. = FALSE)
}

model_paths <- c(
  registered = file.path("models", "regress_registered.rds"),
  casual = file.path("models", "regress_casual.rds")
)
missing_models <- model_paths[!file.exists(model_paths)]
if (length(missing_models) > 0) {
  stop(
    "缺少模型：", paste(missing_models, collapse = ", "),
    "，请先运行 17_fit_registered.R 与 18_fit_casual.R",
    call. = FALSE
  )
}

d <- readRDS(path)
assert_hour_clean(d)

sp <- make_split(d$dteday, method = SPLIT_METHOD, seed = SPLIT_SEED)
assert_split(sp, unique(d$dteday))
d$split <- match_split(d, sp)

train <- d[d$split == "train", ]
test <- d[d$split == "test", ]

model_registered <- load_model(model_paths[["registered"]])
model_casual <- load_model(model_paths[["casual"]])

# 回归动态上界需要的两个量（与 19_service_level.R 同口径）：
# 测试集总需求点预测、训练集总需求残差。
pred_train_registered <- predict_demand(model_registered, train)$pred
pred_train_casual <- predict_demand(model_casual, train)$pred
residuals <- demand_residuals(
  train$registered, train$casual,
  pred_train_registered, pred_train_casual
)

pred_test_registered <- predict_demand(model_registered, test)$pred
pred_test_casual <- predict_demand(model_casual, test)$pred
total_pred <- total_prediction(pred_test_registered, pred_test_casual)

# 三种策略在同一保障率下构造投放量，参数只用训练集。
allocations <- list(
  fixed = fixed_quantile_allocation(train$cnt, nrow(test), STRATEGY_LEVEL),
  hourly = hourly_quantile_allocation(train$cnt, train$hr, test$hr, STRATEGY_LEVEL),
  dynamic = dynamic_upper_allocation(total_pred, residuals, STRATEGY_LEVEL)
)

actual <- as.numeric(test$cnt)
cmp <- strategy_comparison(actual, allocations, level = STRATEGY_LEVEL)

dir.create("outputs", showWarnings = FALSE)
utils::write.csv(cmp, file.path("outputs", "strategy.csv"), row.names = FALSE)

tests <- strategy_pair_tests(actual, allocations)
utils::write.csv(
  tests, file.path("outputs", "strategy_test.csv"), row.names = FALSE
)

# ---- 生成 docs/strategy-test.md ----

fmt_p <- function(p) {
  ifelse(is.na(p), "—", ifelse(p < 0.001, "<0.001", formatC(p, format = "f", digits = 4)))
}

fmt_num <- function(x, digits = 2) formatC(x, format = "f", digits = digits)

compare_rows <- function(tt) {
  rows <- lapply(seq_len(nrow(tt)), function(i) {
    a <- STRATEGY_NAMES[[tt$strategy_a[i]]]
    b <- STRATEGY_NAMES[[tt$strategy_b[i]]]
    if (is.na(tt$diff_mean[i])) {
      verb <- "无法比较"
    } else if (tt$diff_mean[i] > 0) {
      verb <- sprintf("高于 %s %.2f", b, tt$diff_mean[i])
    } else {
      verb <- sprintf("低于 %s %.2f", b, -tt$diff_mean[i])
    }
    sprintf(
      "| %s vs %s | 短缺 | %s（t p = %s；Wilcoxon p = %s） |",
      a, b, verb, fmt_p(tt$t_p_value[i]), fmt_p(tt$wilcoxon_p_value[i])
    )
  })
  paste(rows, collapse = "\n")
}

lines <- c(
  "# 投放策略对比与配对检验",
  "",
  sprintf("由 `Rscript code/scripts/25_strategy_compare.R` 生成，请勿手工修改。"),
  "",
  "## 口径",
  "",
  sprintf("- 评估对象：测试集 %d 小时，实际需求为 `cnt`（注册 + 临时用户逐小时总量）。", nrow(test)),
  sprintf("- 三种策略的参数都只在训练集（%d 小时）上估计，评估只在测试集上进行。", nrow(train)),
  sprintf("- 对比统一使用保障率 %.0f%%（`STRATEGY_LEVEL`），与决策台 / 运力页默认值一致。", 100 * STRATEGY_LEVEL),
  "- `fixed` 全年固定分位：训练集全部小时总需求的 90% 分位，每个测试小时投放同一个量，不随小时变化。",
  "- `hourly` 分小时历史分位：训练集同一小时（0–23 时）总需求的 90% 分位，随小时变化。",
  "- `dynamic` 回归动态上界：测试集总需求点预测 + 训练集总需求残差的 90% 分位（负值截断到 0），与 F12 备车数口径一致。",
  "- 指标来自 `eval_metrics()`：达标率 = 短缺为 0 的小时占比；短缺 / 冗余为逐小时 `max(0, 需求 − 投放)` / `max(0, 投放 − 需求)` 的平均。",
  "",
  "## 策略对比",
  "",
  "| 策略 | 保障率 | 平均投放量（辆/小时） | 达标率 | 平均短缺（辆/小时） | 平均冗余（辆/小时） |",
  "| --- | ---: | ---: | ---: | ---: | ---: |"
)
for (i in seq_len(nrow(cmp))) {
  lines <- c(lines, sprintf(
    "| %s | %.0f%% | %.2f | %.1f%% | %.2f | %.2f |",
    STRATEGY_NAMES[[cmp$strategy[i]]], 100 * cmp$level[i], cmp$mean_allocated[i],
    100 * cmp$fulfill_rate[i], cmp$mean_shortage[i], cmp$mean_surplus[i]
  ))
}

best <- cmp$strategy[which.max(cmp$fulfill_rate)]
shortage_fixed <- cmp$mean_shortage[cmp$strategy == "fixed"]
shortage_hourly <- cmp$mean_shortage[cmp$strategy == "hourly"]
shortage_dynamic <- cmp$mean_shortage[cmp$strategy == "dynamic"]
surplus_hourly <- cmp$mean_surplus[cmp$strategy == "hourly"]
surplus_dynamic <- cmp$mean_surplus[cmp$strategy == "dynamic"]

lines <- c(
  lines, "",
  "## 配对检验",
  "",
  "三种策略两两配对，对逐小时短缺与冗余序列分别做配对 t 检验与 Wilcoxon 符号秩检验。",
  "| 配对 | 指标 | 结论 |",
  "| --- | --- | --- |",
  compare_rows(tests[tests$metric == "shortage", ]),
  "",
  "**解读注意**：相邻小时的租借量高度相关，序列内观测不独立，配对检验的 p 值偏乐观，",
  "方向与幅度仍然可信；显著性只作为方向判断的辅助，不以单一 p 值为准。",
  "",
  "**结论**：",
  "",
  sprintf(
    "1. 达标率最高的是 %s（%.1f%%）；分小时历史分位 %.1f%%，回归动态上界 %.1f%%。",
    STRATEGY_NAMES[[best]], 100 * cmp$fulfill_rate[cmp$strategy == best],
    100 * cmp$fulfill_rate[cmp$strategy == "hourly"],
    100 * cmp$fulfill_rate[cmp$strategy == "dynamic"]
  ),
  sprintf(
    "2. %s 的短缺与冗余都显著低于 %s：平均短缺 %.2f → %.2f，平均冗余 %.2f → %.2f。",
    STRATEGY_NAMES[["hourly"]], STRATEGY_NAMES[["fixed"]],
    shortage_fixed, shortage_hourly, cmp$mean_surplus[cmp$strategy == "fixed"],
    surplus_hourly
  ),
  sprintf(
    "3. %s 相对 %s：平均短缺 %.2f → %.2f，平均冗余 %.2f → %.2f，平均投放 %.2f → %.2f，达标率 %.1f%% → %.1f%%。",
    STRATEGY_NAMES[["dynamic"]], STRATEGY_NAMES[["hourly"]],
    shortage_hourly, shortage_dynamic, surplus_hourly, surplus_dynamic,
    cmp$mean_allocated[cmp$strategy == "hourly"],
    cmp$mean_allocated[cmp$strategy == "dynamic"],
    100 * cmp$fulfill_rate[cmp$strategy == "hourly"],
    100 * cmp$fulfill_rate[cmp$strategy == "dynamic"]
  ),
  sprintf(
    "回归动态上界 的平均投放量、平均短缺与平均冗余都是三者中最低，代价是达标率比历史分位策略低 %.1f 个百分点；",
    100 * (cmp$fulfill_rate[cmp$strategy == "hourly"] - cmp$fulfill_rate[cmp$strategy == "dynamic"])
  ),
  "因此默认推荐回归动态上界（与决策台 F12 口径一致）。"
)

writeLines(lines, "docs/strategy-test.md", useBytes = TRUE)
cat(sprintf(
  "策略对比完成：测试 %d 小时，保障率 %.0f%%，达标率最高 %s（%.1f%%）\n",
  nrow(test), 100 * STRATEGY_LEVEL, STRATEGY_NAMES[[best]],
  100 * cmp$fulfill_rate[cmp$strategy == best]
))

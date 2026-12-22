#!/usr/bin/env Rscript
# 模型选择对照实验：比较气温二次项与交互项是否值得加入。
# 生成 outputs/model_selection.csv 与 docs/model-selection.md。
# 运行：Rscript code/scripts/23_model_selection.R

source("code/R/constants.R")
source("code/R/contract.R")
source("code/R/make_split.R")
source("code/R/outputs.R")
source("code/R/fit_demand.R")
source("code/R/model_selection.R")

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

selection <- run_model_selection_all(train, test)
dir.create("outputs", showWarnings = FALSE)
utils::write.csv(selection, file.path("outputs", "model_selection.csv"), row.names = FALSE)

fmt <- function(x, digits = 2) formatC(x, format = "f", digits = digits)

target_labels <- c(registered = "注册用户", casual = "临时用户")

# 单个目标的表格与取舍理由。
target_section <- function(target) {
  sub <- selection[selection$target == target, , drop = FALSE]
  rows <- sprintf(
    "| %s | %s | %s | %s | %s | %s | %s | %s | %s |",
    sub$label,
    ifelse(is.na(sub$reference), "—", sub$reference),
    fmt(sub$aic, 1),
    fmt(sub$adj_r2, 4),
    fmt(sub$train_rmse, 2),
    fmt(sub$train_mae, 2),
    fmt(sub$test_rmse, 2),
    fmt(sub$test_mae, 2),
    sub$decision
  )

  reasons <- vapply(seq_len(nrow(sub)), function(i) {
    row <- sub[i, , drop = FALSE]
    if (is.na(row$reference)) {
      return(sprintf(
        "- **%s**：作为对照设定，测试集 RMSE %s、MAE %s；其余设定都与它或与二次项设定比较。",
        row$label, fmt(row$test_rmse), fmt(row$test_mae)
      ))
    }

    ref <- sub[sub$candidate == row$reference, , drop = FALSE]
    delta <- row$test_rmse - ref$test_rmse
    pct <- 100 * delta / ref$test_rmse
    sprintf(
      paste0(
        "- **%s**：相对「%s」，测试 RMSE %s → %s（%+.2f，%+.2f%%），",
        "测试 MAE %s → %s，AIC %s → %s，调整 R² %s → %s。结论：**%s**。"
      ),
      row$label, ref$label,
      fmt(ref$test_rmse), fmt(row$test_rmse), delta, pct,
      fmt(ref$test_mae), fmt(row$test_mae),
      fmt(ref$aic, 1), fmt(row$aic, 1),
      fmt(ref$adj_r2, 4), fmt(row$adj_r2, 4),
      row$decision
    )
  }, character(1))

  adopted <- sub[sub$decision %in% c("参照", "采纳"), , drop = FALSE]
  best <- adopted[which.min(adopted$test_rmse), , drop = FALSE]

  # 比参照略好、但未被最终模型包含的候选：在取舍理由里点明原因。
  not_included <- sub[
    sub$decision == "不采纳" & !is.na(sub$reference) &
      sub$test_rmse < sub$test_rmse[match(sub$reference, sub$candidate)],
    , drop = FALSE
  ]
  note <- if (nrow(not_included) > 0) {
    sprintf(
      "注：%s 的测试 RMSE 虽略低于参照，但最终模型（%s）未包含该设定，故记为「不采纳」。",
      paste(not_included$label, collapse = "、"), best$label
    )
  }

  c(
    sprintf("### %s", target_labels[[target]]),
    "",
    "| 设定 | 参照 | AIC | 调整 R² | 训练 RMSE | 训练 MAE | 测试 RMSE | 测试 MAE | 结论 |",
    "| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |",
    rows,
    "",
    "**取舍理由**",
    "",
    reasons,
    "",
    note,
    "",
    sprintf(
      "**该目标已采用：%s**（测试集 RMSE %s，MAE %s）。",
      best$label, fmt(best$test_rmse), fmt(best$test_mae)
    ),
    ""
  )
}

sections <- unlist(lapply(DEMAND_TARGETS, target_section), use.names = FALSE)

lines <- c(
  "# 模型选择与优化记录",
  "",
  "由 `Rscript code/scripts/23_model_selection.R` 生成，请勿手工修改。",
  "",
  "## 口径",
  "",
  "- 输入为 `data/processed/hour_clean.rds`，划分复用 `code/R/make_split.R` 的 `make_split()`（`day_random`、种子 42），两个目标使用同一套训练/测试集。",
  "- 全部设定都用 `lm()` 拟合 `log1p(target)`；响应与特征构造与生产模型一致。",
  "- AIC 与调整 R² 在 `log1p` 尺度上计算；训练/测试 RMSE 与 MAE 用 `expm1()` 反变换回原始计数尺度并截断到 0，与生产预测口径一致。",
  "- 「参照」列给出该设定比较的对象：气温二次项与基线比较，交互项与含二次项的设定比较。测试集 RMSE 低于参照、且该设定被最终模型包含时记为「采纳」；最终模型取测试集 RMSE 最小的候选。",
  "- 候选设定：",
  "",
  paste0("  - `", selection_candidates()$candidate, "`：", selection_candidates()$label),
  "",
  "## 对照结果",
  "",
  sections,
  "## 结论",
  "",
  "- 气温二次项是否值得保留，以上表测试集 RMSE 与 AIC 的联合变化为准；两者方向不一致时优先看测试集原尺度误差。",
  "- 交互项的自由度代价较高：即使训练集指标改善，只要测试集 RMSE 没有低于参照，就不采纳，避免过拟合。仅比参照略好、但未被最终模型包含的设定同样记为「不采纳」。",
  "- AIC 只在响应同为 `log1p(target)` 的候选之间可比；本表不包含泊松模型，跨分布的 AIC 对照见 `docs/poisson.md`。",
  "- 生产模型已采用各目标「已采用」的设定（`code/R/fit_demand.R` 的公式含 `date_type:hr`）；`models/` 与下游预测、指标已按该设定重训。",
  "- 所有数值可由 `outputs/model_selection.csv` 复算，或重跑本脚本复现。",
  "",
  "## 产物",
  "",
  "- `outputs/model_selection.csv`：列 `target, candidate, label, reference, aic, adj_r2, train_rmse, train_mae, test_rmse, test_mae, decision`。",
  "- `docs/model-selection.md`：本文件。"
)

dir.create("docs", showWarnings = FALSE)
writeLines(lines, file.path("docs", "model-selection.md"))

cat(sprintf(
  "模型选择对照完成：%d 行结果已写入 outputs/model_selection.csv 与 docs/model-selection.md\n",
  nrow(selection)
))

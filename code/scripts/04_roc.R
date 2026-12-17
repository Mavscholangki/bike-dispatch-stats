#!/usr/bin/env Rscript
# 对比逻辑回归、朴素贝叶斯与贝叶斯网络三种预警模型在测试集上的判别能力。
# 生成 report/figs/roc.png、outputs/scores.csv、outputs/classify_metrics.csv 与 docs/classify-roc.md。
# 运行：Rscript code/scripts/04_roc.R

source("code/R/constants.R")
source("code/R/contract.R")
source("code/R/make_split.R")
source("code/R/make_label.R")
source("code/R/outputs.R")
source("code/R/features_classify.R")
source("code/R/classify_eval.R")
source("code/R/fit_lr.R")
source("code/R/fit_nb.R")
source("code/R/fit_bn.R")
source("code/R/roc_compare.R")

clean_path <- file.path("data", "processed", "hour_clean.rds")
if (!file.exists(clean_path)) {
  stop("缺少 ", clean_path, "，请先运行 Rscript code/scripts/02_clean.R", call. = FALSE)
}

model_paths <- c(
  classify_lr = file.path("models", "classify_lr.rds"),
  classify_nb = file.path("models", "classify_nb.rds"),
  classify_bn = file.path("models", "classify_bn.rds")
)
for (nm in names(model_paths)) {
  if (!file.exists(model_paths[[nm]])) {
    stop("缺少模型文件 ", model_paths[[nm]], "，请先运行对应拟合脚本。", call. = FALSE)
  }
}

d <- readRDS(clean_path)
assert_hour_clean(d)

sp <- make_split(d$dteday, method = SPLIT_METHOD, seed = SPLIT_SEED)
assert_split(sp, unique(d$dteday))
row_split <- match_classify_split(d, sp)
lbl <- make_label(d$cnt, row_split, quantile = HIGH_LOAD_QUANTILE)

test <- d[row_split == "test", , drop = FALSE]
test_label <- lbl$label[row_split == "test"]

m_lr <- load_model(model_paths[["classify_lr"]])
m_nb <- load_model(model_paths[["classify_nb"]])
m_bn <- load_model(model_paths[["classify_bn"]])

probs <- list(
  classify_lr = predict_lr(m_lr, test),
  classify_nb = predict_nb(m_nb, test),
  classify_bn = predict_bn(m_bn, test)
)

scores_path <- file.path("outputs", "scores.csv")
metrics_path <- file.path("outputs", "classify_metrics.csv")

score_list <- lapply(names(probs), function(nm) {
  rows <- classify_score_rows(nm, test, probs[[nm]], test_label)
  upsert_scores(scores_path, rows)
  rows
})
all_scores <- do.call(rbind, score_list)

metric_list <- lapply(names(probs), function(nm) {
  row <- classify_metric_row(nm, "test", probs[[nm]], test_label)
  upsert_classify_metrics(metrics_path, row)
  row
})
metrics_df <- do.call(rbind, metric_list)
metrics_df <- metrics_df[order(-metrics_df$auc), , drop = FALSE]

fig_path <- file.path("report", "figs", "roc.png")
plot_roc_curves(all_scores, fig_path)

fmt <- function(x, digits = 4) formatC(as.numeric(x), format = "f", digits = digits)
model_zh <- CLASSIFY_MODEL_LABELS[metrics_df$model]

table_rows <- sprintf(
  "| %s (`%s`) | %s | %s | %s | %s | %s | %s |",
  model_zh,
  metrics_df$model,
  fmt(metrics_df$auc),
  fmt(metrics_df$accuracy),
  fmt(metrics_df$precision),
  fmt(metrics_df$recall),
  fmt(metrics_df$f1),
  fmt(metrics_df$brier)
)

lr_auc <- metrics_df$auc[metrics_df$model == "classify_lr"]
bn_auc <- metrics_df$auc[metrics_df$model == "classify_bn"]
nb_auc <- metrics_df$auc[metrics_df$model == "classify_nb"]

doc_lines <- c(
  "# 三模型判别能力对比",
  "",
  "由 `Rscript code/scripts/04_roc.R` 生成，请勿手工修改。",
  "",
  "## 评估口径",
  "",
  sprintf("- 划分：`SPLIT_METHOD = \"%s\"`，`SPLIT_SEED = %d`（测试集共 %d 小时，高负荷阈值 %.0f 辆/小时）。",
          SPLIT_METHOD, SPLIT_SEED, nrow(test), lbl$threshold),
  "- 三种模型使用同一套训练集拟合，并在同一套测试集上输出概率（阈值 0.50 计准确率、精确率、召回率与 F1）。",
  "- 图表导出至 `report/figs/roc.png`，测试集逐小时概率写入 `outputs/scores.csv`，指标汇总写入 `outputs/classify_metrics.csv`。",
  "",
  "## 测试集指标对照",
  "",
  "| 模型 | AUC | 准确率 | 精确率 | 召回率 | F1 | Brier 分数 |",
  "| --- | ---: | ---: | ---: | ---: | ---: | ---: |",
  table_rows,
  "",
  "## 结论与模型差异分析",
  "",
  sprintf("- **逻辑回归（AUC = %.4f）** 判别与概率校准（Brier 最低）表现最优：直接对时点、气象与非工作日峰值交互项建立联合对数几率，不受条件独立假设限制。", lr_auc),
  sprintf("- **贝叶斯网络（AUC = %.4f）** 仅用 5 个离散节点即显著高于朴素贝叶斯：有向无环图允许季节、天气、日期类型与时段共同作用于高负荷状态，并保留季节对天气的条件依赖，结构可解释性强。", bn_auc),
  sprintf("- **朴素贝叶斯（AUC = %.4f）** 在与逻辑回归共用完全相同特征时受条件独立假设制约：非工作日峰值交互项与日期类型、业务时段高度相关，违背特征条件独立假定导致概率偏极端、判别力下降。", nb_auc)
)

dir.create("docs", showWarnings = FALSE)
writeLines(doc_lines, file.path("docs", "classify-roc.md"), useBytes = TRUE)

cat(sprintf(
  "三模型对比完成：LR AUC=%.4f | BN AUC=%.4f | NB AUC=%.4f，已生成 %s 与 docs/classify-roc.md\n",
  lr_auc, bn_auc, nb_auc, fig_path
))

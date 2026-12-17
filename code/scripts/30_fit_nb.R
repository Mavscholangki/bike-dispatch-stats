#!/usr/bin/env Rscript
# 拟合高负荷预警朴素贝叶斯模型，写入模型与评估产物。
# 运行：Rscript code/scripts/30_fit_nb.R

source("code/R/constants.R")
source("code/R/contract.R")
source("code/R/make_split.R")
source("code/R/make_label.R")
source("code/R/outputs.R")
source("code/R/features_classify.R")
source("code/R/classify_eval.R")
source("code/R/fit_nb.R")

path <- file.path("data", "processed", "hour_clean.rds")
if (!file.exists(path)) {
  stop("缺少 ", path, "，请先运行 Rscript code/scripts/02_clean.R", call. = FALSE)
}

d <- readRDS(path)
assert_hour_clean(d)

sp <- make_split(d$dteday, method = SPLIT_METHOD, seed = SPLIT_SEED)
assert_split(sp, unique(d$dteday))
row_split <- match_classify_split(d, sp)

lbl <- make_label(d$cnt, row_split, quantile = HIGH_LOAD_QUANTILE)

is_train <- row_split == "train"
train <- d[is_train, , drop = FALSE]
test <- d[!is_train, , drop = FALSE]
train_label <- lbl$label[is_train]
test_label <- lbl$label[!is_train]

model <- fit_nb(train, train_label)
model_path <- file.path("models", "classify_nb.rds")
save_model(model, model_path)

prob_test <- predict_nb(model, test)
score_rows <- classify_score_rows("classify_nb", test, prob_test, test_label)
upsert_scores(file.path("outputs", "scores.csv"), score_rows)

metric_row <- classify_metric_row("classify_nb", "test", prob_test, test_label)
upsert_classify_metrics(file.path("outputs", "classify_metrics.csv"), metric_row)

cat(sprintf(
  "朴素贝叶斯模型：训练 %d 行，测试 %d 行，AUC %.4f，准确率 %.4f，模型 %.1f KB\n",
  nrow(train), nrow(test), metric_row$auc, metric_row$accuracy,
  file.size(model_path) / 1024
))

#!/usr/bin/env Rscript
# 拟合注册用户需求回归模型，写入模型与预测/指标产物。
# 运行：Rscript code/scripts/17_fit_registered.R

source("code/R/constants.R")
source("code/R/contract.R")
source("code/R/make_split.R")
source("code/R/outputs.R")
source("code/R/fit_demand.R")
source("code/R/fit_registered.R")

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

model <- fit_registered(train)
model_path <- file.path("models", "regress_registered.rds")
save_model(model, model_path)

pred <- predict_demand(model, test)
pred_rows <- demand_predictions("registered", "test", test, test$registered, pred)
upsert_predictions(file.path("outputs", "predictions.csv"), pred_rows)

metric_row <- demand_metric_row("registered", "test", test$registered, pred$pred)
upsert_metrics(file.path("outputs", "metrics.csv"), metric_row)

cat(sprintf(
  "注册用户模型：训练 %d 行，测试 %d 行，RMSE %.2f，MAE %.2f，模型 %.1f KB\n",
  nrow(train), nrow(test), metric_row$rmse, metric_row$mae,
  file.size(model_path) / 1024
))

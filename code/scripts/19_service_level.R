#!/usr/bin/env Rscript
# 保障率换算备车数、期望短缺与冗余，写 outputs/service_level.csv 与 docs/service-level.md。
# 运行：Rscript code/scripts/19_service_level.R

source("code/R/constants.R")
source("code/R/contract.R")
source("code/R/make_split.R")
source("code/R/outputs.R")
source("code/R/eval_metrics.R")
source("code/R/fit_demand.R")
source("code/R/upper_to_service.R")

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

pred_train_registered <- predict_demand(model_registered, train)$pred
pred_train_casual <- predict_demand(model_casual, train)$pred
residuals <- demand_residuals(
  train$registered, train$casual,
  pred_train_registered, pred_train_casual
)

pred_test_registered <- predict_demand(model_registered, test)$pred
pred_test_casual <- predict_demand(model_casual, test)$pred
total_pred <- total_prediction(pred_test_registered, pred_test_casual)

levels <- c(0.50, 0.75, 0.90, 0.95, 0.99)
tab <- service_level_table(total_pred, residuals, levels)

dir.create("outputs", showWarnings = FALSE)
utils::write.csv(tab, file.path("outputs", "service_level.csv"), row.names = FALSE)

fmt <- function(x) formatC(x, format = "f", digits = 3)
rows <- sprintf(
  "| %d%% | %s | %s | %s |",
  round(tab$service_level * 100), fmt(tab$bikes),
  fmt(tab$mean_shortage), fmt(tab$mean_surplus)
)

lines <- c(
  "# 保障率换算备车数与短缺冗余",
  "",
  "由 `Rscript code/scripts/19_service_level.R` 生成，请勿手工修改。",
  "",
  "## 口径",
  "",
  "- 总需求点预测 = 注册用户模型点预测 + 临时用户模型点预测（测试集逐小时）。",
  sprintf(
    "- 训练集残差 = 总需求实际值 − 总需求点预测，原尺度；共 %d 条。用其经验分布（type = 7 分位数）构造预测分布，不假设正态。",
    length(residuals)
  ),
  "- 保障率 p 下的小时备车数 = max(0, 总预测 + 残差的 p 分位数)。",
  "- 表中 `bikes` 为测试集各小时备车数的平均值（辆/小时）；`mean_shortage`、`mean_surplus` 为逐小时、逐残差场景的平均短缺与冗余（辆/小时）。",
  "- 期望短缺与冗余复用 `eval_metrics()`：对每个小时，把该小时预测与全部训练残差相加得到需求场景，逐场景计算 max(0, demand − allocated) 与 max(0, allocated − demand)，再对小时取平均；需求场景截断到 0。",
  "- 残差在总需求口径上计算：先把 registered 与 casual 的实际值、预测值分别相加，再取差。",
  "",
  "## 结果",
  "",
  sprintf(
    "测试集 %d 小时，训练集 %d 小时，训练残差 %d 条。",
    nrow(test), nrow(train), length(residuals)
  ),
  "",
  "| 保障率 | 备车数（辆/小时） | 期望短缺（辆/小时） | 期望冗余（辆/小时） |",
  "| ---: | ---: | ---: | ---: |",
  rows,
  "",
  "## 单调性",
  "",
  "保障率升高时经验分位数不减，因此备车数不减、期望短缺不增、期望冗余不减。该性质由 `code/tests/test-upper-to-service.R` 断言。",
  "",
  "## 复算",
  "",
  "```sh",
  "Rscript code/scripts/02_clean.R",
  "Rscript code/scripts/17_fit_registered.R",
  "Rscript code/scripts/18_fit_casual.R",
  "Rscript code/scripts/19_service_level.R",
  "```"
)

dir.create("docs", showWarnings = FALSE)
writeLines(lines, file.path("docs", "service-level.md"))

cat(sprintf(
  "保障率换算完成：%d 个保障率，测试 %d 小时，训练残差 %d 条，已写入 outputs/service_level.csv 与 docs/service-level.md\n",
  nrow(tab), nrow(test), length(residuals)
))

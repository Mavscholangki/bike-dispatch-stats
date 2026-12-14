#!/usr/bin/env Rscript
# 按注册/临时用户预测占比推断小时投放配比，写 outputs/allocation.csv。
# 运行：Rscript code/scripts/20_allocation.R

source("code/R/constants.R")
source("code/R/contract.R")
source("code/R/make_split.R")
source("code/R/outputs.R")
source("code/R/fit_demand.R")
source("code/R/allocation.R")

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

test <- d[d$split == "test", ]

model_registered <- load_model(model_paths[["registered"]])
model_casual <- load_model(model_paths[["casual"]])

pred_registered <- predict_demand(model_registered, test)$pred
pred_casual <- predict_demand(model_casual, test)$pred

shares <- allocation_share(pred_registered, pred_casual)
out <- data.frame(
  dteday = test$dteday,
  hr = as.integer(test$hr),
  shares,
  stringsAsFactors = FALSE
)
out <- out[order(out$dteday, out$hr), , drop = FALSE]
rownames(out) <- NULL

dir.create("outputs", showWarnings = FALSE)
utils::write.csv(out, file.path("outputs", "allocation.csv"), row.names = FALSE)

cat(sprintf(
  "区域配比完成：测试 %d 小时，注册占比均值 %.3f，临时占比均值 %.3f，已写入 outputs/allocation.csv\n",
  nrow(out), mean(out$registered_share), mean(out$casual_share)
))

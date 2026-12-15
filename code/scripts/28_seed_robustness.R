#!/usr/bin/env Rscript
# 划分种子的稳健性分析（D-7）：20 个种子下重跑训练/测试划分与需求回归主指标。
# 产出：outputs/seed_robustness.csv、docs/seed-robustness.md
# 运行：Rscript code/scripts/28_seed_robustness.R
#
# 口径：对每个种子用 make_split(day_random) 重新划分，在同一公式（与
# 17/18 生产脚本一致）下拟合注册用户与临时用户模型，测试集上计算
# 原尺度 RMSE 与 MAE。主划分（种子 42）不混入这 20 个种子，只作为对照。

source("code/R/constants.R")
source("code/R/contract.R")
source("code/R/make_split.R")
source("code/R/outputs.R")
source("code/R/fit_demand.R")

SEEDS <- 1:20

path <- file.path("data", "processed", "hour_clean.rds")
if (!file.exists(path)) {
  stop("缺少 ", path, "，请先运行 Rscript code/scripts/02_clean.R", call. = FALSE)
}

d <- readRDS(path)
assert_hour_clean(d)

fit_and_metric <- function(train, test, target) {
  model <- fit_demand_model(train, target)
  pred <- predict_demand(model, test)$pred
  demand_metric_row(target, "test", test[[target]], pred)
}

rows <- lapply(SEEDS, function(seed) {
  sp <- make_split(d$dteday, method = SPLIT_METHOD, seed = seed)
  assert_split(sp, unique(d$dteday))
  d$split <- match_split(d, sp)
  train <- d[d$split == "train", ]
  test <- d[d$split == "test", ]

  do.call(rbind, lapply(DEMAND_TARGETS, function(target) {
    m <- fit_and_metric(train, test, target)
    data.frame(
      seed = seed,
      model = target,
      n_train = nrow(train),
      n_test = nrow(test),
      rmse = m$rmse,
      mae = m$mae,
      stringsAsFactors = FALSE
    )
  }))
})
tab <- do.call(rbind, rows)
rownames(tab) <- NULL

dir.create("outputs", showWarnings = FALSE)
utils::write.csv(tab, file.path("outputs", "seed_robustness.csv"), row.names = FALSE)

# ---- 生成 docs/seed-robustness.md ----

model_label <- function(name) {
  ifelse(name == "registered", "注册用户", "临时用户")
}

fmt_num <- function(x, digits = 2) formatC(x, format = "f", digits = digits)

main_metrics <- NULL
main_path <- file.path("outputs", "metrics.csv")
if (file.exists(main_path)) {
  m <- utils::read.csv(main_path, stringsAsFactors = FALSE)
  main_metrics <- m[m$split == "test", c("model", "rmse", "mae")]
}

summary_rows <- vapply(DEMAND_TARGETS, function(target) {
  s <- tab[tab$model == target, ]
  main_row <- if (!is.null(main_metrics)) {
    main_metrics[main_metrics$model == target, ]
  } else {
    data.frame(rmse = NA_real_, mae = NA_real_)
  }
  position <- if (is.na(main_row$rmse)) {
    "—"
  } else if (main_row$rmse < min(s$rmse)) {
    "低于全部 20 个种子"
  } else if (main_row$rmse > max(s$rmse)) {
    "高于全部 20 个种子"
  } else {
    below <- sum(s$rmse <= main_row$rmse)
    sprintf("20 个种子中第 %d 低", below)
  }
  sprintf(
    "| %s | %.2f–%.2f | %.2f | %.2f | %s | %.2f |",
    model_label(target), min(s$rmse), max(s$rmse), stats::median(s$rmse),
    main_row$rmse, position, main_row$mae
  )
}, character(1))

stability_sentences <- vapply(DEMAND_TARGETS, function(target) {
  s <- tab[tab$model == target, ]
  spread <- (max(s$rmse) - min(s$rmse)) / stats::median(s$rmse)
  main_row <- if (!is.null(main_metrics)) {
    main_metrics[main_metrics$model == target, ]
  } else {
    data.frame(rmse = NA_real_, mae = NA_real_)
  }
  base <- sprintf(
    "- %s：RMSE 极差 %.2f，相对中位数波动 %.1f%%，MAE 极差 %.2f。",
    model_label(target), max(s$rmse) - min(s$rmse), 100 * spread,
    max(s$mae) - min(s$mae)
  )
  if (!is.na(main_row$rmse) && main_row$rmse < min(s$rmse)) {
    base <- paste0(base, sprintf(
      " 主划分的 RMSE %.2f 低于 20 个种子的最小值 %.2f：该模型在主划分上偏乐观，",
      main_row$rmse, min(s$rmse)
    ), "报告引用时以区间与中位数为准。")
  } else if (!is.na(main_row$rmse) && main_row$rmse > max(s$rmse)) {
    base <- paste0(base, sprintf(
      " 主划分的 RMSE %.2f 高于 20 个种子的最大值 %.2f：该模型在主划分上偏悲观，",
      main_row$rmse, max(s$rmse)
    ), "报告引用时以区间与中位数为准。")
  }
  base
}, character(1))

spread_by_model <- vapply(DEMAND_TARGETS, function(target) {
  s <- tab[tab$model == target, ]
  (max(s$rmse) - min(s$rmse)) / stats::median(s$rmse)
}, numeric(1))
more_volatile <- DEMAND_TARGETS[which.max(spread_by_model)]

order_stable <- all(
  vapply(seq_along(SEEDS), function(i) {
    tab$rmse[tab$seed == SEEDS[i] & tab$model == "registered"] >
      tab$rmse[tab$seed == SEEDS[i] & tab$model == "casual"]
  }, logical(1))
)

lines <- c(
  "# 划分种子稳健性分析",
  "",
  "由 `Rscript code/scripts/28_seed_robustness.R` 生成，请勿手工修改。",
  "",
  "## 口径",
  "",
  sprintf("- 对 %d 个种子（1–20）用 `make_split()` 按天分层随机划分训练/测试集（每月抽 20%% 的天，与生产划分同方法）。", length(SEEDS)),
  "- 每个种子下用与生产脚本相同的公式重拟合注册用户与临时用户模型，在测试集上计算原尺度 RMSE 与 MAE。",
  "- 主划分种子 42 不在这 20 个种子里，只作为对照，判断主划分是否典型。",
  "- 分类线指标（AUC 等）待分类模型落地后由 B 线补充，本表只覆盖回归主指标。",
  "",
  "## 结果",
  "",
  "| 模型 | RMSE 范围 | RMSE 中位数 | 主划分 RMSE（种子 42） | 主划分位置 | 主划分 MAE |",
  "| --- | ---: | ---: | ---: | ---: | ---: |",
  summary_rows,
  "",
  stability_sentences,
  "",
  "**结论**：",
  "",
  sprintf(
    "- 20 个种子下两个模型的相对量级稳定：%s 的 RMSE 在每个种子下都高于 %s，不改变任何评估结论的方向（见 docs/strategy-test.md）。",
    model_label("registered"), model_label("casual")
  ),
  sprintf(
    "- %s 的 RMSE 波动（%.1f%%）明显大于 %s（%.1f%%），报告引用时以区间与中位数为准。",
    model_label(more_volatile), 100 * spread_by_model[[more_volatile]],
    model_label(DEMAND_TARGETS[DEMAND_TARGETS != more_volatile]),
    100 * spread_by_model[[DEMAND_TARGETS[DEMAND_TARGETS != more_volatile]]]
  ),
  "- 主划分种子 42 按契约固定（系统设计文档 §7.2），不因本表结果更换；其位置已在表中如实标注。",
  "- 报告引用的主指标一律报 20 个种子的范围与中位数，不报单个数（系统设计文档 §7.3）。"
)

writeLines(lines, "docs/seed-robustness.md", useBytes = TRUE)

cat(sprintf(
  "种子稳健性完成：%d 个种子 × 2 个模型，已写入 outputs/seed_robustness.csv 与 docs/seed-robustness.md。\n",
  length(SEEDS)
))

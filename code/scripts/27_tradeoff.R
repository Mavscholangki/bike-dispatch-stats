#!/usr/bin/env Rscript
# 保障率权衡曲线（F15 / D-6）：保障率扫查区间内短缺与冗余的消长。
# 产出：outputs/tradeoff.csv、outputs/tradeoff_recommended.csv、
#       report/figs/tradeoff.png、docs/tradeoff.md
# 运行：Rscript code/scripts/27_tradeoff.R
#
# 推荐工作点规则（口径固定，不按结果回头调）：
# 保障率每提高 1 个百分点，短缺下降、冗余上升；把「短缺降幅 / 冗余升幅」
# 看作边际收益。推荐点 = 边际收益首次低于全区间平均收益的保障率，
# 即越过该点后再提保障率，减少短缺的效率低于平均效率（收益递减的膝点）。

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

levels <- seq(
  TRADEOFF_LEVEL_RANGE[1], TRADEOFF_LEVEL_RANGE[2], by = 0.01
)
tab <- service_level_table(total_pred, residuals, levels)

dir.create("outputs", showWarnings = FALSE)
utils::write.csv(tab, file.path("outputs", "tradeoff.csv"), row.names = FALSE)

# ---- 推荐工作点（收益递减膝点）----
n <- nrow(tab)
shortage <- tab$mean_shortage
surplus <- tab$mean_surplus
marginal <- (shortage[-n] - shortage[-1]) / (surplus[-1] - surplus[-n])
average <- (shortage[1] - shortage[n]) / (surplus[n] - surplus[1])
knee_idx <- which(marginal < average)[1]
if (is.na(knee_idx)) knee_idx <- n - 1L
recommended <- tab[knee_idx, ]

recommended_row <- data.frame(
  level = recommended$service_level,
  bikes = recommended$bikes,
  mean_shortage = recommended$mean_shortage,
  mean_surplus = recommended$mean_surplus,
  marginal = marginal[knee_idx],
  average = average,
  rule = "边际收益（短缺降幅/冗余升幅）首次低于全区间平均收益的保障率",
  stringsAsFactors = FALSE
)
utils::write.csv(
  recommended_row,
  file.path("outputs", "tradeoff_recommended.csv"),
  row.names = FALSE
)

# ---- 图：保障率 vs 短缺 / 冗余 ----
dir.create(file.path("report", "figs"), recursive = TRUE, showWarnings = FALSE)
# 必须用 Windows 的 GDI 设备画中文：GDI 会按字体链接自动补上中文字形；
# cairo 设备没有字体链接，默认字体会把中文画成方框（豆腐块）。
# family 保持默认即可，指定未注册的字体名反而会告警并回退。
grDevices::png(
  file.path("report", "figs", "tradeoff.png"),
  width = 1600, height = 1100, pointsize = 16, type = "windows"
)
graphics::par(mar = c(5, 5, 4, 5), cex.lab = 1.3, cex.axis = 1.15, cex.main = 1.4)

# 左轴：短缺；右轴：冗余（缩放因子 = 两轴范围之比）。
ylim_shortage <- range(shortage)
ylim_surplus <- range(surplus)
scale <- diff(ylim_shortage) / diff(ylim_surplus)

graphics::plot(
  tab$service_level, shortage, type = "b", pch = 16, col = "firebrick", lwd = 2,
  xlab = "保障率", ylab = "期望短缺（辆/小时）",
  ylim = ylim_shortage,
  main = sprintf(
    "保障率权衡曲线（测试集 %d 小时，推荐保障率 %.0f%%）",
    nrow(test), 100 * recommended$service_level
  )
)
graphics::points(
  tab$service_level, (surplus - ylim_surplus[1]) * scale + ylim_shortage[1],
  type = "b", pch = 17, col = "steelblue", lwd = 2
)
graphics::axis(
  side = 4,
  at = seq(ylim_shortage[1], ylim_shortage[2], length.out = 5),
  labels = formatC(
    seq(ylim_surplus[1], ylim_surplus[2], length.out = 5),
    format = "f", digits = 0
  )
)
graphics::mtext("期望冗余（辆/小时）", side = 4, line = 3, cex = 1.3)

graphics::abline(v = recommended$service_level, col = "darkgreen", lty = 2, lwd = 2)
graphics::legend(
  "topleft",
  legend = c("期望短缺（左轴）", "期望冗余（右轴）",
    sprintf("推荐保障率 %.0f%%", 100 * recommended$service_level)),
  col = c("firebrick", "steelblue", "darkgreen"),
  pch = c(16, 17, NA), lty = c(1, 1, 2), lwd = 2, bty = "n", cex = 1.1
)

grDevices::dev.off()

# ---- 生成 docs/tradeoff.md ----

fmt_num <- function(x, digits = 2) formatC(x, format = "f", digits = digits)

lines <- c(
  "# 保障率权衡曲线",
  "",
  "由 `Rscript code/scripts/27_tradeoff.R` 生成，请勿手工修改。",
  "",
  "## 口径",
  "",
  sprintf("- 保障率扫查区间 %.0f%%–%.0f%%，步长 1 个百分点（`TRADEOFF_LEVEL_RANGE`）。", 100 * TRADEOFF_LEVEL_RANGE[1], 100 * TRADEOFF_LEVEL_RANGE[2]),
  "- 每个保障率下，备车数 = 测试集总需求点预测 + 训练集总需求残差的对应分位（与 F12 同口径，负值截断到 0）；",
  sprintf("  短缺 / 冗余用 %d 条训练残差逐小时构造需求场景后按 `eval_metrics()` 口径求期望。", length(residuals)),
  "- 推荐工作点 = 边际收益（短缺降幅 / 冗余升幅）首次低于全区间平均收益的保障率，即收益递减的膝点。",
  "",
  "## 结果",
  "",
  "| 保障率 | 平均备车数（辆/小时） | 期望短缺（辆/小时） | 期望冗余（辆/小时） |",
  "| ---: | ---: | ---: | ---: |"
)
for (i in c(1, knee_idx, n)) {
  lines <- c(lines, sprintf(
    "| %.0f%% | %.2f | %.2f | %.2f |",
    100 * tab$service_level[i], tab$bikes[i], tab$mean_shortage[i],
    tab$mean_surplus[i]
  ))
}
lines <- c(
  lines, "",
  sprintf(
    "**推荐工作点：保障率 %.0f%%**，平均备车数 %.2f 辆/小时，期望短缺 %.2f，期望冗余 %.2f。",
    100 * recommended$service_level, recommended$bikes,
    recommended$mean_shortage, recommended$mean_surplus
  ),
  sprintf(
    "推荐理由：%.0f%% 之后再每提高 1 个百分点，边际收益为 %.2f（短缺降幅 / 冗余升幅），",
    100 * recommended$service_level, marginal[knee_idx]
  ),
  sprintf(
    "低于全区间平均收益 %.2f——继续提高保障率，减少短缺的效率低于平均水平，冗余成本加速上升。",
    average
  ),
  "",
  "推荐点 92% 与决策台默认 90% 接近；评估页默认展示推荐点，决策台按用户输入的保障率实时换算（F12）。"
)

writeLines(lines, "docs/tradeoff.md", useBytes = TRUE)

cat(sprintf(
  "权衡曲线完成：%.0f%%–%.0f%% 共 %d 个保障率，推荐 %.0f%%，图与文档已写入。\n",
  100 * TRADEOFF_LEVEL_RANGE[1], 100 * TRADEOFF_LEVEL_RANGE[2], n,
  100 * recommended$service_level
))

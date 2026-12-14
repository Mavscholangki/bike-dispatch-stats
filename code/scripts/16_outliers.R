# 生成异常值清单与判定文档。
# 运行：Rscript code/scripts/16_outliers.R

source("code/R/constants.R")
source("code/R/find_outliers.R")

path <- file.path("data", "processed", "hour_clean.rds")
if (!file.exists(path)) {
  stop("缺少 ", path, "，请先运行 Rscript code/scripts/02_clean.R", call. = FALSE)
}

d <- readRDS(path)
res <- find_outliers(d)

dir.create("outputs", showWarnings = FALSE)
utils::write.csv(res, file.path("outputs", "outliers.csv"), row.names = FALSE)

methods <- c("iqr_hour", "zero_daytime", "flat_run")
method_labels <- c(
  iqr_hour = "按小时分层 IQR",
  zero_daytime = "白天零租借",
  flat_run = "连续同值"
)
by_method <- table(factor(res$method, levels = methods))
by_verdict <- table(factor(res$verdict, levels = c("保留", "标记", "剔除")))
records <- nrow(unique(res[, c("dteday", "hr")]))

table_rows <- if (nrow(res) == 0) {
  "| 无 |  |  |  |  |  |  |"
} else {
  sprintf(
    "| %s | %02d | %d | %s | %g | %s | %s |",
    format(res$dteday), res$hr, res$cnt, method_labels[res$method],
    res$statistic, res$verdict, res$reason
  )
}

lines <- c(
  "# 异常值检测",
  "",
  sprintf("清洗后 %d 小时观测，命中 %d 条记录。", nrow(d), records),
  "",
  "由 `Rscript code/scripts/16_outliers.R` 生成，请勿手工修改。",
  "",
  "## 检测标准",
  "",
  sprintf(
    "- 按小时分层 IQR：对每个小时单独取 Q1、Q3，上界 = Q3 + %g × IQR；超过上界的记为上尾极端值。计数非负，只看上界。",
    OUTLIER_IQR_MULTIPLIER
  ),
  sprintf("- 白天零租借：%d–%d 时（含端点）`cnt = 0`。",
          min(OUTLIER_DAYTIME_HOURS), max(OUTLIER_DAYTIME_HOURS)),
  sprintf("- 连续同值：按时间顺序连续 %d 小时 `cnt` 相同，断档处重新计数。", OUTLIER_FLAT_HOURS),
  "- 统计量列：IQR 规则取该小时的上界，白天零租借取 0，连续同值取游程长度。",
  "",
  "阈值集中在 `code/R/constants.R`，先定阈值再跑数据，不按结果回头调整。",
  "",
  "## 命中数量",
  "",
  "| 方法 | 条数 |",
  "| --- | --- |",
  sprintf("| %s | %d |", method_labels[methods], as.integer(by_method)),
  "",
  "## 逐条判定",
  "",
  "| 日期 | 小时 | cnt | 方法 | 统计量 | 判定 | 理由 |",
  "| --- | --- | --- | --- | --- | --- | --- |",
  table_rows,
  "",
  "当前数据中三种方法没有重叠，每条命中记录只出现一行。",
  "",
  "## 最终处理",
  "",
  sprintf("保留 %d 条、标记 %d 条、剔除 %d 条。",
          by_verdict[["保留"]], by_verdict[["标记"]], by_verdict[["剔除"]]),
  "",
  "IQR 标出的记录是相对该小时的极端值，多为真实需求波动，容量规划需要覆盖，因此保留。",
  "业务规则命中只做标记、不剔除，避免破坏小时序列；本次数据中白天零租借与连续 24 小时同值均未命中。",
  "没有从 `data/processed/hour_clean.rds` 删除任何行；IQR 极端值可在后续残差诊断中重点检查。",
  ""
)

dir.create("docs", showWarnings = FALSE)
writeLines(lines, "docs/outlier-check.md", useBytes = TRUE)
cat(sprintf("已写入 outputs/outliers.csv 与 docs/outlier-check.md，共命中 %d 条记录\n", records))

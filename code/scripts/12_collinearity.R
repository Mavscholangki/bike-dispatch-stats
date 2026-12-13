# 生成共线诊断文档。
# 运行：Rscript code/scripts/12_collinearity.R

source("code/R/collinearity.R")

d <- read.csv("data/raw/hour.csv", stringsAsFactors = FALSE)
vars <- c("temp", "atemp", "hum", "windspeed")
labels <- c(temp = "温度", atemp = "体感温度", hum = "湿度", windspeed = "风速")
threshold <- 10

cm <- cor_matrix(d, vars)
vt <- vif_table(d, vars)

cor_rows <- sprintf("| %s | %s |", labels[vars],
  apply(cm, 1, function(r) paste(sprintf("%.3f", r), collapse = " | ")))
vif_rows <- sprintf("| %s | %.2f |", labels[vt$variable], vt$vif)

high <- vt$variable[vt$vif > threshold]
conclusion <- if (length(high) > 0) {
  sprintf(
    "VIF 超过 %g 的变量：%s。这些变量高度相关，特征阶段只保留其中一个，清洗数据仍保留原列以便复核。",
    threshold, paste(labels[high], collapse = "、")
  )
} else {
  sprintf("没有变量的 VIF 超过 %g。", threshold)
}

lines <- c(
  "# 共线诊断",
  "",
  sprintf("候选变量：%s。", paste(labels[vars], collapse = "、")),
  "",
  "由 `Rscript code/scripts/12_collinearity.R` 生成，请勿手工修改。",
  "",
  "## 相关系数",
  "",
  paste0("| 变量 | ", paste(labels[vars], collapse = " | "), " |"),
  paste0("| --- |", paste(rep(" --- |", length(vars)), collapse = "")),
  cor_rows,
  "",
  "## 方差膨胀因子",
  "",
  "| 变量 | VIF |",
  "| --- | --- |",
  vif_rows,
  "",
  "## 结论",
  "",
  sprintf("阈值取 VIF > %g。", threshold),
  "",
  conclusion,
  ""
)

dir.create("docs", showWarnings = FALSE)
writeLines(lines, "docs/collinearity.md", useBytes = TRUE)
cat("已写入 docs/collinearity.md\n")

# 生成日期类型分布文档。
# 运行：Rscript code/scripts/10_date_types.R

source("code/R/constants.R")
source("code/R/classify_date.R")

d <- read.csv("data/raw/hour.csv", stringsAsFactors = FALSE)
dates <- sort(unique(as.Date(d$dteday)))
type <- classify_date(dates)

tab <- table(type)
lines <- c(
  "# 日期类型",
  "",
  sprintf("按日期统计，共 %d 天。", length(dates)),
  "",
  "由 `Rscript code/scripts/10_date_types.R` 生成，请勿手工修改。",
  "",
  "| 类型 | 天数 |",
  "| --- | --- |",
  sprintf("| %s | %d |", names(tab), as.integer(tab)),
  "",
  "## 判定规则",
  "",
  "- 周六、周日为周末，优先级最高",
  "- 联邦与地方假日中，早高峰消失的归为全民节假日，通勤照常的归为部分放假日",
  "- 其余为普通工作日",
  "",
  "## 全民节假日",
  "",
  paste0("- ", format(FULL_HOLIDAYS)),
  "",
  "## 部分放假日",
  "",
  paste0("- ", format(PARTIAL_HOLIDAYS)),
  ""
)

dir.create("docs", showWarnings = FALSE)
writeLines(lines, "docs/date-types.md", useBytes = TRUE)
cat("已写入 docs/date-types.md\n")

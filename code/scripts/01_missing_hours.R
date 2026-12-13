# 生成缺失时段清单与分布文档。
# 运行：Rscript code/scripts/01_missing_hours.R

source("code/R/find_missing_hours.R")

d <- read.csv("data/raw/hour.csv", stringsAsFactors = FALSE)
missing <- find_missing_hours(d$dteday, d$hr)

first <- min(as.Date(d$dteday))
last <- max(as.Date(d$dteday))
total_hours <- as.integer(last - first + 1L) * 24L

month_tab <- table(format(missing$dteday, "%Y-%m"))
hour_tab <- table(factor(missing$hr, levels = 0:23))

ord <- order(missing$dteday, missing$hr)
m <- missing[ord, ]
ts <- as.POSIXct(paste(m$dteday, sprintf("%02d:00:00", m$hr)), tz = "UTC")
runs <- split(ts, cumsum(c(1, diff(as.numeric(ts)) != 3600)))
runs <- runs[lengths(runs) >= 2]

lines <- c(
  "# 缺失时段",
  "",
  sprintf("原始数据 %d 行，覆盖 %s 至 %s，应有 %d 小时，缺失 %d 小时。",
          nrow(d), format(first), format(last), total_hours, nrow(missing)),
  "",
  "由 `Rscript code/scripts/01_missing_hours.R` 生成，请勿手工修改。",
  "",
  "## 按年月",
  "",
  "| 年月 | 缺失小时数 |",
  "| --- | --- |",
  sprintf("| %s | %d |", names(month_tab), as.integer(month_tab)),
  "",
  "## 按小时",
  "",
  "| 小时 | 缺失小时数 |",
  "| --- | --- |",
  sprintf("| %02d | %d |", 0:23, as.integer(hour_tab)),
  "",
  "## 连续断档（2 小时及以上）",
  "",
  "| 起始 | 结束 | 小时数 |",
  "| --- | --- | --- |",
  vapply(runs, function(g) sprintf("| %s | %s | %d |",
    format(min(g), "%Y-%m-%d %H:00"),
    format(max(g), "%Y-%m-%d %H:00"),
    length(g)), character(1)),
  ""
)

dir.create("docs", showWarnings = FALSE)
writeLines(lines, "docs/missing-hours.md", useBytes = TRUE)
cat("缺失", nrow(missing), "小时，已写入 docs/missing-hours.md\n")

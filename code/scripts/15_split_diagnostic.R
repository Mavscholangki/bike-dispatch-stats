# 生成两种划分方法的训练集与测试集诊断。
# 运行：Rscript code/scripts/15_split_diagnostic.R

source("code/R/constants.R")
source("code/R/find_missing_hours.R")
source("code/R/make_split.R")
source("code/R/split_diagnostic.R")

raw <- read.csv(file.path("data", "raw", "hour.csv"), stringsAsFactors = FALSE)
res <- do.call(rbind, lapply(SPLIT_METHODS, function(m) {
  split_diagnostic(raw$dteday, raw$hr, method = m)
}))

dir.create("outputs", showWarnings = FALSE)
utils::write.csv(res, file.path("outputs", "split_diagnostic.csv"), row.names = FALSE)

fmt_row <- function(tab) {
  with(tab, sprintf(
    "| %s | %s | %d | %d | %d | %d | %.2f%% | %d | %.1f%% |",
    method, split, days, expected_hours, observed_hours, missing_hours,
    100 * missing_rate, affected_days, 100 * affected_day_share
  ))
}

missing <- find_missing_hours(raw$dteday, raw$hr)
ratio_text <- function(m) {
  r <- res[res$method == m, ]
  if (min(r$missing_rate) == 0) {
    return(sprintf("%s：有一侧缺失率为 0，无法计算倍数。", m))
  }
  ratio <- max(r$missing_rate) / min(r$missing_rate)
  if (ratio <= 2) {
    return(sprintf("%s：测试集缺失率是训练集的 %.2f 倍，未超过 2 倍。", m, ratio))
  }

  split <- make_split(raw$dteday, method = m)
  missing_split <- split$split[match(missing$dteday, split$dteday)]
  top <- sort(table(missing$dteday[missing_split == "test"]), decreasing = TRUE)
  top <- utils::head(top, 3)
  dates <- paste(sprintf("%s（%d 小时）", names(top), as.integer(top)), collapse = "、")
  sprintf(
    "%s：测试集缺失率是训练集的 %.2f 倍，超过 2 倍。该方法的测试集固定为每月后 7 天，而主要断档集中在月末：%s。",
    m, ratio, dates
  )
}

lines <- c(
  "# 划分诊断",
  "",
  sprintf("原始数据 %d 小时观测，覆盖 %s 至 %s。", nrow(raw),
          min(as.Date(raw$dteday)), max(as.Date(raw$dteday))),
  "",
  "由 `Rscript code/scripts/15_split_diagnostic.R` 生成，请勿手工修改。",
  "",
  "## 口径",
  "",
  "- 缺失率 = 缺失小时数 / 应有小时数，应有小时数 = 天数 × 24。",
  "- 受灾日 = 该集合内存在缺失小时的日期；受灾日占比 = 受灾日 / 天数。",
  "- `day_random` 每月按天随机抽取两成进测试集，种子见 `code/R/constants.R`。",
  "- `dom24` 每月前 24 天训练、其余测试，作为原方案对照。",
  "",
  "## 结果",
  "",
  "| 方法 | 集合 | 天数 | 应有小时 | 实际小时 | 缺失小时 | 缺失率 | 受灾日 | 受灾日占比 |",
  "| --- | --- | --- | --- | --- | --- | --- | --- | --- |",
  fmt_row(res),
  "",
  "## 缺失率差距",
  "",
  vapply(SPLIT_METHODS, ratio_text, character(1)),
  "",
  "`day_random` 两边的缺失率接近，`dom24` 的测试集明显偏高，划分诊断以 `day_random` 为主，`dom24` 仅作对照。",
  ""
)

dir.create("docs", showWarnings = FALSE)
writeLines(lines, "docs/split-diagnostic.md", useBytes = TRUE)
cat("已写入 outputs/split_diagnostic.csv 与 docs/split-diagnostic.md\n")

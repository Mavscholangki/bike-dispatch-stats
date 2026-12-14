# 生成日期类型与天气的双因素方差分析结果与结论。
# 运行：Rscript code/scripts/14_anova.R

source("code/R/anova_date_weather.R")

path <- file.path("data", "processed", "hour_clean.rds")
if (!file.exists(path)) {
  stop("缺少 ", path, "，请先运行 Rscript code/scripts/02_clean.R", call. = FALSE)
}

d <- readRDS(path)
d$weathersit <- factor(d$weathersit)
res <- anova_date_weather(d)

dir.create("outputs", showWarnings = FALSE)
utils::write.csv(res, file.path("outputs", "anova.csv"), row.names = FALSE)

fmt_p <- function(p) ifelse(is.na(p), "", format.pval(p, digits = 3, eps = 1e-16))
p_phrase <- function(p) {
  s <- fmt_p(p)
  if (grepl("^<", s)) paste0("p < ", sub("^<\\s*", "", s)) else paste("p =", s)
}
fmt_row <- function(tab) {
  with(tab, sprintf(
    "| %s | %d | %.1f | %.1f | %s | %s | %s |",
    term, df, sumsq, meansq,
    ifelse(is.na(F), "", sprintf("%.2f", F)),
    fmt_p(p_value),
    ifelse(is.na(partial_eta_sq), "", sprintf("%.3f", partial_eta_sq))
  ))
}

main <- res[res$response == "log1p(cnt)", ]
raw <- res[res$response == "cnt", ]
p_of <- function(tab, term) tab$p_value[tab$term == term]
sig <- function(tab, term) {
  p <- p_of(tab, term)
  !is.na(p) && p < 0.05
}
same <- all(vapply(
  c("date_type", "weathersit", "date_type:weathersit"),
  function(term) sig(main, term) == sig(raw, term),
  logical(1)
))

interaction_text <- if (sig(main, "date_type:weathersit")) {
  "交互项显著，天气对租借量的影响随日期类型不同，日期类型不宜压缩成工作日与周末的二分。"
} else {
  "交互项不显著，天气与日期类型可以按可加效应处理。"
}
date_type_text <- if (sig(main, "date_type")) {
  "日期类型主效应显著，支持保留四类日期；但主效应主要由节假日组驱动，工作日与周末的平均租借量差异很小，二者的区分依据是小时曲线形状（见 A-10），不是平均水平。"
} else {
  "日期类型主效应不显著，按平均租借量细分日期类型的依据不足；若仍需区分，应依据小时曲线形状而不是平均水平。"
}

lines <- c(
  "# 日期类型与天气的方差分析",
  "",
  sprintf("清洗后 %d 小时观测。", nrow(d)),
  "",
  "由 `Rscript code/scripts/14_anova.R` 生成，请勿手工修改。",
  "",
  "## 方法",
  "",
  "- 响应变量：主分析取 `log1p(cnt)`，计数右偏，取对数后残差更接近正态；`cnt` 原始尺度作对照。",
  "- 因子：`date_type`（四类日期）与 `weathersit`（三级天气）。",
  "- 按 `date_type` → `weathersit` → 交互项 的顺序做 Type I 平方和；交互项最后进入，检验与顺序无关。",
  "- 非平衡设计下两个主效应的平方和依赖进入顺序，结论以交互项与分组边际均值为准。",
  "- 方差分析比较各组平均水平，不检验小时曲线形状；工作日与周末的形状差异见 A-10 的探索性图表。",
  "",
  "## log1p(cnt)",
  "",
  "| 项 | 自由度 | 平方和 | 均方 | F | p | 偏 eta 方 |",
  "| --- | --- | --- | --- | --- | --- | --- |",
  fmt_row(main),
  "",
  "## cnt（对照）",
  "",
  "| 项 | 自由度 | 平方和 | 均方 | F | p | 偏 eta 方 |",
  "| --- | --- | --- | --- | --- | --- | --- |",
  fmt_row(raw),
  "",
  "## 结论",
  "",
  sprintf(
    "`date_type` 的 %s，`weathersit` 的 %s，交互项的 %s。",
    p_phrase(p_of(main, "date_type")),
    p_phrase(p_of(main, "weathersit")),
    p_phrase(p_of(main, "date_type:weathersit"))
  ),
  "",
  interaction_text,
  date_type_text,
  sprintf("原始 `cnt` 尺度与 `log1p(cnt)` 的显著性结论%s。", if (same) "一致" else "不一致"),
  sprintf(
    "偏 eta 方最大为 %.3f，显著性主要来自 %d 条观测的样本量，实际差异应结合分组均值判断。",
    max(main$partial_eta_sq, na.rm = TRUE), nrow(d)
  ),
  "",
  "交互项显著时，主效应不宜单独解释，应结合分组边际均值。",
  ""
)

dir.create("docs", showWarnings = FALSE)
writeLines(lines, "docs/anova.md", useBytes = TRUE)
cat("已写入 outputs/anova.csv 与 docs/anova.md\n")

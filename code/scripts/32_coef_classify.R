#!/usr/bin/env Rscript
# 输出逻辑回归预警模型的系数、优势比与参照水平文档。
# 运行：Rscript code/scripts/32_coef_classify.R

source("code/R/constants.R")
source("code/R/contract.R")
source("code/R/make_split.R")
source("code/R/make_label.R")
source("code/R/outputs.R")
source("code/R/features_classify.R")
source("code/R/classify_eval.R")
source("code/R/fit_lr.R")
source("code/R/coef_classify.R")

clean_path <- file.path("data", "processed", "hour_clean.rds")
if (!file.exists(clean_path)) {
  stop("缺少 ", clean_path, "，请先运行 Rscript code/scripts/02_clean.R", call. = FALSE)
}

d <- readRDS(clean_path)
assert_hour_clean(d)

sp <- make_split(d$dteday, method = SPLIT_METHOD, seed = SPLIT_SEED)
assert_split(sp, unique(d$dteday))
row_split <- match_classify_split(d, sp)
lbl <- make_label(d$cnt, row_split, quantile = HIGH_LOAD_QUANTILE)

is_train <- row_split == "train"
model <- fit_lr(d[is_train, , drop = FALSE], lbl$label[is_train])

# 剥壳后的入库模型缺少 residuals/y 字段，这里用同一训练集重拟合以计算标准误，
# 并核对点估计系数与 models/classify_lr.rds 完全一致。
saved_path <- file.path("models", "classify_lr.rds")
if (file.exists(saved_path)) {
  saved <- load_model(saved_path)
  diff_coef <- max(abs(stats::coef(model) - stats::coef(saved)))
  if (!is.finite(diff_coef) || diff_coef > 1e-10) {
    stop("重拟合系数与入库模型不一致，最大差值：", diff_coef, call. = FALSE)
  }
}

coef_df <- extract_classify_coef(model)
out_csv <- file.path("outputs", "coef_classify.csv")
write_csv_lf(coef_df, out_csv)

refs <- classify_ref_levels()
ref_rows <- sprintf("| `%s`（%s） | `%s` | %s |", refs$variable, refs$label, refs$reference, refs$reason)

explanations <- vapply(seq_len(nrow(coef_df)), function(i) {
  explain_classify_term(
    coef_df$term[i],
    coef_df$estimate[i],
    coef_df$odds_ratio[i],
    coef_df$p_value[i]
  )
}, character(1))

fmt_p <- function(p) ifelse(p < 0.001, "<0.001", formatC(p, format = "f", digits = 4))
coef_rows <- sprintf(
  "| `%s` | %.4f | %.4f | %.4f | %s | %s |",
  coef_df$term, coef_df$estimate, coef_df$std_error, coef_df$odds_ratio,
  fmt_p(coef_df$p_value), explanations
)

doc_lines <- c(
  "# 分类模型系数、优势比与参照水平",
  "",
  "由 `Rscript code/scripts/32_coef_classify.R` 生成，请勿手工修改。",
  "",
  "## 类别变量参照水平",
  "",
  "| 变量 | 参照水平 | 选取依据 |",
  "| --- | --- | --- |",
  ref_rows,
  "",
  "## 逻辑回归系数与优势比（OR）",
  "",
  sprintf("- 训练集共 %d 小时，高负荷阈值 %.0f 辆/小时（`SPLIT_METHOD = \"%s\"`，`SPLIT_SEED = %d`）。",
          sum(is_train), lbl$threshold, SPLIT_METHOD, SPLIT_SEED),
  "- 优势比 `odds_ratio = exp(estimate)`：数值大于 1 表示高负荷发生优势上升，小于 1 表示下降。",
  "- 完整表同步写入 `outputs/coef_classify.csv`（列：`term, estimate, std_error, odds_ratio, p_value`）。",
  "",
  "| 项 (`term`) | 系数 (`estimate`) | 标准误 (`std_error`) | 优势比 (`odds_ratio`) | p 值 | 解读 |",
  "| --- | ---: | ---: | ---: | ---: | --- |",
  coef_rows
)

dir.create("docs", showWarnings = FALSE)
bin_con <- file(file.path("docs", "classify-coef.md"), open = "wb")
writeBin(charToRaw(enc2utf8(paste0(paste(doc_lines, collapse = "\n"), "\n"))), bin_con)
close(bin_con)

cat(sprintf("已输出 %d 条逻辑回归系数至 %s 与 docs/classify-coef.md\n", nrow(coef_df), out_csv))

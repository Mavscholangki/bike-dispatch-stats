#!/usr/bin/env Rscript
# 按依赖顺序重跑全部脚本，生成派生数据与产物。
# 用法：Rscript code/scripts/33_run_all.R

root <- normalizePath(".", winslash = "/", mustWork = FALSE)
while (!file.exists(file.path(root, "data", "raw", "hour.csv"))) {
  parent <- dirname(root)
  if (identical(parent, root)) stop("找不到仓库根目录", call. = FALSE)
  root <- parent
}
setwd(root)

scripts <- c(
  "00_make_fixture.R",
  "01_missing_hours.R",
  "02_clean.R",
  "03_eda.R",
  "10_date_types.R",
  "11_split.R",
  "12_collinearity.R",
  "13_make_label.R",
  "14_anova.R",
  "15_split_diagnostic.R",
  "16_outliers.R",
  "17_fit_registered.R",
  "18_fit_casual.R",
  "19_service_level.R",
  "20_allocation.R",
  "21_elasticity.R",
  "22_poisson.R",
  "23_model_selection.R",
  "24_coef_regress.R",
  "25_strategy_compare.R",
  "26_residual_diagnostics.R",
  "27_tradeoff.R",
  "28_seed_robustness.R",
  "29_fit_lr.R",
  "30_fit_nb.R",
  "31_fit_bn.R",
  "32_coef_classify.R",
  "04_roc.R"
)

rscript <- file.path(R.home("bin"), if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript")

for (s in scripts) {
  path <- file.path("code", "scripts", s)
  if (!file.exists(path)) stop("找不到脚本：", path, call. = FALSE)
  cat(sprintf("==> %s\n", s))
  status <- system2(rscript, shQuote(path))
  if (!identical(as.integer(status), 0L)) {
    stop(sprintf("脚本失败：%s（退出码 %s）", s, as.character(status)), call. = FALSE)
  }
}

cat("09_process_stats.R 需要访问 GitHub API，默认跳过；需要时单独运行。\n")
cat(sprintf("全部脚本完成，共 %d 个。\n", length(scripts)))

#!/usr/bin/env Rscript
# 一键启动：检查依赖 -> 缺产物时重跑管线 -> 启动 Shiny 系统。
# 用法：Windows 双击根目录 start.bat；或 Rscript code/env/launch.R [--no-browser]

args <- commandArgs(trailingOnly = TRUE)
launch_browser <- !("--no-browser" %in% args) &&
  !identical(tolower(Sys.getenv("SHINY_LAUNCH_BROWSER")), "false")

file_arg <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
script_path <- if (length(file_arg)) sub("^--file=", "", file_arg[1]) else "code/env/launch.R"
env_dir <- dirname(normalizePath(script_path))
root <- normalizePath(file.path(env_dir, "..", ".."))
setwd(root)

source(file.path(env_dir, "requirements.R"))

rscript <- file.path(
  R.home("bin"),
  if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript"
)

if (utils::compareVersion(as.character(getRversion()), R_MIN_VERSION) < 0) {
  stop("R 版本 ", getRversion(), " 低于最低要求 ", R_MIN_VERSION, "，请先升级 R。", call. = FALSE)
}

pkg_ok <- vapply(names(REQUIRED_PACKAGES), function(pkg) {
  if (!requireNamespace(pkg, quietly = TRUE)) return(FALSE)
  utils::compareVersion(
    as.character(utils::packageVersion(pkg)), REQUIRED_PACKAGES[[pkg]]
  ) >= 0
}, logical(1))

if (any(!pkg_ok)) {
  cat("缺少依赖：", paste(names(REQUIRED_PACKAGES)[!pkg_ok], collapse = ", "), "\n")
  cat("正在运行 code/env/setup.R 安装（需要联网）...\n")
  status <- system2(rscript, file.path("code", "env", "setup.R"))
  if (!identical(as.integer(status), 0L)) {
    stop("依赖安装失败。请手动运行 Rscript code/env/setup.R 查看原因。", call. = FALSE)
  }
}

needed <- c(
  file.path("data", "processed", "hour_clean.rds"),
  file.path("models", "classify_lr.rds"),
  file.path("models", "classify_bn.rds"),
  file.path("models", "regress_registered.rds"),
  file.path("models", "regress_casual.rds"),
  file.path("outputs", "anova.csv"),
  file.path("outputs", "outliers.csv"),
  file.path("outputs", "label_threshold.csv"),
  file.path("outputs", "classify_metrics.csv"),
  file.path("outputs", "coef_classify.csv"),
  file.path("outputs", "metrics.csv"),
  file.path("outputs", "strategy.csv"),
  file.path("outputs", "strategy_test.csv"),
  file.path("outputs", "tradeoff_recommended.csv"),
  file.path("outputs", "residual_summary.csv"),
  file.path("outputs", "model_selection.csv"),
  file.path("outputs", "seed_robustness.csv")
)

if (any(!file.exists(needed))) {
  cat("派生数据或产物不完整，先运行 code/scripts/33_run_all.R（约 1 分钟）...\n")
  status <- system2(rscript, file.path("code", "scripts", "33_run_all.R"))
  if (!identical(as.integer(status), 0L)) {
    stop("管线运行失败，请查看上面的提示。", call. = FALSE)
  }
}

cat("启动系统...\n")
shiny::runApp("code/app", launch.browser = launch_browser)

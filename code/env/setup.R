#!/usr/bin/env Rscript
# 安装缺失依赖。加 --dry-run 只报告不安装。
# 用法：Rscript code/env/setup.R [--dry-run]

args <- commandArgs(trailingOnly = TRUE)
dry_run <- "--dry-run" %in% args

file_arg <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
script_path <- if (length(file_arg)) sub("^--file=", "", file_arg[1]) else "code/env/setup.R"
env_dir <- dirname(normalizePath(script_path))
source(file.path(env_dir, "requirements.R"))

if (utils::compareVersion(as.character(getRversion()), R_MIN_VERSION) < 0) {
  stop("R 版本 ", getRversion(), " 低于最低要求 ", R_MIN_VERSION,
       "，请先升级 R 再运行本脚本。", call. = FALSE)
}

needs_install <- character()
for (pkg in names(REQUIRED_PACKAGES)) {
  want <- REQUIRED_PACKAGES[[pkg]]
  if (!requireNamespace(pkg, quietly = TRUE)) {
    needs_install <- c(needs_install, pkg)
  } else if (utils::compareVersion(as.character(utils::packageVersion(pkg)), want) < 0) {
    needs_install <- c(needs_install, pkg)
  }
}

if (length(needs_install) == 0) {
  cat("依赖已齐全，无需安装。\n")
  quit(save = "no", status = 0)
}

cat("需要安装：", paste(needs_install, collapse = ", "), "\n")
if (dry_run) {
  cat("--dry-run：不执行安装。\n")
  quit(save = "no", status = 0)
}

repos <- getOption("repos")
if (is.null(repos) || identical(unname(repos["CRAN"]), "@CRAN@")) {
  repos <- c(CRAN = "https://cloud.r-project.org")
}

utils::install.packages(needs_install, repos = repos)

still_missing <- needs_install[
  !vapply(needs_install, requireNamespace, logical(1), quietly = TRUE)
]
if (length(still_missing) > 0) {
  cat("\n以下包安装后仍不可用：", paste(still_missing, collapse = ", "), "\n")
  cat("请检查网络或 CRAN 镜像设置。\n")
  quit(save = "no", status = 1)
}

cat("\n安装完成，执行 Rscript code/env/check.R 复核。\n")

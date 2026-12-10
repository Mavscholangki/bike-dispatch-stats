#!/usr/bin/env Rscript
# 只读环境自检：报告 R 版本与依赖状态，不安装任何东西。
# 用法：Rscript code/env/check.R

file_arg <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
script_path <- if (length(file_arg)) sub("^--file=", "", file_arg[1]) else "code/env/check.R"
env_dir <- dirname(normalizePath(script_path))
source(file.path(env_dir, "requirements.R"))

failures <- character()

cat("R 版本:", as.character(getRversion()), "（最低要求", R_MIN_VERSION, "）\n")
if (utils::compareVersion(as.character(getRversion()), R_MIN_VERSION) < 0) {
  failures <- c(failures, sprintf("R %s 低于最低要求 %s", getRversion(), R_MIN_VERSION))
}

cat("\n依赖包：\n")
for (pkg in names(REQUIRED_PACKAGES)) {
  want <- REQUIRED_PACKAGES[[pkg]]
  if (!requireNamespace(pkg, quietly = TRUE)) {
    cat(sprintf("  缺失    %-10s 需要 >= %s\n", pkg, want))
    failures <- c(failures, sprintf("%s 未安装", pkg))
    next
  }
  have <- as.character(utils::packageVersion(pkg))
  ok <- utils::compareVersion(have, want) >= 0
  cat(sprintf("  %-6s  %-10s %-10s 需要 >= %s\n",
              if (ok) "OK" else "过低", pkg, have, want))
  if (!ok) {
    failures <- c(failures, sprintf("%s 版本 %s 低于 %s", pkg, have, want))
  }
}

cat("\n")
if (length(failures) == 0) {
  cat("环境检查通过。\n")
  quit(save = "no", status = 0)
}

cat("环境检查未通过：\n")
for (f in failures) cat("  -", f, "\n")
cat("\n执行 Rscript code/env/setup.R 安装缺失项。\n")
quit(save = "no", status = 1)

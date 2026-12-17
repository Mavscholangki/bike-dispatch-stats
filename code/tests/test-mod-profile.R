# 数据画像页的静态断言。
# 本机未安装 shiny 时跳过 UI 断言；语法解析与「不访问外网」检查始终执行。

profile_module_path <- function() {
  file.path(testthat::test_path(), "..", "app", "R", "mod_profile.R")
}

test_that("画像模块文件存在且语法可解析", {
  path <- profile_module_path()
  expect_true(file.exists(path))
  expect_silent(parse(path))
})

test_that("画像页不访问外网", {
  path <- profile_module_path()
  lines <- readLines(path, warn = FALSE, encoding = "UTF-8")
  code <- lines[!grepl("^\\s*#", lines)]
  text <- paste(code, collapse = "\n")
  expect_false(grepl("download\\.file|httr::|curl::|https?://", text))
})

test_that("画像模块导出约定函数与六个区块", {
  if (!requireNamespace("shiny", quietly = TRUE)) {
    testthat::skip("shiny 未安装")
  }
  library(shiny)

  source(profile_module_path(), local = FALSE)

  expect_true(is.function(mod_profile_ui))
  expect_true(is.function(mod_profile_server))

  ui <- mod_profile_ui("profile")
  html <- paste(as.character(ui), collapse = " ")
  for (block in c("缺失分布", "清洗前后对比", "探索性图表", "共线诊断", "方差分析", "异常值清单")) {
    expect_match(html, block)
  }
})

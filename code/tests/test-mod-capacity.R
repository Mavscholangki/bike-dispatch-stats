# 运力分析页的静态断言。
# 本机未安装 shiny，无法起真实 app；安装 shiny 时验证模块导出与两个标签页，
# 未安装时用 skip() 优雅跳过。语法解析与「不访问外网」检查始终执行。

capacity_module_path <- function() {
  file.path(testthat::test_path(), "..", "app", "R", "mod_capacity.R")
}

test_that("运力分析模块文件存在且语法可解析", {
  path <- capacity_module_path()
  expect_true(file.exists(path))
  expect_silent(parse(path))
})

test_that("运力分析页不访问外网", {
  path <- capacity_module_path()
  lines <- readLines(path, warn = FALSE, encoding = "UTF-8")
  code <- lines[!grepl("^\\s*#", lines)]
  text <- paste(code, collapse = "\n")
  expect_false(grepl("download\\.file|httr::|curl::|https?://", text))
})

test_that("运力分析模块导出约定函数与两个标签页", {
  if (!requireNamespace("shiny", quietly = TRUE)) {
    testthat::skip("shiny 未安装")
  }
  library(shiny)

  source(capacity_module_path(), local = FALSE)

  expect_true(is.function(mod_capacity_ui))
  expect_true(is.function(mod_capacity_server))

  ui <- mod_capacity_ui("capacity")
  html <- paste(as.character(ui), collapse = " ")
  expect_match(html, "运力分析")
  expect_match(html, "运力测算")
  expect_match(html, "系数解读")
})

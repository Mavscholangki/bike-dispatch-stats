# 决策台模块的静态断言。
# 本机未安装 shiny 时跳过 UI 断言；语法解析与「不访问外网」检查始终执行。

decision_module_path <- function() {
  file.path(testthat::test_path(), "..", "app", "R", "mod_decision.R")
}

test_that("决策台模块文件存在且语法可解析", {
  path <- decision_module_path()
  expect_true(file.exists(path))
  expect_silent(parse(path))
})

test_that("决策台不访问外网", {
  path <- decision_module_path()
  lines <- readLines(path, warn = FALSE, encoding = "UTF-8")
  code <- lines[!grepl("^\\s*#", lines)]
  text <- paste(code, collapse = "\n")
  expect_false(grepl("download\\.file|httr::|curl::|https?://", text))
})

test_that("决策台导出约定函数与主要区块", {
  if (!requireNamespace("shiny", quietly = TRUE)) {
    testthat::skip("shiny 未安装")
  }
  library(shiny)

  source(decision_module_path(), local = FALSE)

  expect_true(is.function(mod_decision_ui))
  expect_true(is.function(mod_decision_server))

  ui <- mod_decision_ui("decision")
  html <- paste(as.character(ui), collapse = " ")
  expect_match(html, "决策台")
  expect_match(html, "日期类型")
  expect_match(html, "保障率")
  expect_match(html, "高级设定")
})

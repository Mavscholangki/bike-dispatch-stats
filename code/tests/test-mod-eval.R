# 策略评估页的静态断言 + 产物齐全时的服务端冒烟测试。
# outputs/ 产物不入库，CI 上没有产物时跳过服务端部分，
# 语法解析与「不访问外网」检查始终执行。

eval_module_path <- function() {
  file.path(testthat::test_path(), "..", "app", "R", "mod_eval.R")
}

test_that("策略评估模块文件存在且语法可解析", {
  path <- eval_module_path()
  expect_true(file.exists(path))
  expect_silent(parse(path))
})

test_that("策略评估页不访问外网", {
  path <- eval_module_path()
  lines <- readLines(path, warn = FALSE, encoding = "UTF-8")
  code <- lines[!grepl("^\\s*#", lines)]
  text <- paste(code, collapse = "\n")
  expect_false(grepl("download\\.file|httr::|curl::|https?://", text))
})

test_that("策略评估模块导出约定函数与五个标签页", {
  if (!requireNamespace("shiny", quietly = TRUE)) {
    testthat::skip("shiny 未安装")
  }
  library(shiny)

  source(eval_module_path(), local = FALSE)

  expect_true(is.function(mod_eval_ui))
  expect_true(is.function(mod_eval_server))

  ui <- mod_eval_ui("eval")
  html <- paste(as.character(ui), collapse = " ")
  expect_match(html, "策略评估")
  expect_match(html, "三策略对比")
  expect_match(html, "保障率权衡")
  expect_match(html, "残差诊断")
  expect_match(html, "优化记录")
  expect_match(html, "划分稳健性")
})

test_that("产物齐全时评估页服务端各表可渲染", {
  if (!requireNamespace("shiny", quietly = TRUE)) {
    testthat::skip("shiny 未安装")
  }
  if (!file.exists(file.path(testthat::test_path(), "..", "..", "outputs", "strategy.csv"))) {
    testthat::skip("outputs/ 产物未生成，跳过服务端冒烟")
  }
  library(shiny)

  source(eval_module_path(), local = FALSE)

  testServer(mod_eval_server, args = list(ctx = reactiveValues()), {
    # testServer 的 flush 会触发 renderImage 代理的 deleteFile 警告，
    # 属测试环境噪音（模块本身已带 deleteFile = FALSE），只断言内容。
    suppressWarnings({
      expect_match(as.character(output$strategy_table), "回归动态上界")
      expect_match(as.character(output$strategy_table), "全年固定分位")
      expect_match(as.character(output$strategy_note), "达标率最高")
      expect_match(as.character(output$paired_table), "Wilcoxon")
      expect_match(as.character(output$recommended_table), "推荐保障率")
      expect_match(as.character(output$recommended_note), "推荐规则")
      expect_match(as.character(output$residual_summary_table), "注册用户")
      expect_match(as.character(output$model_selection_table), "采纳")
      expect_match(as.character(output$seed_table), "RMSE")
      expect_match(as.character(output$seed_note), "种子 42")
    })
  })
})

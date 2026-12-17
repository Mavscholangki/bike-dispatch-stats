# 预警分析页的静态断言与产物齐全时的服务端冒烟测试。
# outputs/ 产物不入库，CI 上没有产物时跳过服务端部分，
# 语法解析与「不访问外网」检查始终执行。

alert_module_path <- function() {
  file.path(testthat::test_path(), "..", "app", "R", "mod_alert.R")
}

test_that("预警分析模块文件存在且语法可解析", {
  path <- alert_module_path()
  expect_true(file.exists(path))
  expect_silent(parse(path))
})

test_that("预警分析页不访问外网", {
  path <- alert_module_path()
  lines <- readLines(path, warn = FALSE, encoding = "UTF-8")
  code <- lines[!grepl("^\\s*#", lines)]
  text <- paste(code, collapse = "\n")
  expect_false(grepl("download\\.file|httr::|curl::|https?://", text))
})

test_that("预警分析模块导出约定函数与四个区块标签页", {
  if (!requireNamespace("shiny", quietly = TRUE)) {
    testthat::skip("shiny 未安装")
  }
  library(shiny)

  source(alert_module_path(), local = FALSE)

  expect_true(is.function(mod_alert_ui))
  expect_true(is.function(mod_alert_server))

  ui <- mod_alert_ui("alert")
  html <- paste(as.character(ui), collapse = " ")
  expect_match(html, "预警分析")
  expect_match(html, "标签分布")
  expect_match(html, "三模型 ROC")
  expect_match(html, "情景条件概率查询")
  expect_match(html, "逻辑回归系数与优势比")
})

test_that("数据产物缺失时 alert_need_file 抛出 validate 提示而不是直接崩溃", {
  if (!requireNamespace("shiny", quietly = TRUE)) {
    testthat::skip("shiny 未安装")
  }
  library(shiny)
  source(alert_module_path(), local = FALSE)

  missing_path <- file.path(tempdir(), "definitely_missing_classify_file.csv")
  expect_error(
    alert_need_file(missing_path, "请运行对应脚本。"),
    class = "shiny.silent.error"
  )
})

test_that("产物齐全时预警分析页服务端各表与情景查询可响应", {
  if (!requireNamespace("shiny", quietly = TRUE)) {
    testthat::skip("shiny 未安装")
  }
  root <- file.path(testthat::test_path(), "..", "..")
  req_files <- c(
    file.path(root, "outputs", "label_threshold.csv"),
    file.path(root, "outputs", "classify_metrics.csv"),
    file.path(root, "outputs", "coef_classify.csv"),
    file.path(root, "data", "processed", "hour_clean.rds"),
    file.path(root, "models", "classify_bn.rds")
  )
  if (!all(file.exists(req_files))) {
    testthat::skip("outputs/ 或 data/processed/ 产物未生成，跳过服务端冒烟")
  }
  library(shiny)
  source(alert_module_path(), local = FALSE)

  testServer(mod_alert_server, args = list(ctx = reactiveValues()), {
    session$setInputs(
      sc_date_type = "普通工作日",
      sc_time_slot = "早高峰",
      sc_weather = "晴",
      sc_season = ""
    )
    suppressWarnings({
      expect_match(as.character(output$label_summary), "高负荷阈值")
      expect_match(as.character(output$label_summary_table), "训练集")
      expect_match(as.character(output$roc_metrics_table), "逻辑回归")
      expect_match(as.character(output$roc_note), "AUC 最高")
      expect_match(as.character(output$scenario_result_table), "%")
      expect_match(as.character(output$scenario_explanation), "高负荷条件概率")
      expect_match(as.character(output$ref_levels_table), "普通工作日")
      expect_match(as.character(output$coef_table), "部分放假日")
      expect_match(as.character(output$coef_table), "非工作日早高峰")
    })

    p_sun <- scenario_res()$prob
    session$setInputs(sc_weather = "雨雪")
    p_rain <- scenario_res()$prob
    expect_lt(p_rain, p_sun)
  })
})

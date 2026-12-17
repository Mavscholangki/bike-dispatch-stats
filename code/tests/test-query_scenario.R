# query_scenario 的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "constants.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "make_label.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "outputs.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "features_classify.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "fit_bn.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "query_scenario.R"), local = FALSE)
source(file.path(testthat::test_path(), "helper-demand-data.R"), local = FALSE)

get_test_bn <- function() {
  bn_path <- file.path(testthat::test_path(), "..", "..", "models", "classify_bn.rds")
  if (file.exists(bn_path)) {
    return(load_model(bn_path))
  }
  parts <- model_train_test()
  all_d <- rbind(parts$train, parts$test)
  row_split <- c(rep("train", nrow(parts$train)), rep("test", nrow(parts$test)))
  lbl <- make_label(all_d$cnt, row_split, quantile = HIGH_LOAD_QUANTILE)
  fit_bn(parts$train, lbl$label[seq_len(nrow(parts$train))], iss = 10)
}

test_that("两组不同证据返回不同条件概率并能说明差异来源", {
  fit <- get_test_bn()

  s_sun <- query_scenario(fit, date_type = "普通工作日", time_slot = "早高峰", weather = "晴")
  s_rain <- query_scenario(fit, date_type = "普通工作日", time_slot = "早高峰", weather = "雨雪")
  s_wknd <- query_scenario(fit, date_type = "周末", time_slot = "早高峰", weather = "晴")

  expect_true(s_sun$prob > s_rain$prob)
  expect_true(s_sun$prob > s_wknd$prob)
  expect_match(s_sun$explanation, "高负荷条件概率为")

  cmp_weather <- compare_scenarios(
    fit,
    list(date_type = "普通工作日", time_slot = "早高峰", weather = "晴"),
    list(date_type = "普通工作日", time_slot = "早高峰", weather = "雨雪")
  )
  expect_lt(cmp_weather$diff, 0)
  expect_equal(cmp_weather$changed_factors, "weather_f")
  expect_match(cmp_weather$explanation, "天气等级")

  cmp_both <- compare_scenarios(
    fit,
    list(date_type = "普通工作日", time_slot = "早高峰", weather = "晴"),
    list(date_type = "周末", time_slot = "晚高峰", weather = "雨雪")
  )
  expect_true(all(c("date_type", "time_slot", "weather_f") %in% cmp_both$changed_factors))
  expect_match(cmp_both$explanation, "差异来源")
})

test_that("未在训练集中出现过的稀有证据组合也能返回有效概率而非 NaN", {
  parts <- model_train_test()
  train <- parts$train
  # 刻意剔除「部分放假日 + 深夜 + 雨雪」组合以验证未见组合查询
  keep <- !(as.character(train$date_type) == "部分放假日" &
              as.character(make_time_slot(train$hr)) == "深夜" &
              train$weathersit == 3L)
  train_sub <- train[keep, , drop = FALSE]

  all_d <- rbind(train_sub, parts$test)
  row_split <- c(rep("train", nrow(train_sub)), rep("test", nrow(parts$test)))
  lbl <- make_label(all_d$cnt, row_split, quantile = HIGH_LOAD_QUANTILE)
  fit <- fit_bn(train_sub, lbl$label[seq_len(nrow(train_sub))], iss = 10)

  unseen <- query_scenario(fit, date_type = "部分放假日", time_slot = "深夜", weather = "雨雪")
  expect_true(is.finite(unseen$prob))
  expect_gte(unseen$prob, 0)
  expect_lte(unseen$prob, 1)
  expect_false(is.nan(unseen$prob))
  expect_lt(unseen$prob, 0.5)
})

test_that("数字代码与 NULL 条件可正常处理，非法证据报错", {
  fit <- get_test_bn()
  q_num <- query_scenario(fit, weather = 1L, season = 3L)
  q_str <- query_scenario(fit, weather = "晴", season = "夏")
  expect_equal(q_num$prob, q_str$prob)

  expect_error(query_scenario(fit, date_type = "火星假日"), "date_type")
  expect_error(query_scenario(fit, time_slot = "凌晨"), "time_slot")
  expect_error(query_scenario(fit, weather = "龙卷风"), "weather")
  expect_error(query_scenario(fit, season = "梅雨"), "season")
})

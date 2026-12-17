# scenario 的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "constants.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "contract.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "restore_units.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "merge_weather.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "classify_date.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "clean.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "make_split.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "outputs.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "features_classify.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "fit_lr.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "fit_demand.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "upper_to_service.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "allocation.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "scenario.R"), local = FALSE)

raw <- read.csv(
  file.path(testthat::test_path(), "..", "..", "data", "raw", "hour.csv"),
  stringsAsFactors = FALSE
)
clean <- clean_hour(raw)
models <- list(
  lr = load_model(file.path(testthat::test_path(), "..", "..", "models", "classify_lr.rds")),
  registered = load_model(file.path(testthat::test_path(), "..", "..", "models", "regress_registered.rds")),
  casual = load_model(file.path(testthat::test_path(), "..", "..", "models", "regress_casual.rds"))
)

sp <- make_split(clean$dteday, method = SPLIT_METHOD, seed = SPLIT_SEED)
row_split <- sp$split[match(clean$dteday, sp$dteday)]
train <- clean[row_split == "train", ]
residuals <- demand_residuals(
  train$registered, train$casual,
  predict_demand(models$registered, train)$pred,
  predict_demand(models$casual, train)$pred
)

test_that("默认情景返回完整答案", {
  out <- predict_scenario(list(), models, residuals)

  expect_true(out$alert_prob >= 0 && out$alert_prob <= 1)
  expect_true(out$bikes >= 0)
  expect_true(out$mean_shortage >= 0 && out$mean_surplus >= 0)
  expect_equal(out$registered_share + out$casual_share, 1)
})

test_that("未传入的字段用默认值补齐", {
  out <- predict_scenario(list(), models, residuals)
  expect_equal(out$scenario$mnth, 6L)
  expect_equal(out$scenario$season, 3L)
  expect_equal(out$scenario$yr, 1L)
})

test_that("改变时段会改变预警概率", {
  a <- predict_scenario(list(hr = 8L), models, residuals)
  b <- predict_scenario(list(hr = 3L), models, residuals)
  expect_false(isTRUE(all.equal(a$alert_prob, b$alert_prob)))
})

test_that("改变温度会改变备车数", {
  a <- predict_scenario(list(temp_c = 5), models, residuals)
  b <- predict_scenario(list(temp_c = 30), models, residuals)
  expect_false(isTRUE(all.equal(a$bikes, b$bikes)))
})

test_that("提高保障率会提高备车数", {
  a <- predict_scenario(list(service_level = 0.8), models, residuals)
  b <- predict_scenario(list(service_level = 0.95), models, residuals)
  expect_gt(b$bikes, a$bikes)
})

test_that("缺少模型时报错", {
  expect_error(
    predict_scenario(list(), models[c("lr", "registered")], residuals),
    "缺少模型"
  )
})

test_that("非法输入报错", {
  expect_error(predict_scenario(list(date_type = "未知"), models, residuals), "date_type")
  expect_error(predict_scenario(list(service_level = 1), models, residuals), "service_level")
  expect_error(predict_scenario(list(foo = 1), models, residuals), "未知的情景字段")
})

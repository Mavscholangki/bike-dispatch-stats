# 保障率换算备车数与短缺冗余的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "eval_metrics.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "upper_to_service.R"), local = FALSE)

test_that("总预测是两个模型点预测之和", {
  expect_equal(total_prediction(c(1, 2), c(3, 4)), c(4, 6))
  expect_error(total_prediction(c(1, 2), 3), "长度不一致")
  expect_error(total_prediction(-1, 2), "不能为负")
  expect_error(total_prediction(NA_real_, 2), "缺失")
})

test_that("总需求残差先把实际值与预测值相加再取差", {
  actual_registered <- c(10, 20)
  actual_casual <- c(2, 4)
  pred_registered <- c(8, 25)
  pred_casual <- c(1, 2)

  expect_equal(
    demand_residuals(actual_registered, actual_casual, pred_registered, pred_casual),
    (actual_registered + actual_casual) - (pred_registered + pred_casual)
  )
  expect_error(
    demand_residuals(c(1, 2), 3, c(1, 2), c(1, 2)),
    "长度不一致"
  )
})

test_that("单个保障率的结果可以手算", {
  total_pred <- 10
  residuals <- c(-5, 0, 5, 10)
  # 0.5 分位数 = 2.5，备车数 = 12.5
  # 需求场景 = 5, 10, 15, 20，短缺 = 0, 0, 2.5, 7.5，冗余 = 7.5, 2.5, 0, 0
  r <- service_level_row(total_pred, residuals, 0.5)

  expect_equal(r$service_level, 0.5)
  expect_equal(r$bikes, 12.5)
  expect_equal(r$mean_shortage, 2.5)
  expect_equal(r$mean_surplus, 2.5)
})

test_that("保障率升高时备车数不减、短缺不增、冗余不减", {
  total_pred <- c(0, 5, 20, 50)
  residuals <- c(-15, -8, -3, 0, 2, 5, 10, 20)
  levels <- seq(0.05, 0.95, by = 0.05)

  tab <- service_level_table(total_pred, residuals, levels)

  expect_equal(nrow(tab), length(levels))
  expect_true(all(diff(tab$bikes) >= -1e-12))
  expect_true(all(diff(tab$mean_shortage) <= 1e-12))
  expect_true(all(diff(tab$mean_surplus) >= -1e-12))
})

test_that("备车数截断到 0，需求场景也不为负", {
  # 总预测很低、残差为负时，备车数取 0 而不是负数。
  r <- service_level_row(1, c(-10, -5, 0, 5), 0.25)
  expect_true(r$bikes >= 0)
  expect_true(r$mean_shortage >= 0)
  expect_true(r$mean_surplus >= 0)
})

test_that("非法输入报错", {
  expect_error(service_level_row(numeric(0), c(1, 2), 0.5), "不能为空")
  expect_error(service_level_row(c(1, NA), c(1, 2), 0.5), "缺失")
  expect_error(service_level_row(c(1, -1), c(1, 2), 0.5), "不能为负")
  expect_error(service_level_row(1, numeric(0), 0.5), "不能为空")
  expect_error(service_level_row(1, c(1, 2), 0), "0 到 1")
  expect_error(service_level_row(1, c(1, 2), 1), "0 到 1")
  expect_error(service_level_row(1, c(1, 2), NA_real_), "0 到 1")
  expect_error(service_level_table(1, c(1, 2), numeric(0)), "非空")
})

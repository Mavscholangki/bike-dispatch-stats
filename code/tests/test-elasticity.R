# 需求弹性的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "constants.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "elasticity.R"), local = FALSE)

make_elasticity_model <- function(seed = 42L) {
  set.seed(seed)
  n <- 300
  d <- data.frame(
    temp_c = stats::runif(n, 0, 30),
    hum_pct = stats::runif(n, 20, 90),
    windspeed = stats::runif(n, 0, 30),
    weathersit = factor(sample(1:3, n, replace = TRUE), levels = 1:3),
    date_type = factor(sample(DATE_TYPES, n, replace = TRUE), levels = DATE_TYPES)
  )
  d$temp_c_sq <- d$temp_c^2
  d$y <- exp(
    1 + 0.05 * d$temp_c - 0.001 * d$temp_c_sq +
      0.01 * d$hum_pct - 0.02 * d$windspeed +
      (as.integer(d$weathersit) == 2) * 0.2 +
      (d$date_type == DATE_TYPES[4]) * 0.3 +
      stats::rnorm(n, 0, 0.1)
  )
  stats::lm(
    log1p(y) ~ temp_c + temp_c_sq + hum_pct + windspeed + weathersit + date_type,
    data = d
  )
}

test_that("连续变量弹性等于对应系数，气温按二次项公式计算", {
  model <- make_elasticity_model()
  b <- stats::coef(model)

  expect_equal(continuous_elasticity(model, "hum_pct"), as.numeric(b[["hum_pct"]]))
  expect_equal(continuous_elasticity(model, "windspeed"), as.numeric(b[["windspeed"]]))
  expect_equal(
    continuous_elasticity(model, "temp_c", at = 20),
    as.numeric(b[["temp_c"]] + 2 * b[["temp_c_sq"]] * 20)
  )
})

test_that("因子变量给出相对基准的百分比变化", {
  model <- make_elasticity_model()
  b <- stats::coef(model)

  expect_equal(
    factor_relative_change(model, "weathersit", 2, baseline = 1),
    exp(as.numeric(b[["weathersit2"]])) - 1
  )
  expect_equal(
    factor_relative_change(model, "weathersit", 3, baseline = 1),
    exp(as.numeric(b[["weathersit3"]])) - 1
  )
  expect_equal(
    factor_relative_change(model, "date_type", DATE_TYPES[4], baseline = DATE_TYPES[1]),
    exp(as.numeric(b[[paste0("date_type", DATE_TYPES[4])]])) - 1
  )
})

test_that("基准水平的相对变化为 0", {
  model <- make_elasticity_model()
  expect_equal(factor_relative_change(model, "weathersit", 1, baseline = 1), 0)
  expect_equal(
    factor_relative_change(model, "date_type", DATE_TYPES[1], baseline = DATE_TYPES[1]),
    0
  )
})

test_that("缺失系数返回 NA", {
  fake <- structure(list(coefficients = c(weathersit2 = NA_real_)), class = "lm")
  expect_true(is.na(factor_relative_change(fake, "weathersit", 2, baseline = 1)))
})

test_that("非法输入报错", {
  model <- make_elasticity_model()

  expect_error(continuous_elasticity(model, "temp_c"), "典型气温")
  expect_error(continuous_elasticity(model, "unknown"), "缺少系数")
  expect_error(continuous_elasticity(list(), "hum_pct"), "lm 对象")
  expect_error(factor_relative_change(model, "weathersit", 9, baseline = 1), "缺少系数")
  expect_error(factor_relative_change(model, "weathersit", NA, baseline = 1), "单个非缺失水平")
  expect_error(factor_relative_change(list(), "weathersit", 2, baseline = 1), "lm 对象")
})

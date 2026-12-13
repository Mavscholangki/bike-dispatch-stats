# restore_units 的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "constants.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "restore_units.R"), local = FALSE)

make_raw <- function(temp = 0.5, atemp = 0.5, hum = 0.5, windspeed = 0.5) {
  data.frame(
    dteday = as.Date("2020-01-01"),
    hr = 0:3,
    temp = temp,
    atemp = atemp,
    hum = hum,
    windspeed = windspeed
  )
}

test_that("归一化下界还原为量纲下界", {
  out <- restore_units(make_raw(temp = 0, atemp = 0, hum = 0, windspeed = 0))

  expect_equal(unique(out$temp_c), -8)
  expect_equal(unique(out$atemp_c), -16)
  expect_equal(unique(out$hum_pct), 0)
  expect_equal(unique(out$windspeed), 0)
})

test_that("归一化上界还原为量纲上界", {
  out <- restore_units(make_raw(temp = 1, atemp = 1, hum = 1, windspeed = 1))

  expect_equal(unique(out$temp_c), 39)
  expect_equal(unique(out$atemp_c), 50)
  expect_equal(unique(out$hum_pct), 100)
  expect_equal(unique(out$windspeed), 67)
})

test_that("中间值按线性公式换算", {
  out <- restore_units(make_raw(temp = 0.5, atemp = 0.5, hum = 0.25, windspeed = 0.5))

  expect_equal(unique(out$temp_c), 15.5)
  expect_equal(unique(out$atemp_c), 17)
  expect_equal(unique(out$hum_pct), 25)
  expect_equal(unique(out$windspeed), 33.5)
})

test_that("原始列被替换，其余列保留", {
  out <- restore_units(make_raw())

  expect_false(any(c("temp", "atemp", "hum") %in% names(out)))
  expect_true(all(c("temp_c", "atemp_c", "hum_pct", "windspeed") %in% names(out)))
  expect_true(all(c("dteday", "hr") %in% names(out)))
  expect_equal(nrow(out), 4L)
})

test_that("缺列时报错并点名", {
  x <- make_raw()
  x$hum <- NULL
  expect_error(restore_units(x), "缺列：hum")
})

test_that("缺失值保持缺失", {
  out <- restore_units(make_raw(temp = NA_real_))
  expect_true(all(is.na(out$temp_c)))
})

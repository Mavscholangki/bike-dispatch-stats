# merge_weather 的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "constants.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "merge_weather.R"), local = FALSE)

make_weather <- function(values) {
  data.frame(hr = seq_along(values), weathersit = values)
}

test_that("最高等级并入次一级", {
  out <- merge_weather(make_weather(c(1, 2, 3, 4)))
  expect_equal(out$weathersit, c(1L, 2L, 3L, 3L))
})

test_that("合并后不再出现最高等级", {
  out <- merge_weather(make_weather(rep(4, 5)))
  expect_false(any(out$weathersit == 4))
  expect_true(all(out$weathersit %in% 1:3))
})

test_that("行数与其余列保持不变", {
  x <- make_weather(c(1, 4, 2, 4))
  out <- merge_weather(x)
  expect_equal(nrow(out), nrow(x))
  expect_equal(out$hr, x$hr)
})

test_that("缺失值保持缺失", {
  out <- merge_weather(make_weather(c(1, NA, 4)))
  expect_true(is.na(out$weathersit[2]))
  expect_equal(out$weathersit[c(1, 3)], c(1L, 3L))
})

test_that("缺列时报错", {
  expect_error(merge_weather(data.frame(hr = 1:3)), "缺列：weathersit")
})

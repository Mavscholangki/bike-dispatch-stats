# split_diagnostic 的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "constants.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "find_missing_hours.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "make_split.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "split_diagnostic.R"), local = FALSE)

make_observed <- function() {
  dates <- seq(as.Date("2011-01-01"), as.Date("2011-03-31"), by = "day")
  grid <- expand.grid(dteday = dates, hr = 0:23)
  drop <- (grid$dteday == as.Date("2011-01-26") & grid$hr <= 11) |
    (grid$dteday == as.Date("2011-02-10") & grid$hr == 5)
  grid[!drop, ]
}

test_that("输出固定的列与两种方法", {
  obs <- make_observed()
  res <- split_diagnostic(obs$dteday, obs$hr, method = "dom24")

  expect_named(res, c("method", "split", "days", "expected_hours", "observed_hours",
                      "missing_hours", "missing_rate", "affected_days",
                      "affected_day_share"))
  expect_equal(unique(res$method), "dom24")
  expect_equal(unique(res$split), c("train", "test"))
})

test_that("应有小时等于实际加缺失", {
  obs <- make_observed()
  for (m in SPLIT_METHODS) {
    res <- split_diagnostic(obs$dteday, obs$hr, method = m)
    expect_equal(res$expected_hours, res$observed_hours + res$missing_hours)
  }
})

test_that("dom24 把月末断档分到测试集", {
  obs <- make_observed()
  res <- split_diagnostic(obs$dteday, obs$hr, method = "dom24")
  test <- res[res$split == "test", ]
  train <- res[res$split == "train", ]

  expect_equal(test$days, 18L)
  expect_equal(test$missing_hours, 12L)
  expect_equal(train$missing_hours, 1L)
  expect_equal(test$affected_days, 1L)
  expect_equal(test$affected_day_share, 1 / 18)
})

test_that("day_random 覆盖全部缺失小时", {
  obs <- make_observed()
  res <- split_diagnostic(obs$dteday, obs$hr, method = "day_random")

  expect_equal(sum(res$missing_hours), 13L)
  expect_equal(sum(res$days), 90L)
})

test_that("同一种子结果一致", {
  obs <- make_observed()
  a <- split_diagnostic(obs$dteday, obs$hr, method = "day_random", seed = 42L)
  b <- split_diagnostic(obs$dteday, obs$hr, method = "day_random", seed = 42L)

  expect_equal(a, b)
})

test_that("非法输入会报错", {
  obs <- make_observed()
  expect_error(split_diagnostic(obs$dteday, obs$hr, method = "unknown"), "未知划分方法")
  expect_error(split_diagnostic(obs$dteday, obs$hr[1:5]), "长度不一致")
  expect_error(split_diagnostic(as.Date(character(0)), integer(0)), "没有观测记录")
})

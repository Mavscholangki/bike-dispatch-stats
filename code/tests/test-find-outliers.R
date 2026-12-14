# find_outliers 的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "constants.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "find_outliers.R"), local = FALSE)

make_data <- function(days = 10) {
  dates <- seq(as.Date("2011-01-01"), by = "day", length.out = days)
  grid <- expand.grid(dteday = dates, hr = 0:23)
  grid$cnt <- 50 + grid$hr
  grid[order(grid$dteday, grid$hr), ]
}

test_that("输出固定的列", {
  res <- find_outliers(make_data())

  expect_named(res, OUTLIER_COLS)
  expect_true(all(res$verdict %in% c("保留", "标记", "剔除")))
})

test_that("正常数据不产生标记", {
  res <- find_outliers(make_data())

  expect_equal(nrow(res), 0L)
})

test_that("小时分层 IQR 标出上尾极端值", {
  d <- make_data()
  d$cnt[d$dteday == as.Date("2011-01-05") & d$hr == 12] <- 10000
  res <- find_outliers(d)
  hit <- res[res$method == "iqr_hour", ]

  expect_equal(nrow(hit), 1L)
  expect_equal(hit$cnt, 10000)
  expect_true(hit$statistic < hit$cnt)
  expect_equal(hit$verdict, "保留")
})

test_that("白天零租借被标记", {
  d <- make_data()
  d$cnt[d$dteday == as.Date("2011-01-03") & d$hr == 10] <- 0
  res <- find_outliers(d)
  hit <- res[res$method == "zero_daytime", ]

  expect_equal(nrow(hit), 1L)
  expect_equal(hit$hr, 10L)
  expect_true(all(hit$verdict == "标记"))
})

test_that("连续 24 小时同值被标记", {
  d <- make_data()
  d$cnt[d$dteday == as.Date("2011-01-02")] <- 7
  res <- find_outliers(d)
  hit <- res[res$method == "flat_run", ]

  expect_equal(nrow(hit), 24L)
  expect_true(all(hit$statistic == 24))
  expect_true(all(hit$verdict == "标记"))
})

test_that("跨零点的连续同值按连续小时计算", {
  d <- make_data()
  span <- (d$dteday == as.Date("2011-01-02") & d$hr >= 12) |
    (d$dteday == as.Date("2011-01-03") & d$hr <= 11)
  d$cnt[span] <- 7
  res <- find_outliers(d)
  hit <- res[res$method == "flat_run", ]

  expect_equal(nrow(hit), 24L)
})

test_that("非法输入会报错", {
  d <- make_data()
  expect_error(find_outliers(d[, c("dteday", "cnt")]), "缺列")
  expect_error(find_outliers(d[0, ]), "没有观测记录")
  d$cnt[1] <- NA
  expect_error(find_outliers(d), "不能有缺失")
})

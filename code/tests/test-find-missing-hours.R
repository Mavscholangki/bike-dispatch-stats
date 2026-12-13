# find_missing_hours 的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "find_missing_hours.R"), local = FALSE)

make_hours <- function(dates) {
  dates <- as.Date(dates)
  data.frame(
    dteday = rep(dates, each = 24L),
    hr = rep(0:23, times = length(dates))
  )
}

test_that("完整时间轴没有缺失", {
  x <- make_hours(c("2020-01-01", "2020-01-02"))
  expect_equal(nrow(find_missing_hours(x$dteday, x$hr)), 0L)
})

test_that("缺失的小时被逐条列出", {
  x <- make_hours(c("2020-01-01", "2020-01-02"))
  x <- x[!(x$dteday == as.Date("2020-01-01") & x$hr %in% c(3, 4)), ]
  m <- find_missing_hours(x$dteday, x$hr)

  expect_equal(nrow(m), 2L)
  expect_equal(m$dteday, rep(as.Date("2020-01-01"), 2))
  expect_equal(m$hr, c(3L, 4L))
})

test_that("扩展日期范围会把边界外的小时算作缺失", {
  x <- make_hours("2020-01-02")
  m <- find_missing_hours(x$dteday, x$hr, from = "2020-01-01", to = "2020-01-02")

  expect_equal(nrow(m), 24L)
  expect_true(all(m$dteday == as.Date("2020-01-01")))
})

test_that("返回列名与类型固定", {
  x <- make_hours("2020-01-02")
  m <- find_missing_hours(x$dteday, x$hr, from = "2020-01-01", to = "2020-01-02")

  expect_named(m, c("dteday", "hr"))
  expect_s3_class(m$dteday, "Date")
  expect_type(m$hr, "integer")
})

test_that("空输入报错", {
  expect_error(
    find_missing_hours(as.Date(character(0)), integer(0)),
    "没有观测记录"
  )
})

test_that("起始日期晚于结束日期时报错", {
  x <- make_hours("2020-01-02")
  expect_error(
    find_missing_hours(x$dteday, x$hr, from = "2020-01-03", to = "2020-01-02"),
    "起始日期晚于结束日期"
  )
})

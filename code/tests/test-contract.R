# 数据契约断言的单元测试。
#
# 运行：
#   Rscript -e 'testthat::test_dir("code/tests")'

source(file.path(testthat::test_path(), "..", "R", "constants.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "contract.R"), local = FALSE)

# 构造一份满足契约的 hour_clean。
make_clean <- function(dates = as.Date(c("2020-01-01", "2020-01-02"))) {
  dates <- as.Date(dates)
  x <- data.frame(
    dteday = rep(dates, each = 24L),
    hr = rep(0:23, times = length(dates)),
    stringsAsFactors = FALSE
  )
  x$yr <- as.integer(format(x$dteday, "%Y")) - 2020L
  x$mnth <- as.integer(format(x$dteday, "%m"))
  x$date_type <- factor("普通工作日", levels = DATE_TYPES)
  x$season <- 1L
  x$weathersit <- 1L
  x$temp_c <- 10
  x$atemp_c <- 10
  x$hum_pct <- 50
  x$windspeed <- 5
  x$casual <- 10L
  x$registered <- 20L
  x$cnt <- x$casual + x$registered
  x[, HOUR_CLEAN_COLS]
}

# 构造一份覆盖两个月、每月两边都有样本的 split。
make_dates <- function() as.Date(c("2020-01-01", "2020-01-02", "2020-02-01", "2020-02-02"))

make_split <- function(dates = make_dates(), splits = c("train", "test", "train", "test")) {
  data.frame(dteday = as.Date(dates), split = splits, stringsAsFactors = FALSE)
}

test_that("合规数据通过 hour_clean 断言", {
  expect_invisible(assert_hour_clean(make_clean()))
})

test_that("缺列时报错并点名缺失的列", {
  x <- make_clean()
  x$cnt <- NULL
  expect_error(assert_hour_clean(x), "缺列.*cnt")
})

test_that("多出未约定的列时报错", {
  x <- make_clean()
  x$extra <- 1
  expect_error(assert_hour_clean(x), "未约定的列.*extra")
})

test_that("dteday 不是 Date 时报错", {
  x <- make_clean()
  x$dteday <- as.character(x$dteday)
  expect_error(assert_hour_clean(x), "dteday 必须是 Date")
})

test_that("hr 越界时报错", {
  x <- make_clean()
  x$hr[1] <- 24L
  expect_error(assert_hour_clean(x), "hr 必须在 0 到 23 之间")
})

test_that("weathersit 出现 4 时报错", {
  x <- make_clean()
  x$weathersit[1] <- 4L
  expect_error(assert_hour_clean(x), "weathersit 只能取 1 到 3")
})

test_that("hum_pct 超出百分比范围时报错", {
  x <- make_clean()
  x$hum_pct[1] <- 120
  expect_error(assert_hour_clean(x), "hum_pct 必须在 0 到 100 之间")
})

test_that("date_type 出现未定义水平时报错", {
  x <- make_clean()
  x$date_type <- factor(x$date_type, levels = c(levels(x$date_type), "未知类型"))
  x$date_type[1] <- "未知类型"
  expect_error(assert_hour_clean(x), "未定义的水平")
})

test_that("cnt 与两项之和不一致时报错", {
  x <- make_clean()
  x$cnt[1] <- x$cnt[1] + 1L
  expect_error(assert_hour_clean(x), "cnt 必须等于 casual \\+ registered")
})

test_that("cnt 含缺失时报错", {
  x <- make_clean()
  x$cnt[1] <- NA
  expect_error(assert_hour_clean(x), "cnt 存在缺失")
})

test_that("同一日期与小时重复时报错", {
  x <- make_clean()
  x <- rbind(x, x[1, ])
  expect_error(assert_hour_clean(x), "重复的日期与小时")
})

test_that("合规划分通过 split 断言", {
  expect_invisible(assert_split(make_split(), make_dates()))
})

test_that("split 缺列时报错", {
  x <- make_split()
  x$split <- NULL
  expect_error(assert_split(x, make_dates()), "split 缺列")
})

test_that("split 取值非法时报错", {
  x <- make_split(splits = c("train", "valid", "train", "test"))
  expect_error(assert_split(x, make_dates()), "只能取 train 或 test")
})

test_that("split 只有单一取值时报错", {
  x <- make_split(splits = rep("train", 4))
  expect_error(assert_split(x, make_dates()), "必须同时包含 train 与 test")
})

test_that("split 中日期重复时报错", {
  x <- make_split(dates = c("2020-01-01", "2020-01-01", "2020-02-01", "2020-02-02"))
  expect_error(assert_split(x, make_dates()), "日期重复")
})

test_that("split 未覆盖全部日期时报错", {
  x <- make_split()
  expect_error(assert_split(x, c(make_dates(), as.Date("2020-03-01"))), "未覆盖全部日期")
})

test_that("某个月只出现在一个集合时报错", {
  x <- make_split(splits = c("train", "test", "test", "test"))
  expect_error(assert_split(x, make_dates()), "只出现在一个集合")
})

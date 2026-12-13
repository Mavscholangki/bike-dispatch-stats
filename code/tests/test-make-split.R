# make_split 的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "constants.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "contract.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "make_split.R"), local = FALSE)

raw <- read.csv(
  file.path(testthat::test_path(), "..", "..", "data", "raw", "hour.csv"),
  stringsAsFactors = FALSE
)
raw$dteday <- as.Date(raw$dteday)

test_that("划分结果通过契约断言", {
  s <- make_split(raw$dteday)
  expect_invisible(assert_split(s, unique(raw$dteday)))
})

test_that("同一种子两次运行结果一致", {
  a <- make_split(raw$dteday, method = "day_random", seed = 42L)
  b <- make_split(raw$dteday, method = "day_random", seed = 42L)
  expect_equal(a, b)
})

test_that("不同种子得到不同划分", {
  a <- make_split(raw$dteday, method = "day_random", seed = 42L)
  b <- make_split(raw$dteday, method = "day_random", seed = 7L)
  expect_false(identical(a$split, b$split))
})

test_that("dom24 复现原方案的训练与测试小时数", {
  s <- make_split(raw$dteday, method = "dom24")
  m <- merge(data.frame(dteday = raw$dteday), s, by = "dteday")

  expect_equal(sum(m$split == "train"), 13749)
  expect_equal(sum(m$split == "test"), 3630)
})

test_that("每个日期只出现一次", {
  s <- make_split(raw$dteday)
  expect_equal(anyDuplicated(s$dteday), 0L)
})

test_that("day_random 每月测试天数约为两成", {
  s <- make_split(raw$dteday, method = "day_random", seed = 42L)
  month <- format(s$dteday, "%Y-%m")
  test_n <- tapply(s$split == "test", month, sum)

  expect_equal(unname(as.integer(test_n)), unname(as.integer(round(table(month) * 0.2))))
})

test_that("未知划分方法报错", {
  expect_error(make_split(raw$dteday, method = "unknown"), "未知划分方法")
})

test_that("空输入报错", {
  expect_error(make_split(as.Date(character(0))), "没有可用日期")
})

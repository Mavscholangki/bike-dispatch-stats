# classify_date 的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "constants.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "classify_date.R"), local = FALSE)

test_that("普通工作日识别正确", {
  expect_equal(as.character(classify_date("2011-07-05")), "普通工作日")
})

test_that("全民节假日识别正确", {
  expect_equal(as.character(classify_date("2011-07-04")), "全民节假日")
})

test_that("部分放假日识别正确", {
  expect_equal(as.character(classify_date("2011-10-10")), "部分放假日")
})

test_that("周末优先于节假日", {
  expect_equal(as.character(classify_date("2011-12-25")), "周末")
  expect_equal(as.character(classify_date("2011-12-24")), "周末")
})

test_that("调休后的 observed date 按假日处理", {
  expect_equal(as.character(classify_date("2012-01-02")), "全民节假日")
  expect_equal(as.character(classify_date("2012-11-12")), "部分放假日")
})

test_that("输出为因子且水平与常量一致", {
  out <- classify_date(c("2011-07-04", "2011-07-05"))
  expect_true(is.factor(out))
  expect_equal(levels(out), DATE_TYPES)
})

test_that("向量输入逐元素判定", {
  out <- as.character(classify_date(c("2011-07-04", "2011-10-10", "2011-12-25", "2011-07-05")))
  expect_equal(out, c("全民节假日", "部分放假日", "周末", "普通工作日"))
})

test_that("缺失日期报错", {
  expect_error(classify_date(NA), "dteday 存在缺失")
})

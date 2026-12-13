# eval_metrics 的单元测试，用构造数据覆盖边界，不依赖真实模型产物。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "eval_metrics.R"), local = FALSE)

test_that("完全达标：短缺与冗余都为 0", {
  r <- eval_metrics(c(10, 20, 30), c(10, 20, 30))
  expect_equal(r$fulfill_rate, 1)
  expect_equal(r$mean_shortage, 0)
  expect_equal(r$mean_surplus, 0)
})

test_that("部分达标：指标可以手算复核", {
  r <- eval_metrics(c(10, 30, 10), c(20, 20, 10))
  # 短缺 = (10, 0, 0)，冗余 = (0, 10, 0)
  expect_equal(r$fulfill_rate, 2 / 3)
  expect_equal(r$mean_shortage, 10 / 3)
  expect_equal(r$mean_surplus, 10 / 3)
})

test_that("投放量为 0：全部短缺，无冗余", {
  r <- eval_metrics(rep(0, 3), c(1, 2, 3))
  expect_equal(r$fulfill_rate, 0)
  expect_equal(r$mean_shortage, 2)
  expect_equal(r$mean_surplus, 0)
})

test_that("需求全为 0：全部达标，冗余等于平均投放量", {
  r <- eval_metrics(c(1, 2, 3), rep(0, 3))
  expect_equal(r$fulfill_rate, 1)
  expect_equal(r$mean_shortage, 0)
  expect_equal(r$mean_surplus, 2)
})

test_that("长度不一致报错", {
  expect_error(eval_metrics(c(1, 2), c(1, 2, 3)), "长度不一致")
})

test_that("负值报错", {
  expect_error(eval_metrics(c(-1, 2), c(1, 2)), "不能为负")
})

test_that("缺失值报错", {
  expect_error(eval_metrics(c(NA, 2), c(1, 2)), "缺失值")
})

test_that("空输入报错", {
  expect_error(eval_metrics(numeric(0), numeric(0)), "不能为空")
})

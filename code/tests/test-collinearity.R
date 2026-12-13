# 共线诊断函数的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "collinearity.R"), local = FALSE)

test_that("相关系数矩阵对称且对角线为 1", {
  set.seed(1)
  x <- data.frame(a = rnorm(100), b = rnorm(100), c = rnorm(100))
  m <- cor_matrix(x, c("a", "b", "c"))

  expect_equal(dim(m), c(3L, 3L))
  expect_equal(unname(diag(m)), rep(1, 3))
  expect_equal(m, t(m))
})

test_that("相互独立的变量 VIF 接近 1", {
  set.seed(1)
  x <- data.frame(a = rnorm(100), b = rnorm(100), c = rnorm(100))
  vt <- vif_table(x, c("a", "b", "c"))

  expect_named(vt, c("variable", "vif"))
  expect_true(all(vt$vif > 1 & vt$vif < 1.5))
})

test_that("完全共线的变量 VIF 很大", {
  set.seed(1)
  x <- data.frame(a = 1:100, b = 2 * (1:100) + 0.001 * rnorm(100))
  vt <- vif_table(x, c("a", "b"))

  expect_true(all(vt$vif > 100))
})

test_that("少于两个变量时报错", {
  x <- data.frame(a = 1:10)
  expect_error(cor_matrix(x, "a"), "至少需要两个变量")
  expect_error(vif_table(x, "a"), "至少需要两个变量")
})

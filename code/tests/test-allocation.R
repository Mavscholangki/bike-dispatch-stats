# 区域/人群配比的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "allocation.R"), local = FALSE)

test_that("两个比例之和为 1，且按预测值分配", {
  out <- allocation_share(c(3, 1, 2), c(1, 3, 2))

  expect_equal(out$registered_share, c(0.75, 0.25, 0.5))
  expect_equal(out$casual_share, c(0.25, 0.75, 0.5))
  expect_equal(out$registered_share + out$casual_share, rep(1, 3))
})

test_that("分母为 0 时取 0.5/0.5 并注明", {
  out <- allocation_share(c(0, 2), c(0, 1))

  expect_equal(out$registered_share[1], 0.5)
  expect_equal(out$casual_share[1], 0.5)
  expect_equal(out$registered_share[2], 2 / 3)
  expect_equal(out$casual_share[2], 1 / 3)
  expect_true(grepl("0.5/0.5", out$note[1]))
  expect_false(grepl("0.5/0.5", out$note[2]))
})

test_that("输出带计算口径字段，说明不是地理数据", {
  out <- allocation_share(c(1, 0), c(1, 1))

  expect_identical(
    names(out),
    c(
      "registered_pred", "casual_pred",
      "registered_share", "casual_share", "method", "note"
    )
  )
  expect_true(all(out$method == "人群占比推断"))
  expect_true(all(grepl("不是地理数据", out$note)))
  expect_true(all(is.finite(out$registered_share)))
  expect_true(all(is.finite(out$casual_share)))
})

test_that("非法输入报错", {
  expect_error(allocation_share(numeric(0), numeric(0)), "不能为空")
  expect_error(allocation_share(c(1, NA), c(1, 2)), "缺失")
  expect_error(allocation_share(c(1, -1), c(1, 2)), "不能为负")
  expect_error(allocation_share(c(1, Inf), c(1, 2)), "非有限")
  expect_error(allocation_share(c(1, 2), 1), "长度不一致")
  expect_error(allocation_share("a", 1), "必须是数值")
})

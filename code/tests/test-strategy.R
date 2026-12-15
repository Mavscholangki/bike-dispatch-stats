# 三种投放策略的构造、对比与配对检验的单元测试，用构造数据覆盖边界。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "constants.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "eval_metrics.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "strategy.R"), local = FALSE)

test_that("全年固定分位：所有小时投放同一个训练分位", {
  r <- fixed_quantile_allocation(1:10, n_test = 3, level = 0.5)
  # 1:10 的 50% 分位（type 7）= 5.5
  expect_equal(r, rep(5.5, 3))
})

test_that("分小时历史分位：按小时对齐并跟随小时变化", {
  train_cnt <- c(10, 20, 30, 40)
  train_hr <- c(0, 0, 1, 1)
  r <- hourly_quantile_allocation(train_cnt, train_hr, test_hr = c(1, 0, 1), level = 0.5)
  # 0 时的 50% 分位 = 15，1 时的 50% 分位 = 35
  expect_equal(r, c(35, 15, 35))
})

test_that("分小时历史分位：训练集缺失的小时回退到全年分位", {
  train_cnt <- c(10, 20, 30, 40)
  train_hr <- c(0, 0, 1, 1)
  r <- hourly_quantile_allocation(train_cnt, train_hr, test_hr = c(2, 0), level = 0.5)
  # 2 时缺失，用全年 50% 分位（type 7）= 25
  expect_equal(r, c(25, 15))
})

test_that("回归动态上界：预测加残差分位，负值截断到 0", {
  pred <- c(10, 20)
  res <- c(-5, -1, 0, 2, 5)
  # 5 个值的 80% 分位（type 7）= 2 + 0.2 * (5 - 2) = 2.6
  r <- dynamic_upper_allocation(pred, res, level = 0.8)
  expect_equal(r, c(12.6, 22.6))
  # 预测低于分位时截断到 0
  r2 <- dynamic_upper_allocation(0.5, c(3, 4), level = 0.5)
  expect_equal(r2, 4)  # 0.5 + 3.5 分位=3.5 → 4；不截断
  r3 <- dynamic_upper_allocation(0.1, c(-2, -1), level = 0.5)
  expect_equal(r3, 0)  # 0.1 + (-1.5) < 0 → 截断到 0
})

test_that("策略对比与 eval_metrics 口径一致", {
  actual <- c(10, 20, 30)
  allocations <- list(
    a = c(10, 20, 30),      # 完全达标
    b = c(0, 0, 0)          # 全部短缺
  )
  cmp <- strategy_comparison(actual, allocations, level = 0.9)
  expect_equal(cmp$strategy, c("a", "b"))
  expect_equal(cmp$fulfill_rate, c(1, 0))
  expect_equal(cmp$mean_shortage, c(0, 20))
  expect_equal(cmp$mean_surplus, c(0, 0))
  expect_equal(cmp$mean_allocated, c(20, 0))
  expect_true(all(cmp$level == 0.9))
})

test_that("配对检验：方向与 p 值范围正确", {
  actual <- c(10, 20, 30, 40)
  a <- c(12, 22, 32, 42)   # 全部达标，冗余 = 2
  b <- c(8, 18, 28, 38)    # 全部短缺 2
  r <- pairwise_strategy_test(actual, a, b)
  # 短缺：a 为 0，b 为 2 → diff = -2；冗余：a 为 2，b 为 0 → diff = 2
  expect_equal(r$metric, c("shortage", "surplus"))
  expect_equal(r$diff_mean, c(-2, 2))
  expect_true(all(r$t_p_value >= 0 & r$t_p_value <= 1, na.rm = TRUE))
  expect_true(all(r$wilcoxon_p_value >= 0 & r$wilcoxon_p_value <= 1, na.rm = TRUE))
})

test_that("配对检验：两策略完全一致时统计量无定义", {
  actual <- c(10, 20, 30)
  r <- pairwise_strategy_test(actual, c(10, 20, 30), c(10, 20, 30))
  expect_true(all(is.na(r$t_p_value)))
  expect_true(all(is.na(r$wilcoxon_p_value)))
})

test_that("两两配对覆盖全部组合", {
  actual <- c(10, 20, 30)
  allocations <- list(
    fixed = c(15, 15, 15),
    hourly = c(10, 20, 30),
    dynamic = c(12, 22, 32)
  )
  tt <- strategy_pair_tests(actual, allocations)
  expect_equal(nrow(tt), 3 * 2)  # 3 对 × 2 指标
  expect_setequal(
    paste(tt$strategy_a, tt$strategy_b),
    c("fixed hourly", "fixed dynamic", "hourly dynamic")
  )
})

test_that("非法输入报错", {
  expect_error(fixed_quantile_allocation(1:10, 3, level = 1.1), "level")
  expect_error(fixed_quantile_allocation(c(1, -2, 3), 3), "非负")
  expect_error(fixed_quantile_allocation(1:10, 0), "正整数")
  expect_error(
    hourly_quantile_allocation(c(1, 2), c(0, 1, 2), c(0)), "长度不一致"
  )
  expect_error(
    hourly_quantile_allocation(c(1, 2), c(0, 1), c(24)), "0 到 23"
  )
  expect_error(dynamic_upper_allocation(c(-1, 2), c(1, 2)), "非负")
  expect_error(
    strategy_comparison(c(1, 2), list(a = c(1), b = c(1, 2))), "长度不一致"
  )
  expect_error(strategy_comparison(c(1, 2), list(c(1, 2))), "带名字")
  expect_error(strategy_pair_tests(c(1, 2), list(a = c(1, 2))), "至少需要两个")
})

# 泊松回归对照的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "constants.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "fit_demand.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "fit_poisson.R"), local = FALSE)

test_that("泊松模型使用原始计数响应，与对数线性模型共用设计矩阵", {
  parts <- model_train_test()

  for (target in DEMAND_TARGETS) {
    poisson <- fit_poisson_model(parts$train, target)
    loglinear <- fit_demand_model(parts$train, target)

    expect_s3_class(poisson, "glm")
    expect_equal(poisson$family$family, "poisson")
    # 响应是原始计数，不是 log1p。
    expect_equal(as.numeric(poisson$y), as.numeric(parts$train[[target]]))
    # 同一个公式与同一套特征，设计矩阵逐元素一致。
    expect_equal(
      unname(stats::model.matrix(poisson)),
      unname(stats::model.matrix(loglinear))
    )
    expect_identical(names(stats::coef(poisson)), names(stats::coef(loglinear)))
  }
})

test_that("拟合统计量是有限数值", {
  parts <- model_train_test()
  poisson <- fit_poisson_model(parts$train, "registered")
  stats <- poisson_fit_stats(poisson)

  expect_identical(names(stats), c("aic", "deviance", "df_residual", "dispersion"))
  expect_true(all(is.finite(unlist(stats))))
  expect_gt(stats$df_residual, 0)
  expect_gt(stats$dispersion, 0)
  expect_equal(stats$deviance, as.numeric(stats::deviance(poisson)))
  expect_equal(stats$aic, as.numeric(stats::AIC(poisson)))
})

test_that("泊松点预测是原尺度的非负期望计数", {
  parts <- model_train_test()
  poisson <- fit_poisson_model(parts$train, "casual")
  pred <- predict_poisson(poisson, parts$test)

  expect_length(pred, nrow(parts$test))
  expect_true(all(is.finite(pred)))
  expect_true(all(pred >= 0))
  expect_equal(
    pred,
    as.numeric(stats::predict(
      poisson, newdata = build_demand_features(parts$test), type = "response"
    ))
  )
})

test_that("对照表每个目标两行，列与指标口径符合约定", {
  parts <- model_train_test()
  table <- poisson_compare_table(parts$train, parts$test)

  expect_identical(names(table), POISSON_COMPARE_COLS)
  expect_equal(nrow(table), 2L * length(DEMAND_TARGETS))
  expect_setequal(table$model, c("poisson", "loglinear"))
  expect_equal(sort(table$target), sort(rep(DEMAND_TARGETS, each = 2)))
  expect_true(all(is.finite(unlist(table[, c(
    "aic", "deviance", "df_residual", "dispersion", "rmse", "mae"
  )]))))
  expect_true(all(table$rmse >= 0))
  expect_true(all(table$mae >= 0))

  # 原尺度 RMSE 可由点预测直接复算。
  poisson <- fit_poisson_model(parts$train, "registered")
  pred <- predict_poisson(poisson, parts$test)
  row <- table[table$target == "registered" & table$model == "poisson", ]
  expect_equal(row$rmse, sqrt(mean((parts$test$registered - pred)^2)))
  expect_equal(row$mae, mean(abs(parts$test$registered - pred)))
})

test_that("非法目标与负响应报错", {
  parts <- model_train_test()

  expect_error(fit_poisson_model(parts$train, "cnt"), "registered 或 casual")

  bad <- parts$train
  bad$registered[1] <- -1
  expect_error(fit_poisson_model(bad, "registered"), "非负")
})

test_that("非 glm 对象不能预测或取拟合统计量", {
  expect_error(predict_poisson(stats::lm(mpg ~ wt, data = mtcars), mtcars), "glm")
  expect_error(poisson_fit_stats(list()), "glm")
})

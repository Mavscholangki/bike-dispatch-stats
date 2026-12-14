# 回归系数与弹性表的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "constants.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "fit_demand.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "elasticity.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "coef_regress.R"), local = FALSE)

coef_test_setup <- function(target = "registered") {
  parts <- model_train_test()
  model <- fit_demand_model(parts$train, target)
  list(
    model = model,
    table = coef_elasticity_table(model, target, at_temp = mean(parts$train$temp_c)),
    at_temp = mean(parts$train$temp_c)
  )
}

test_that("输出列恰好为约定的五列", {
  setup <- coef_test_setup()

  expect_identical(names(setup$table), COEF_REGRESS_COLS)
  expect_identical(
    COEF_REGRESS_COLS,
    c("term", "estimate", "std_error", "elasticity", "p_value")
  )
  expect_invisible(assert_coef_regress(setup$table))
  expect_equal(nrow(setup$table), length(stats::coef(setup$model)))
  expect_true(all(startsWith(setup$table$term, "registered:")))
})

test_that("估计值、标准误与 p 值来自 summary 系数矩阵", {
  setup <- coef_test_setup()
  matrix <- summary(setup$model)$coefficients
  terms <- rownames(matrix)

  expect_equal(setup$table$estimate, as.numeric(matrix[, "Estimate"]))
  expect_equal(setup$table$std_error, as.numeric(matrix[, "Std. Error"]))
  expect_equal(setup$table$p_value, as.numeric(matrix[, "Pr(>|t|)"]))
  expect_equal(setup$table$term, paste0("registered:", terms))
})

test_that("弹性可由系数复算，且按变量类型选用不同换算", {
  setup <- coef_test_setup()
  model <- setup$model
  table <- setup$table
  b <- stats::coef(model)
  get_row <- function(term) table[table$term == paste0("registered:", term), ]

  expect_true(is.na(get_row("(Intercept)")$elasticity))
  expect_true(is.na(get_row("temp_c_sq")$elasticity))

  expect_equal(
    get_row("temp_c")$elasticity,
    as.numeric(b[["temp_c"]] + 2 * b[["temp_c_sq"]] * setup$at_temp)
  )
  for (term in c("yr", "hum_pct", "windspeed")) {
    expect_equal(get_row(term)$elasticity, as.numeric(b[[term]]))
  }

  for (term in c("weathersit2", "weathersit3", "mnth2", "hr1", "date_type周末")) {
    expect_equal(get_row(term)$elasticity, exp(as.numeric(b[[term]])) - 1)
  }
})

test_that("两个模型合并后行数与列契约正确", {
  parts <- model_train_test()
  models <- list(
    registered = fit_demand_model(parts$train, "registered"),
    casual = fit_demand_model(parts$train, "casual")
  )
  table <- coef_regress_table(models, at_temp = mean(parts$train$temp_c))

  expect_identical(names(table), COEF_REGRESS_COLS)
  expect_equal(
    nrow(table),
    length(stats::coef(models$registered)) + length(stats::coef(models$casual))
  )
  expect_true(any(startsWith(table$term, "registered:")))
  expect_true(any(startsWith(table$term, "casual:")))
  expect_invisible(assert_coef_regress(table))
})

test_that("列契约拒绝多余列、缺列与非数值列", {
  setup <- coef_test_setup()

  extra <- setup$table
  extra$model <- "registered"
  expect_error(assert_coef_regress(extra), "列必须恰好")

  missing <- setup$table[, setdiff(names(setup$table), "p_value"), drop = FALSE]
  expect_error(assert_coef_regress(missing), "列必须恰好")

  bad <- setup$table
  bad$estimate <- as.character(bad$estimate)
  expect_error(assert_coef_regress(bad), "estimate 必须是数值")
})

test_that("非法模型与模型名报错", {
  setup <- coef_test_setup()

  expect_error(coef_elasticity_table(list(), "registered", at_temp = 15), "lm 对象")
  expect_error(coef_elasticity_table(setup$model, "", at_temp = 15), "非空字符")
  expect_error(coef_regress_table(list(setup$model), at_temp = 15), "带非空名称")
})

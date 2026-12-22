# 模型选择对照实验的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "constants.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "fit_demand.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "model_selection.R"), local = FALSE)

test_that("候选设定至少三组，覆盖基线、气温二次项与交互项", {
  candidates <- selection_candidates()

  expect_gte(nrow(candidates), 3L)
  expect_identical(
    names(candidates), c("candidate", "label", "rhs", "reference")
  )
  expect_true(all(startsWith(candidates$rhs, "~")))

  baseline <- candidates[candidates$candidate == "baseline", ]
  temp_sq <- candidates[candidates$candidate == "temp_sq", ]
  interactions <- candidates[grepl(":", candidates$rhs), ]

  expect_false(grepl("temp_c_sq", baseline$rhs))
  expect_true(grepl("temp_c_sq", temp_sq$rhs))
  expect_gte(nrow(interactions), 1L)
  # 交互项都建立在含二次项的设定上。
  expect_true(all(grepl("temp_c_sq", interactions$rhs)))
})

test_that("按候选设定拟合对数线性模型", {
  parts <- model_train_test()
  candidates <- selection_candidates()

  for (i in seq_len(nrow(candidates))) {
    model <- fit_selection_model(parts$train, "registered", candidates$rhs[i])
    expect_s3_class(model, "lm")
    expect_true(grepl("log1p\\(registered\\)", deparse(stats::formula(model))[1]))
  }

  expect_error(fit_selection_model(parts$train, "cnt", "~ yr"), "registered 或 casual")
  expect_error(
    fit_selection_model(parts$train, "registered", "yr + mnth"),
    "公式右端项"
  )
})

test_that("指标在原尺度上可由预测复算", {
  parts <- model_train_test()
  candidates <- selection_candidates()
  rhs <- candidates$rhs[candidates$candidate == "temp_sq"]

  model <- fit_selection_model(parts$train, "registered", rhs)
  metrics <- selection_metrics(model, parts$train, parts$test, "registered")

  pred_test <- pmax(
    0, expm1(stats::predict(model, newdata = build_demand_features(parts$test)))
  )
  expect_equal(
    metrics$test_rmse,
    sqrt(mean((parts$test$registered - pred_test)^2))
  )
  expect_equal(
    metrics$test_mae,
    mean(abs(parts$test$registered - pred_test))
  )
  expect_equal(metrics$aic, as.numeric(stats::AIC(model)))
  expect_equal(metrics$adj_r2, as.numeric(summary(model)$adj.r.squared))
  expect_true(all(is.finite(unlist(metrics))))
})

test_that("单目标对照表行数、列与取舍结论符合约定", {
  parts <- model_train_test()
  candidates <- selection_candidates()
  out <- run_model_selection(parts$train, parts$test, "registered")

  expect_identical(names(out), SELECTION_COLS)
  expect_equal(nrow(out), nrow(candidates))
  expect_equal(out$decision[out$candidate == "baseline"], "参照")
  expect_true(all(out$decision %in% c("参照", "采纳", "不采纳")))
  expect_true(all(is.finite(unlist(out[, c(
    "aic", "adj_r2", "train_rmse", "train_mae", "test_rmse", "test_mae"
  )]))))

  best <- out$candidate[which.min(out$test_rmse)]
  best_terms <- attr(
    stats::terms(stats::as.formula(candidates$rhs[candidates$candidate == best])),
    "term.labels"
  )
  expect_equal(out$decision[out$candidate == best], "采纳")

  for (i in which(!is.na(out$reference))) {
    ref_rmse <- out$test_rmse[out$candidate == out$reference[i]]
    terms_i <- attr(stats::terms(stats::as.formula(candidates$rhs[i])), "term.labels")
    expected <- if (out$test_rmse[i] < ref_rmse && all(terms_i %in% best_terms)) {
      "采纳"
    } else {
      "不采纳"
    }
    expect_equal(out$decision[i], expected)
  }
})

test_that("两个目标的合并对照表行数正确", {
  parts <- model_train_test()
  out <- run_model_selection_all(parts$train, parts$test)

  expect_equal(nrow(out), nrow(selection_candidates()) * length(DEMAND_TARGETS))
  expect_setequal(unique(out$target), DEMAND_TARGETS)
  expect_identical(names(out), SELECTION_COLS)
})

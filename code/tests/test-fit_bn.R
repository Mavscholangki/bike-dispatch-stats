# fit_bn 的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "constants.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "contract.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "make_split.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "make_label.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "outputs.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "features_classify.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "classify_eval.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "fit_bn.R"), local = FALSE)
source(file.path(testthat::test_path(), "helper-demand-data.R"), local = FALSE)

test_that("贝叶斯网络完成结构学习与参数学习，满足领域约束并保留天气边", {
  parts <- model_train_test()
  train <- parts$train
  test <- parts$test
  all_d <- rbind(train, test)
  row_split <- c(rep("train", nrow(train)), rep("test", nrow(test)))
  lbl <- make_label(all_d$cnt, row_split, quantile = HIGH_LOAD_QUANTILE)

  tr_y <- lbl$label[seq_len(nrow(train))]
  fit <- fit_bn(train, tr_y, iss = 10)

  expect_s3_class(fit, "bn.fit")
  arcs <- bn_arcs_table(fit)
  expect_false(any(arcs$from == BN_TARGET_NODE))
  expect_true(any(arcs$from == "weather_f" & arcs$to == BN_TARGET_NODE))
})

test_that("贝叶斯网络可保存、重新加载且精确推理结果完全一致", {
  parts <- model_train_test()
  train <- parts$train
  test <- parts$test
  all_d <- rbind(train, test)
  row_split <- c(rep("train", nrow(train)), rep("test", nrow(test)))
  lbl <- make_label(all_d$cnt, row_split, quantile = HIGH_LOAD_QUANTILE)

  fit <- fit_bn(train, lbl$label[seq_len(nrow(train))], iss = 10)
  p_orig <- predict_bn(fit, test)

  expect_length(p_orig, nrow(test))
  expect_true(all(is.finite(p_orig) & p_orig >= 0 & p_orig <= 1))

  model_path <- file.path(tempdir(), "test_classify_bn.rds")
  save_model(fit, model_path)
  expect_lt(file.size(model_path), 100 * 1024)

  fit_loaded <- load_model(model_path)
  p_loaded <- predict_bn(fit_loaded, test)
  expect_equal(p_loaded, p_orig, tolerance = 1e-12)

  # 联合概率表总和为 1 且非负
  jt <- bn_joint_table(fit_loaded)
  expect_equal(sum(jt$.prob), 1, tolerance = 1e-10)
  expect_true(all(jt$.prob >= 0))
})

test_that("plot_bn_dag 可导出结构图文件", {
  parts <- model_train_test()
  all_d <- rbind(parts$train, parts$test)
  row_split <- c(rep("train", nrow(parts$train)), rep("test", nrow(parts$test)))
  lbl <- make_label(all_d$cnt, row_split, quantile = HIGH_LOAD_QUANTILE)
  fit <- fit_bn(parts$train, lbl$label[seq_len(nrow(parts$train))])

  fig_path <- file.path(tempdir(), "test_bn_dag.png")
  if (file.exists(fig_path)) unlink(fig_path)
  plot_bn_dag(fit, fig_path)
  expect_true(file.exists(fig_path))
  expect_gt(file.size(fig_path), 1000)
})

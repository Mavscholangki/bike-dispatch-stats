# fit_nb 的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "constants.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "contract.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "make_split.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "make_label.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "outputs.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "features_classify.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "classify_eval.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "fit_nb.R"), local = FALSE)
source(file.path(testthat::test_path(), "helper-demand-data.R"), local = FALSE)

test_that("朴素贝叶斯拟合、概率在 [0, 1] 且 save_model 后预测一致", {
  parts <- model_train_test()
  train <- parts$train
  test <- parts$test
  all_d <- rbind(train, test)
  row_split <- c(rep("train", nrow(train)), rep("test", nrow(test)))
  lbl <- make_label(all_d$cnt, row_split, quantile = HIGH_LOAD_QUANTILE)

  tr_y <- lbl$label[seq_len(nrow(train))]
  te_y <- lbl$label[(nrow(train) + 1L):nrow(all_d)]

  m <- fit_nb(train, tr_y)
  p_orig <- predict_nb(m, test)

  expect_length(p_orig, nrow(test))
  expect_true(all(p_orig >= 0 & p_orig <= 1))

  model_path <- file.path(tempdir(), "test_classify_nb.rds")
  save_model(m, model_path)
  expect_lt(file.size(model_path), 100 * 1024)

  m_loaded <- load_model(model_path)
  p_loaded <- predict_nb(m_loaded, test)

  expect_equal(p_loaded, p_orig, tolerance = 1e-8)
  expect_gt(eval_classify_metrics(p_loaded, te_y)$auc, 0.7)
})

test_that("fit_nb 对非法标签与非法模型对象报错", {
  d <- make_model_test_data()
  expect_error(fit_nb(d, rep(0L, nrow(d))), "同时包含正例与负例")
  expect_error(fit_nb(d, rep(2L, nrow(d))), "0 或 1")
  expect_error(predict_nb(list(), d), "naiveBayes")
})

# roc_compare 的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "constants.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "contract.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "make_label.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "outputs.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "features_classify.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "classify_eval.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "fit_lr.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "fit_nb.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "fit_bn.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "roc_compare.R"), local = FALSE)
source(file.path(testthat::test_path(), "helper-demand-data.R"), local = FALSE)

test_that("compute_roc_df 与 plot_roc_curves 正确绘制三条 ROC 曲线", {
  parts <- model_train_test()
  train <- parts$train
  test <- parts$test
  all_d <- rbind(train, test)
  row_split <- c(rep("train", nrow(train)), rep("test", nrow(test)))
  lbl <- make_label(all_d$cnt, row_split, quantile = HIGH_LOAD_QUANTILE)

  tr_y <- lbl$label[seq_len(nrow(train))]
  te_y <- lbl$label[(nrow(train) + 1L):nrow(all_d)]

  m_lr <- suppressWarnings(fit_lr(train, tr_y))
  m_nb <- fit_nb(train, tr_y)
  m_bn <- fit_bn(train, tr_y, iss = 10)

  scores <- rbind(
    classify_score_rows("classify_lr", test, predict_lr(m_lr, test), te_y),
    classify_score_rows("classify_nb", test, predict_nb(m_nb, test), te_y),
    classify_score_rows("classify_bn", test, predict_bn(m_bn, test), te_y)
  )

  roc_df <- compute_roc_df(scores)
  expect_setequal(unique(roc_df$model), CLASSIFY_MODELS)
  expect_true(all(roc_df$fpr >= 0 & roc_df$fpr <= 1))
  expect_true(all(roc_df$tpr >= 0 & roc_df$tpr <= 1))
  expect_true(all(roc_df$auc > 0.7))

  fig_path <- file.path(tempdir(), "test_roc.png")
  if (file.exists(fig_path)) unlink(fig_path)
  plot_roc_curves(scores, fig_path)
  expect_true(file.exists(fig_path))
  expect_gt(file.size(fig_path), 1000)
})

test_that("compute_roc_df 对非法输入报错", {
  expect_error(compute_roc_df(data.frame()), "非空")
  expect_error(compute_roc_df(data.frame(model = "a", prob = 0.5)), "缺列")
})

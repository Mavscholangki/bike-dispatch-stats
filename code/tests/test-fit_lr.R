# fit_lr 与 classify_eval 的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "constants.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "contract.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "make_split.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "make_label.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "outputs.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "features_classify.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "classify_eval.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "fit_lr.R"), local = FALSE)
source(file.path(testthat::test_path(), "helper-demand-data.R"), local = FALSE)

test_that("逻辑回归拟合、预测概率在 [0, 1] 且存盘小于 100 KB 并与原始预测一致", {
  parts <- model_train_test()
  train <- parts$train
  test <- parts$test
  all_d <- rbind(train, test)
  row_split <- c(rep("train", nrow(train)), rep("test", nrow(test)))
  lbl <- make_label(all_d$cnt, row_split, quantile = HIGH_LOAD_QUANTILE)

  tr_y <- lbl$label[seq_len(nrow(train))]
  te_y <- lbl$label[(nrow(train) + 1L):nrow(all_d)]

  m <- suppressWarnings(fit_lr(train, tr_y))
  p_orig <- predict_lr(m, test)

  expect_length(p_orig, nrow(test))
  expect_true(all(p_orig >= 0 & p_orig <= 1))

  model_path <- file.path(tempdir(), "test_classify_lr.rds")
  save_lr_model(m, model_path)
  expect_lt(file.size(model_path), 100 * 1024)

  m_loaded <- load_model(model_path)
  p_loaded <- predict_lr(m_loaded, test)

  expect_equal(p_loaded, p_orig, tolerance = 1e-8)
  expect_gt(eval_classify_metrics(p_loaded, te_y)$auc, 0.7)
})

test_that("scores 与 classify_metrics 的组装及 upsert 行为正确", {
  parts <- model_train_test()
  train <- parts$train
  test <- parts$test
  all_d <- rbind(train, test)
  row_split <- c(rep("train", nrow(train)), rep("test", nrow(test)))
  lbl <- make_label(all_d$cnt, row_split, quantile = HIGH_LOAD_QUANTILE)

  m <- suppressWarnings(fit_lr(train, lbl$label[seq_len(nrow(train))]))
  p <- predict_lr(m, test)
  te_y <- lbl$label[(nrow(train) + 1L):nrow(all_d)]

  s1 <- classify_score_rows("classify_lr", test, p, te_y)
  s2 <- classify_score_rows("classify_nb", test, rep(0.5, nrow(test)), te_y)
  scores_path <- file.path(tempdir(), "test_scores.csv")
  if (file.exists(scores_path)) unlink(scores_path)

  upsert_scores(scores_path, s1)
  upsert_scores(scores_path, s2)
  upsert_scores(scores_path, s1)

  got_s <- read.csv(scores_path, stringsAsFactors = FALSE)
  got_s$dteday <- as.Date(got_s$dteday)
  expect_invisible(assert_scores(got_s))
  expect_equal(nrow(got_s), nrow(s1) + nrow(s2))

  m1 <- classify_metric_row("classify_lr", "test", p, te_y)
  m2 <- classify_metric_row("classify_nb", "test", rep(0.5, nrow(test)), te_y)
  metrics_path <- file.path(tempdir(), "test_classify_metrics.csv")
  if (file.exists(metrics_path)) unlink(metrics_path)

  upsert_classify_metrics(metrics_path, m1)
  upsert_classify_metrics(metrics_path, m2)
  upsert_classify_metrics(metrics_path, m1)

  got_m <- read.csv(metrics_path, stringsAsFactors = FALSE)
  expect_identical(names(got_m), CLASSIFY_METRICS_COLS)
  expect_equal(nrow(got_m), 2L)
})

test_that("fit_lr 对非法标签报错", {
  d <- make_model_test_data()
  expect_error(fit_lr(d, rep(0L, nrow(d))), "同时包含正例与负例")
  expect_error(fit_lr(d, rep(2L, nrow(d))), "0 或 1")
  expect_error(fit_lr(d, c(0L, 1L)), "等长")
})

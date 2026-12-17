# coef_classify 的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "constants.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "make_label.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "outputs.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "features_classify.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "fit_lr.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "coef_classify.R"), local = FALSE)
source(file.path(testthat::test_path(), "helper-demand-data.R"), local = FALSE)

test_that("extract_classify_coef 返回约定五列且 odds_ratio 等于 exp(estimate)", {
  parts <- model_train_test()
  all_d <- rbind(parts$train, parts$test)
  row_split <- c(rep("train", nrow(parts$train)), rep("test", nrow(parts$test)))
  lbl <- make_label(all_d$cnt, row_split, quantile = HIGH_LOAD_QUANTILE)

  m <- suppressWarnings(fit_lr(parts$train, lbl$label[seq_len(nrow(parts$train))]))
  tab <- extract_classify_coef(m)

  expect_identical(names(tab), COEF_CLASSIFY_COLS)
  expect_invisible(assert_coef_classify(tab))
  expect_equal(tab$odds_ratio, exp(tab$estimate), tolerance = 1e-10)
  expect_true(all(tab$p_value >= 0 & tab$p_value <= 1))
})

test_that("explain_classify_term 为全部模型项生成非空中文解读", {
  parts <- model_train_test()
  all_d <- rbind(parts$train, parts$test)
  row_split <- c(rep("train", nrow(parts$train)), rep("test", nrow(parts$test)))
  lbl <- make_label(all_d$cnt, row_split, quantile = HIGH_LOAD_QUANTILE)

  m <- suppressWarnings(fit_lr(parts$train, lbl$label[seq_len(nrow(parts$train))]))
  tab <- extract_classify_coef(m)
  notes <- vapply(seq_len(nrow(tab)), function(i) {
    explain_classify_term(tab$term[i], tab$estimate[i], tab$odds_ratio[i], tab$p_value[i])
  }, character(1))

  expect_length(notes, nrow(tab))
  expect_true(all(nzchar(notes)))
  expect_true(any(grepl("部分放假日", notes)))
  expect_true(any(grepl("非工作日早高峰", notes)))
})

test_that("classify_ref_levels 覆盖全部 5 个类别变量", {
  refs <- classify_ref_levels()
  expect_setequal(refs$variable, c("time_slot", "date_type", "weather_f", "season_f", "yr_f"))
})

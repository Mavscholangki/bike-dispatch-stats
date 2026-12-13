# make_label 的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "constants.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "make_split.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "make_label.R"), local = FALSE)

test_that("阈值仅由训练集分位数算出，不受测试集极端值影响", {
  cnt_base <- c(10, 20, 30, 40, 50, 60, 70, 80, 100, 200)
  cnt_ext <- c(10, 20, 30, 40, 50, 60, 70, 80, 9999, 9999)
  sp <- c(rep("train", 8L), rep("test", 2L))

  r1 <- make_label(cnt_base, sp, quantile = HIGH_LOAD_QUANTILE)
  r2 <- make_label(cnt_ext, sp, quantile = HIGH_LOAD_QUANTILE)

  expect_equal(r1$threshold, r2$threshold)
  expect_equal(r1$threshold, as.numeric(stats::quantile(cnt_base[1:8], probs = HIGH_LOAD_QUANTILE, names = FALSE)))
})

test_that("标签取值为 0/1 整数且与阈值判定一致", {
  cnt <- seq(0, 100, by = 10)
  sp <- rep("train", length(cnt))
  res <- make_label(cnt, sp, quantile = HIGH_LOAD_QUANTILE)

  expect_type(res$label, "integer")
  expect_true(all(res$label %in% c(0L, 1L)))
  expect_equal(res$label, as.integer(cnt >= res$threshold))
  expect_equal(res$positive_rate, mean(res$label == 1L))
})

test_that("分位数递增时阈值单调不减、正例比例单调不增", {
  cnt <- c(1:100, 20, 40, 60, 80)
  sp <- c(rep("train", 100L), rep("test", 4L))
  qs <- c(0.10, 0.25, 0.50, 0.75, 0.90)

  outs <- lapply(qs, function(q) make_label(cnt, sp, quantile = q))
  thresholds <- vapply(outs, function(o) o$threshold, numeric(1))
  rates <- vapply(outs, function(o) o$positive_rate, numeric(1))

  expect_true(all(diff(thresholds) >= 0))
  expect_true(all(diff(rates) <= 0))
  expect_true(all(rates >= 0 & rates <= 1))
})

test_that("在真实数据上正例比例符合高负荷分位预期", {
  raw <- read.csv(
    file.path(testthat::test_path(), "..", "..", "data", "raw", "hour.csv"),
    stringsAsFactors = FALSE
  )
  raw$dteday <- as.Date(raw$dteday)
  sp <- make_split(raw$dteday, method = SPLIT_METHOD, seed = SPLIT_SEED)
  row_split <- sp$split[match(raw$dteday, sp$dteday)]

  res <- make_label(raw$cnt, row_split, quantile = HIGH_LOAD_QUANTILE)
  expect_equal(res$positive_rate, mean(res$label == 1L))
  expect_gt(res$positive_rate, 0.20)
  expect_lt(res$positive_rate, 0.30)
})

test_that("非法输入按预期报错", {
  expect_error(make_label(numeric(0), character(0), 0.75), "非空")
  expect_error(make_label(c(1, NA), c("train", "test"), 0.75), "缺失")
  expect_error(make_label(c(-1, 2), c("train", "test"), 0.75), "不能为负")
  expect_error(make_label(c(1, 2), c("train"), 0.75), "等长")
  expect_error(make_label(c(1, 2), c("train", "valid"), 0.75), "只能取 train 或 test")
  expect_error(make_label(c(1, 2), c("test", "test"), 0.75), "训练集")
  expect_error(make_label(c(1, 2), c("train", "test"), 1.5), "0 到 1 之间")
})

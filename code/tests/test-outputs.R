# outputs 产物契约与模型存盘的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "outputs.R"), local = FALSE)

set.seed(42L)

fake_predictions <- function(n = 20) {
  data.frame(
    model = rep(c("regress_registered", "regress_casual"), each = n / 2),
    split = "test",
    dteday = rep(as.Date("2012-06-01") + 0:9, each = 2),
    hr = rep(8:9, times = 10),
    pred = runif(n, 10, 200),
    lower = 0,
    upper = 0,
    actual = runif(n, 10, 200),
    stringsAsFactors = FALSE
  ) |>
    transform(lower = pred * 0.8, upper = pred * 1.2)
}

fake_scores <- function(n = 20) {
  data.frame(
    model = rep(c("classify_lr", "classify_nb"), each = n / 2),
    dteday = rep(as.Date("2012-06-01") + 0:9, each = 2),
    hr = rep(8:9, times = 10),
    prob = runif(n),
    label = rep(c(0L, 1L), times = n / 2),
    stringsAsFactors = FALSE
  )
}

test_that("合规的 predictions 通过契约断言", {
  expect_invisible(assert_predictions(fake_predictions()))
})

test_that("合规的 scores 通过契约断言", {
  expect_invisible(assert_scores(fake_scores()))
})

test_that("predictions 缺列报错", {
  x <- fake_predictions()
  x$actual <- NULL
  expect_error(assert_predictions(x), "缺列")
})

test_that("predictions 多出未约定的列报错", {
  x <- fake_predictions()
  x$extra <- 1
  expect_error(assert_predictions(x), "未约定的列")
})

test_that("predictions 的 split 取值非法报错", {
  x <- fake_predictions()
  x$split[1] <- "valid"
  expect_error(assert_predictions(x), "split 只能取 train 或 test")
})

test_that("predictions 不满足 lower <= pred <= upper 报错", {
  x <- fake_predictions()
  x$lower[1] <- x$pred[1] + 1
  expect_error(assert_predictions(x), "lower <= pred <= upper")
})

test_that("scores 的 prob 越界报错", {
  x <- fake_scores()
  x$prob[1] <- 1.5
  expect_error(assert_scores(x), "0 到 1 之间")
})

test_that("scores 的 label 非法取值报错", {
  x <- fake_scores()
  x$label[1] <- 2
  expect_error(assert_scores(x), "label 只能取 0 或 1")
})

test_that("save_model 剥壳后小于 100 KB 且 predict 结果一致", {
  m <- glm(mpg ~ wt + hp, data = mtcars, family = gaussian())
  path <- file.path(tempdir(), "test_model.rds")
  save_model(m, path)

  expect_lt(file.size(path), 100 * 1024)

  stripped <- load_model(path)
  expect_null(stripped$data)
  expect_null(stripped$model)
  expect_null(stripped$fitted.values)
  expect_null(stripped$residuals)

  expect_equal(predict(stripped, mtcars), predict(m, mtcars), tolerance = 1e-8)
})

test_that("save_model 压缩 qr 后秩亏 lm 仍能 predict", {
  set.seed(1L)
  d <- data.frame(
    y = rnorm(100),
    x1 = 1,
    x2 = rnorm(100),
    f = factor(sample(c("a", "b", "c"), 100, replace = TRUE))
  )
  m <- lm(y ~ x1 + x2 + f, data = d)
  path <- file.path(tempdir(), "test_rank_deficient.rds")
  save_model(m, path)

  stripped <- load_model(path)
  expect_lt(file.size(path), 100 * 1024)
  expect_equal(
    suppressWarnings(predict(stripped, d[1:5, ])),
    suppressWarnings(predict(m, d[1:5, ])),
    tolerance = 1e-8
  )
})

test_that("load_model 对不存在的文件报错", {
  expect_error(load_model(file.path(tempdir(), "no_such_model.rds")), "不存在")
})

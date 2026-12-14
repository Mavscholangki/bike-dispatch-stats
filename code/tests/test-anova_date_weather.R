# anova_date_weather 的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "anova_date_weather.R"), local = FALSE)

make_data <- function() {
  set.seed(1)
  d <- expand.grid(
    date_type = factor(c("普通工作日", "周末")),
    weathersit = factor(c("1", "2")),
    rep = 1:40
  )
  d$cnt <- 100 +
    50 * (d$date_type == "周末") +
    30 * (d$weathersit == "2") +
    20 * (d$date_type == "周末" & d$weathersit == "2") +
    stats::rnorm(nrow(d))
  d
}

test_that("输出两种响应尺度的固定列", {
  res <- anova_date_weather(make_data())

  expect_named(res, c("response", "term", "df", "sumsq", "meansq", "F",
                      "p_value", "partial_eta_sq"))
  expect_equal(unique(res$response), c("log1p(cnt)", "cnt"))
  expect_true(all(c("date_type", "weathersit", "date_type:weathersit", "Residuals") %in% res$term))
})

test_that("主效应与交互项的自由度正确", {
  res <- anova_date_weather(make_data())
  log <- res[res$response == "log1p(cnt)", ]

  expect_equal(log$df[log$term == "date_type"], 1L)
  expect_equal(log$df[log$term == "weathersit"], 1L)
  expect_equal(log$df[log$term == "date_type:weathersit"], 1L)
})

test_that("构造的强效应被判为显著", {
  res <- anova_date_weather(make_data())
  terms <- res[res$term != "Residuals", ]

  expect_true(all(terms$p_value < 0.01))
  expect_true(all(terms$F > 1))
})

test_that("残差行的 F 与 p 为空", {
  res <- anova_date_weather(make_data())
  res <- res[res$term == "Residuals", ]

  expect_true(all(is.na(res$F)))
  expect_true(all(is.na(res$p_value)))
})

test_that("缺列与类型错误会报错", {
  d <- make_data()
  expect_error(anova_date_weather(d[, c("date_type", "cnt")]), "缺列")
  expect_error(anova_date_weather(transform(d, date_type = as.character(date_type))), "必须是因子")
  expect_error(anova_date_weather(transform(d, weathersit = as.character(weathersit))), "必须是因子")
})

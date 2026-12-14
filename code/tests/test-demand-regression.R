# 需求回归（注册用户与临时用户）的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "constants.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "contract.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "make_split.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "outputs.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "fit_demand.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "fit_registered.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "fit_casual.R"), local = FALSE)

# 构造小时级建模数据：两年 × 每月 8 天 × 24 小时。
# 每月前 4 天进训练集、后 4 天进测试集，两边的日期类型都覆盖四个水平；
# 年份、月份与时段在两边也完整，避免设计矩阵秩亏。
make_demand_test_data <- function(seed = 42L) {
  set.seed(seed)

  grid <- expand.grid(yr = 0:1, mnth = 1:12, block = 1:8)
  grid$day <- c(3L, 9L, 15L, 21L, 4L, 10L, 16L, 22L)[grid$block]
  grid$date <- as.Date(sprintf(
    "%d-%02d-%02d", 2011L + grid$yr, grid$mnth, grid$day
  ))
  grid$date_type <- factor(
    DATE_TYPES[((grid$block - 1L) %% length(DATE_TYPES)) + 1L],
    levels = DATE_TYPES
  )

  do.call(rbind, lapply(seq_len(nrow(grid)), function(i) {
    temp_c <- seq(-5, 30, length.out = 24) + stats::rnorm(24, 0, 1)
    hum_pct <- pmin(100, pmax(0,
      60 + 20 * sin(seq(0, 2 * pi, length.out = 24)) + stats::rnorm(24, 0, 5)
    ))
    windspeed <- pmax(0, 10 + stats::rnorm(24, 0, 3))

    base <- 20 + 15 * sin((0:23) / 24 * 2 * pi) +
      0.6 * temp_c - 0.02 * temp_c^2 + 0.1 * hum_pct - 0.1 * windspeed
    casual <- as.integer(pmax(0, round(0.25 * base + stats::rpois(24, 2))))
    registered <- as.integer(pmax(0, round(base + stats::rpois(24, 5))))

    data.frame(
      dteday = grid$date[i],
      yr = grid$yr[i],
      mnth = grid$mnth[i],
      hr = 0:23,
      date_type = grid$date_type[i],
      season = ((grid$mnth[i] - 1L) %/% 3L) + 1L,
      weathersit = ((0:23) %% 3L) + 1L,
      temp_c = temp_c,
      atemp_c = temp_c - 1,
      hum_pct = hum_pct,
      windspeed = windspeed,
      casual = casual,
      registered = registered,
      cnt = casual + registered,
      stringsAsFactors = FALSE
    )
  }))
}

demand_train_test <- function() {
  d <- make_demand_test_data()
  day <- as.integer(format(d$dteday, "%d"))
  list(
    train = d[day %in% c(3L, 9L, 15L, 21L), , drop = FALSE],
    test = d[day %in% c(4L, 10L, 16L, 22L), , drop = FALSE]
  )
}

fit_target <- function(target, train) {
  if (identical(target, "registered")) fit_registered(train) else fit_casual(train)
}

test_that("构造的数据通过 hour_clean 契约断言", {
  d <- make_demand_test_data()
  expect_invisible(assert_hour_clean(d))
  expect_true(all(DATE_TYPES %in% as.character(d$date_type)))
  expect_equal(sort(unique(d$mnth)), 1:12)
  expect_equal(sort(unique(d$hr)), 0:23)
})

test_that("特征列齐全，气温二次项正确，因子水平完整", {
  d <- make_demand_test_data()
  f <- build_demand_features(d)

  expect_named(f, c(
    "yr", "mnth", "hr", "date_type", "weathersit",
    "temp_c", "temp_c_sq", "hum_pct", "windspeed"
  ))
  expect_equal(f$temp_c_sq, f$temp_c^2)
  expect_true(is.factor(f$weathersit))
  expect_equal(levels(f$weathersit), as.character(1:3))
  expect_true(is.factor(f$mnth))
  expect_equal(levels(f$mnth), as.character(1:12))
  expect_true(is.factor(f$hr))
  expect_equal(levels(f$hr), as.character(0:23))
  expect_true(is.factor(f$date_type))
  expect_equal(levels(f$date_type), DATE_TYPES)
})

test_that("预测值从 log1p 尺度正确反变换回原尺度", {
  d <- make_demand_test_data()
  d$registered <- 100L
  d$casual <- 20L
  d$cnt <- d$registered + d$casual

  day <- as.integer(format(d$dteday, "%d"))
  train <- d[day %in% c(3L, 9L, 15L, 21L), , drop = FALSE]
  test <- d[day %in% c(4L, 10L, 16L, 22L), , drop = FALSE]

  for (target in DEMAND_TARGETS) {
    expected <- if (identical(target, "registered")) 100 else 20
    model <- fit_target(target, train)
    pred <- predict_demand(model, test)
    expect_equal(pred$pred, rep(expected, nrow(test)), tolerance = 1e-6)
  }
})

test_that("两个目标都能在训练集拟合，并在测试集输出非负预测与有序区间", {
  parts <- demand_train_test()

  for (target in DEMAND_TARGETS) {
    model <- fit_target(target, parts$train)
    pred <- predict_demand(model, parts$test)

    expect_equal(nrow(pred), nrow(parts$test))
    expect_true(all(is.finite(pred$pred)))
    expect_true(all(pred$pred >= 0))
    expect_true(all(pred$lower >= 0))
    expect_true(all(pred$upper >= 0))
    expect_true(all(pred$lower <= pred$pred & pred$pred <= pred$upper))
  }
})

test_that("两个目标的 predictions 都通过契约断言", {
  parts <- demand_train_test()

  for (target in DEMAND_TARGETS) {
    model <- fit_target(target, parts$train)
    pred <- predict_demand(model, parts$test)
    rows <- demand_predictions(
      target, "test", parts$test, parts$test[[target]], pred
    )

    expect_identical(names(rows), PREDICTIONS_COLS)
    expect_invisible(assert_predictions(rows))
    expect_equal(unique(rows$model), target)
    expect_equal(unique(rows$split), "test")
  }
})

test_that("save_model 剥壳后 predict 与原模型一致且文件小于 100 KB", {
  parts <- demand_train_test()

  for (target in DEMAND_TARGETS) {
    model <- fit_target(target, parts$train)
    path <- file.path(tempdir(), paste0("demand_", target, ".rds"))
    save_model(model, path)

    expect_lt(file.size(path), 100 * 1024)

    stripped <- load_model(path)
    expect_null(stripped$data)
    expect_null(stripped$model)
    expect_null(stripped$fitted.values)
    expect_null(stripped$residuals)
    expect_null(stripped$effects)
    # qr 压缩成 predict() 需要的 R 矩阵，不再随样本量膨胀。
    expect_s3_class(stripped$qr, "qr")

    newdata <- build_demand_features(parts$test)
    expect_equal(
      stats::predict(stripped, newdata),
      stats::predict(model, newdata),
      tolerance = 1e-8
    )
  }
})

test_that("metrics 在原尺度上按 RMSE 与 MAE 计算", {
  actual <- c(0, 10, 20, 30)
  pred <- c(0, 8, 25, 24)
  m <- demand_metrics(actual, pred)

  expect_equal(m$rmse, sqrt(mean((actual - pred)^2)))
  expect_equal(m$mae, mean(abs(actual - pred)))

  row <- demand_metric_row("registered", "test", actual, pred)
  expect_identical(names(row), METRICS_COLS)
  expect_equal(row$rmse, m$rmse)
  expect_equal(row$mae, m$mae)
})

test_that("match_split 按天把划分匹配到每一行", {
  d <- make_demand_test_data()
  sp <- make_split(d$dteday, method = SPLIT_METHOD, seed = SPLIT_SEED)
  row_split <- match_split(d, sp)

  expect_length(row_split, nrow(d))
  expect_true(all(row_split %in% c("train", "test")))
  expect_equal(
    row_split[1],
    sp$split[match(d$dteday[1], sp$dteday)]
  )
})

test_that("upsert_predictions 合并两个模型并替换同一模型的旧行", {
  parts <- demand_train_test()
  path <- file.path(tempdir(), "demand_predictions.csv")
  if (file.exists(path)) unlink(path)

  rows <- list()
  for (target in DEMAND_TARGETS) {
    model <- fit_target(target, parts$train)
    pred <- predict_demand(model, parts$test)
    rows[[target]] <- demand_predictions(
      target, "test", parts$test, parts$test[[target]], pred
    )
  }

  upsert_predictions(path, rows$registered)
  upsert_predictions(path, rows$casual)

  got <- utils::read.csv(path, stringsAsFactors = FALSE)
  got$dteday <- as.Date(got$dteday)
  expect_identical(names(got), PREDICTIONS_COLS)
  expect_setequal(unique(got$model), DEMAND_TARGETS)
  expect_equal(nrow(got), nrow(rows$registered) + nrow(rows$casual))
  expect_invisible(assert_predictions(got))

  upsert_predictions(path, rows$registered)
  again <- utils::read.csv(path, stringsAsFactors = FALSE)
  expect_equal(nrow(again), nrow(got))
  expect_equal(sum(again$model == "registered"), nrow(rows$registered))
})

test_that("upsert_metrics 合并两个模型并替换同一模型的旧行", {
  path <- file.path(tempdir(), "demand_metrics.csv")
  if (file.exists(path)) unlink(path)

  upsert_metrics(path, data.frame(
    model = "registered", split = "test", rmse = 10, mae = 8,
    stringsAsFactors = FALSE
  ))
  upsert_metrics(path, data.frame(
    model = "casual", split = "test", rmse = 5, mae = 4,
    stringsAsFactors = FALSE
  ))
  upsert_metrics(path, data.frame(
    model = "registered", split = "test", rmse = 9, mae = 7,
    stringsAsFactors = FALSE
  ))

  got <- utils::read.csv(path, stringsAsFactors = FALSE)
  expect_identical(names(got), METRICS_COLS)
  expect_setequal(got$model, DEMAND_TARGETS)
  expect_equal(nrow(got), 2L)
  expect_equal(got$rmse[got$model == "registered"], 9)
})

test_that("未知响应变量报错", {
  d <- make_demand_test_data()
  expect_error(fit_demand_model(d, "cnt"), "registered 或 casual")
})

test_that("weathersit 超出 1、2、3 报错", {
  d <- make_demand_test_data()
  d$weathersit[1] <- 4L
  expect_error(build_demand_features(d), "weathersit")
})

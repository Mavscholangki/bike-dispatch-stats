# 需求建模测试的共用合成数据。
#
# 两年 × 每月 8 天 × 24 小时；每月前 4 天进训练集、后 4 天进测试集，
# 两边的年份、月份、时段、日期类型与天气等级都覆盖完整，避免设计矩阵秩亏。
# 响应为泊松计数，供对数线性、泊松与模型选择测试共用。

make_model_test_data <- function(seed = 42L) {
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

    base <- pmax(
      0.5,
      20 + 15 * sin((0:23) / 24 * 2 * pi) +
        0.6 * temp_c - 0.02 * temp_c^2 + 0.1 * hum_pct - 0.1 * windspeed
    )
    registered <- as.integer(stats::rpois(24, base))
    casual <- as.integer(stats::rpois(24, pmax(0.1, 0.25 * base)))

    data.frame(
      dteday = grid$date[i],
      yr = grid$yr[i],
      mnth = grid$mnth[i],
      hr = 0:23,
      date_type = grid$date_type[i],
      season = ((grid$mnth[i] - 1L) %/% 3L) + 1L,
      # 天气在一天内随机但均衡取值，不能是 hr 或日期类型的确定函数，
      # 否则会与对应因子完全共线，导致系数被别名化。
      weathersit = sample(rep(1:3, length.out = 24)),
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

model_train_test <- function(d = make_model_test_data()) {
  day <- as.integer(format(d$dteday, "%d"))
  list(
    train = d[day %in% c(3L, 9L, 15L, 21L), , drop = FALSE],
    test = d[day %in% c(4L, 10L, 16L, 22L), , drop = FALSE]
  )
}

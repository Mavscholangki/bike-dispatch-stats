# 注册用户与临时用户需求回归的共用设定。
#
# 两个目标共用同一套特征、同一套训练/测试划分与同一套预测/指标口径，
# 只有响应变量不同。依赖 code/R/constants.R 中的 DATE_TYPES；
# 写 predictions.csv 时依赖 code/R/outputs.R 中的契约与列名。

DEMAND_TARGETS <- c("registered", "casual")

DEMAND_FEATURE_COLS <- c(
  "yr", "mnth", "hr", "date_type", "weathersit", "temp_c", "hum_pct", "windspeed"
)

# 天气等级合并后只剩 1、2、3 三级（见 constants.R 的 WEATHER_MERGE）。
WEATHER_LEVELS <- 1:3

# 预测区间置信水平。区间在 log1p 尺度上算出，反变换后截断到 0。
DEMAND_PI_LEVEL <- 0.95

METRICS_COLS <- c("model", "split", "rmse", "mae")

# 构造需求回归的解释变量。
# 时段与月份用因子，保留完整水平，保证训练集与测试集的设计矩阵一致；
# 日期类型用 constants.R 中的 DATE_TYPES 作为水平。
build_demand_features <- function(d) {
  missing <- setdiff(DEMAND_FEATURE_COLS, names(d))
  if (length(missing) > 0) {
    stop("需求特征缺列：", paste(missing, collapse = ", "), call. = FALSE)
  }

  if (anyNA(d$yr) || !all(d$yr %in% c(0, 1))) {
    stop("yr 只能取 0 或 1", call. = FALSE)
  }
  if (anyNA(d$mnth) || any(d$mnth < 1 | d$mnth > 12)) {
    stop("mnth 必须在 1 到 12 之间", call. = FALSE)
  }
  if (anyNA(d$hr) || any(d$hr < 0 | d$hr > 23)) {
    stop("hr 必须在 0 到 23 之间", call. = FALSE)
  }

  date_type <- factor(d$date_type, levels = DATE_TYPES)
  if (anyNA(date_type)) {
    stop("date_type 存在未定义的水平", call. = FALSE)
  }

  if (anyNA(d$weathersit) || !all(d$weathersit %in% WEATHER_LEVELS)) {
    stop("weathersit 只能取 1、2、3", call. = FALSE)
  }
  weathersit <- factor(d$weathersit, levels = WEATHER_LEVELS)

  for (col in c("temp_c", "hum_pct", "windspeed")) {
    if (!is.numeric(d[[col]]) || anyNA(d[[col]])) {
      stop(col, " 必须是无缺失的数值", call. = FALSE)
    }
  }

  temp_c <- as.numeric(d$temp_c)
  data.frame(
    yr = as.numeric(d$yr),
    mnth = factor(d$mnth, levels = 1:12),
    hr = factor(d$hr, levels = 0:23),
    date_type = date_type,
    weathersit = weathersit,
    temp_c = temp_c,
    temp_c_sq = temp_c^2,
    hum_pct = as.numeric(d$hum_pct),
    windspeed = as.numeric(d$windspeed),
    stringsAsFactors = FALSE
  )
}

# 在训练集上拟合对数线性模型：响应 log1p(target)。
# 气温同时保留一次项与二次项，二次项由 build_demand_features() 构造。
fit_demand_model <- function(d, target) {
  if (!is.character(target) || length(target) != 1 || !target %in% DEMAND_TARGETS) {
    stop("target 只能是 registered 或 casual", call. = FALSE)
  }
  if (!target %in% names(d)) {
    stop("缺少响应列：", target, call. = FALSE)
  }

  y <- d[[target]]
  if (!is.numeric(y) || anyNA(y) || any(y < 0)) {
    stop("响应列 ", target, " 必须是无缺失的非负数值", call. = FALSE)
  }

  dat <- build_demand_features(d)
  dat[[target]] <- y

  # 公式环境固定到全局环境：否则 terms 会携带拟合函数的局部环境，
  # save_model() 剥壳后仍可能把训练数据一起序列化，模型文件会超过 100 KB。
  form <- stats::as.formula(
    paste0(
      "log1p(", target, ") ~ yr + mnth + temp_c + temp_c_sq + ",
      "hum_pct + windspeed + hr + date_type + weathersit + date_type:hr"
    ),
    env = globalenv()
  )
  stats::lm(form, data = dat)
}

# 在 log1p 尺度上取预测区间，再用 expm1 反变换回原尺度。
# 三个分位数同时截断到 0：expm1 单调，截断不破坏 lower <= pred <= upper。
predict_demand <- function(model, d, level = DEMAND_PI_LEVEL) {
  if (!inherits(model, "lm")) {
    stop("model 必须是 lm 对象", call. = FALSE)
  }

  newdata <- build_demand_features(d)
  pi <- stats::predict(model, newdata = newdata, interval = "prediction", level = level)

  data.frame(
    pred = pmax(0, expm1(pi[, "fit"])),
    lower = pmax(0, expm1(pi[, "lwr"])),
    upper = pmax(0, expm1(pi[, "upr"])),
    stringsAsFactors = FALSE
  )
}

# 原尺度上的测试集指标。
demand_metrics <- function(actual, pred) {
  if (!is.numeric(actual) || !is.numeric(pred)) {
    stop("actual 与 pred 必须是数值向量", call. = FALSE)
  }
  if (length(actual) != length(pred)) {
    stop("actual 与 pred 长度不一致", call. = FALSE)
  }
  if (anyNA(actual) || anyNA(pred)) {
    stop("actual 或 pred 存在缺失", call. = FALSE)
  }

  err <- actual - pred
  data.frame(
    rmse = sqrt(mean(err^2)),
    mae = mean(abs(err)),
    stringsAsFactors = FALSE
  )
}

# 把日期划分按天匹配到每一行，避免在脚本里重复写 match()。
match_split <- function(d, split) {
  idx <- match(as.Date(d$dteday), as.Date(split$dteday))
  if (anyNA(idx)) {
    stop("划分未覆盖全部日期", call. = FALSE)
  }
  split$split[idx]
}

# 组装一行模型的 predictions 记录，列顺序与 PREDICTIONS_COLS 一致。
demand_predictions <- function(model_name, split_name, d, actual, pred) {
  if (!is.character(model_name) || length(model_name) != 1 || !nzchar(model_name)) {
    stop("model_name 必须是非空字符", call. = FALSE)
  }
  if (!split_name %in% c("train", "test")) {
    stop("split_name 只能取 train 或 test", call. = FALSE)
  }
  if (nrow(d) != nrow(pred)) {
    stop("d 与 pred 行数不一致", call. = FALSE)
  }

  data.frame(
    model = rep(model_name, nrow(d)),
    split = rep(split_name, nrow(d)),
    dteday = as.Date(d$dteday),
    hr = as.integer(d$hr),
    pred = pred$pred,
    lower = pred$lower,
    upper = pred$upper,
    actual = as.numeric(actual),
    stringsAsFactors = FALSE
  )
}

# 组装一行 metrics 记录。
demand_metric_row <- function(model_name, split_name, actual, pred) {
  if (!split_name %in% c("train", "test")) {
    stop("split_name 只能取 train 或 test", call. = FALSE)
  }
  m <- demand_metrics(actual, pred)
  data.frame(
    model = model_name,
    split = split_name,
    rmse = m$rmse,
    mae = m$mae,
    stringsAsFactors = FALSE
  )
}

# 写入/更新 predictions.csv：同一模型重跑时替换旧行，保留另一模型的行。
upsert_predictions <- function(path, rows) {
  if (!exists("assert_predictions", mode = "function") ||
      !exists("PREDICTIONS_COLS")) {
    stop("写 predictions.csv 需要先 source code/R/outputs.R", call. = FALSE)
  }
  if (!is.data.frame(rows) || nrow(rows) == 0) {
    stop("rows 必须是非空 data.frame", call. = FALSE)
  }
  if (length(unique(rows$model)) != 1) {
    stop("每次只能写入一个模型的预测", call. = FALSE)
  }

  rows <- rows[, PREDICTIONS_COLS, drop = FALSE]
  assert_predictions(rows)

  if (file.exists(path)) {
    old <- utils::read.csv(path, stringsAsFactors = FALSE)
    old$dteday <- as.Date(old$dteday)
    old <- old[old$model != rows$model[1], , drop = FALSE]
    rows <- rbind(old[, PREDICTIONS_COLS, drop = FALSE], rows)
  }

  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(rows, path, row.names = FALSE)
  invisible(rows)
}

# 写入/更新 metrics.csv：同一模型重跑时替换旧行，保留另一模型的行。
upsert_metrics <- function(path, rows) {
  if (!is.data.frame(rows) || nrow(rows) == 0) {
    stop("rows 必须是非空 data.frame", call. = FALSE)
  }
  missing <- setdiff(METRICS_COLS, names(rows))
  if (length(missing) > 0) {
    stop("metrics 缺列：", paste(missing, collapse = ", "), call. = FALSE)
  }
  if (length(unique(rows$model)) != 1) {
    stop("每次只能写入一个模型的指标", call. = FALSE)
  }

  rows <- rows[, METRICS_COLS, drop = FALSE]

  if (file.exists(path)) {
    old <- utils::read.csv(path, stringsAsFactors = FALSE)
    old <- old[old$model != rows$model[1], , drop = FALSE]
    rows <- rbind(old[, METRICS_COLS, drop = FALSE], rows)
  }

  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(rows, path, row.names = FALSE)
  invisible(rows)
}

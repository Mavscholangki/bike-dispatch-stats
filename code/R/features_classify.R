# 分类预警模型（逻辑回归、朴素贝叶斯）共用的特征构造。
# 依赖 code/R/constants.R 中的 DATE_TYPES。

TIME_SLOTS <- c("日间", "深夜", "早高峰", "晚高峰", "晚间")
CLASSIFY_WEATHER_LABELS <- c("晴", "雾阴", "雨雪")
CLASSIFY_SEASON_LABELS <- c("冬", "春", "夏", "秋")
CLASSIFY_YR_LABELS <- c("2011", "2012")
NONWORK_DATE_TYPES <- c("周末", "全民节假日")

CLASSIFY_INPUT_COLS <- c(
  "yr", "hr", "date_type", "season", "weathersit",
  "temp_c", "hum_pct", "windspeed"
)

CLASSIFY_FEATURE_COLS <- c(
  "time_slot", "date_type", "weather_f", "season_f", "yr_f",
  "temp_c", "hum_pct", "windspeed",
  "nonwork_morning", "nonwork_daytime", "nonwork_evening"
)

# 将 0–23 小时映射为 5 档业务时段因子（以「日间」为参照水平）。
make_time_slot <- function(hr) {
  if (!is.numeric(hr) || length(hr) == 0L) {
    stop("hr 必须是非空数值向量", call. = FALSE)
  }
  if (anyNA(hr) || any(hr < 0 | hr > 23 | hr != floor(hr))) {
    stop("hr 必须是 0 到 23 之间的整数", call. = FALSE)
  }

  hr_int <- as.integer(hr)
  slot <- rep("深夜", length(hr_int))
  slot[hr_int %in% 7:9] <- "早高峰"
  slot[hr_int %in% 10:15] <- "日间"
  slot[hr_int %in% 16:19] <- "晚高峰"
  slot[hr_int %in% 20:22] <- "晚间"

  factor(slot, levels = TIME_SLOTS)
}

# 从清洗后数据构造分类特征矩阵，与输入行一一对应，无缺失值。
features_classify <- function(d) {
  if (!is.data.frame(d) || nrow(d) == 0L) {
    stop("输入必须是非空 data.frame", call. = FALSE)
  }

  missing <- setdiff(CLASSIFY_INPUT_COLS, names(d))
  if (length(missing) > 0L) {
    stop("分类特征缺列：", paste(missing, collapse = ", "), call. = FALSE)
  }

  if (anyNA(d$yr) || !all(d$yr %in% c(0, 1))) {
    stop("yr 只能取 0 或 1", call. = FALSE)
  }
  if (anyNA(d$season) || !all(d$season %in% 1:4)) {
    stop("season 只能取 1 到 4", call. = FALSE)
  }
  if (anyNA(d$weathersit) || !all(d$weathersit %in% 1:3)) {
    stop("weathersit 只能取 1 到 3", call. = FALSE)
  }

  date_type <- factor(as.character(d$date_type), levels = DATE_TYPES)
  if (anyNA(date_type)) {
    stop("date_type 存在缺失或未定义的水平", call. = FALSE)
  }

  for (col in c("temp_c", "hum_pct", "windspeed")) {
    if (!is.numeric(d[[col]]) || anyNA(d[[col]])) {
      stop(col, " 必须是无缺失的数值", call. = FALSE)
    }
  }
  if (any(d$hum_pct < 0 | d$hum_pct > 100)) {
    stop("hum_pct 必须在 0 到 100 之间", call. = FALSE)
  }
  if (any(d$windspeed < 0)) {
    stop("windspeed 不能为负", call. = FALSE)
  }

  time_slot <- make_time_slot(d$hr)
  weather_f <- factor(as.integer(d$weathersit), levels = 1:3, labels = CLASSIFY_WEATHER_LABELS)
  season_f <- factor(as.integer(d$season), levels = 1:4, labels = CLASSIFY_SEASON_LABELS)
  yr_f <- factor(as.integer(d$yr), levels = c(0L, 1L), labels = CLASSIFY_YR_LABELS)

  nonwork <- as.character(date_type) %in% NONWORK_DATE_TYPES

  out <- data.frame(
    time_slot = time_slot,
    date_type = date_type,
    weather_f = weather_f,
    season_f = season_f,
    yr_f = yr_f,
    temp_c = as.numeric(d$temp_c),
    hum_pct = as.numeric(d$hum_pct),
    windspeed = as.numeric(d$windspeed),
    nonwork_morning = as.integer(nonwork & time_slot == "早高峰"),
    nonwork_daytime = as.integer(nonwork & time_slot == "日间"),
    nonwork_evening = as.integer(nonwork & time_slot == "晚高峰"),
    stringsAsFactors = FALSE
  )
  rownames(out) <- NULL
  out
}

# 校验分类特征矩阵结构。
assert_classify_features <- function(x) {
  if (!is.data.frame(x)) stop("分类特征必须是 data.frame", call. = FALSE)

  missing <- setdiff(CLASSIFY_FEATURE_COLS, names(x))
  if (length(missing) > 0L) {
    stop("分类特征缺列：", paste(missing, collapse = ", "), call. = FALSE)
  }
  extra <- setdiff(names(x), CLASSIFY_FEATURE_COLS)
  if (length(extra) > 0L) {
    stop("分类特征存在未约定的列：", paste(extra, collapse = ", "), call. = FALSE)
  }

  if (anyNA(x)) {
    stop("分类特征存在缺失值", call. = FALSE)
  }

  expected_levels <- list(
    time_slot = TIME_SLOTS,
    date_type = DATE_TYPES,
    weather_f = CLASSIFY_WEATHER_LABELS,
    season_f = CLASSIFY_SEASON_LABELS,
    yr_f = CLASSIFY_YR_LABELS
  )
  for (col in names(expected_levels)) {
    if (!is.factor(x[[col]]) || !identical(levels(x[[col]]), expected_levels[[col]])) {
      stop(col, " 必须是约定水平的因子", call. = FALSE)
    }
  }

  invisible(TRUE)
}

# 跨模块的数据契约：把结构要求写成可执行断言。
#
# 依赖 code/R/constants.R 中的 DATE_TYPES，使用前先 source constants.R。
# 断言只检查性质（列、取值域、唯一性、覆盖），不检查具体分配，
# 因此换划分方法或换种子都不会让契约失效。

if (!exists("DATE_TYPES", inherits = TRUE)) {
  stop("contract.R 依赖 code/R/constants.R 中的 DATE_TYPES，请先 source constants.R",
       call. = FALSE)
}

HOUR_CLEAN_COLS <- c(
  "dteday", "yr", "mnth", "hr", "date_type", "season", "weathersit",
  "temp_c", "atemp_c", "hum_pct", "windspeed", "casual", "registered", "cnt"
)

SPLIT_COLS <- c("dteday", "split")

assert_hour_clean <- function(x) {
  if (!is.data.frame(x)) stop("hour_clean 必须是 data.frame", call. = FALSE)

  missing_cols <- setdiff(HOUR_CLEAN_COLS, names(x))
  if (length(missing_cols) > 0) {
    stop("hour_clean 缺列：", paste(missing_cols, collapse = ", "), call. = FALSE)
  }
  extra_cols <- setdiff(names(x), HOUR_CLEAN_COLS)
  if (length(extra_cols) > 0) {
    stop("hour_clean 存在未约定的列：", paste(extra_cols, collapse = ", "), call. = FALSE)
  }

  if (!inherits(x$dteday, "Date")) stop("dteday 必须是 Date", call. = FALSE)
  if (anyNA(x$dteday)) stop("dteday 存在缺失", call. = FALSE)

  if (anyNA(x$hr) || any(x$hr < 0 | x$hr > 23)) {
    stop("hr 必须在 0 到 23 之间", call. = FALSE)
  }
  if (anyNA(x$yr) || !all(x$yr %in% c(0, 1))) {
    stop("yr 只能取 0 或 1", call. = FALSE)
  }
  if (anyNA(x$mnth) || any(x$mnth < 1 | x$mnth > 12)) {
    stop("mnth 必须在 1 到 12 之间", call. = FALSE)
  }
  if (anyNA(x$season) || !all(x$season %in% 1:4)) {
    stop("season 只能取 1 到 4", call. = FALSE)
  }
  if (anyNA(x$weathersit) || !all(x$weathersit %in% 1:3)) {
    stop("weathersit 只能取 1 到 3", call. = FALSE)
  }

  if (!is.factor(x$date_type)) stop("date_type 必须是因子", call. = FALSE)
  if (anyNA(x$date_type)) stop("date_type 存在缺失", call. = FALSE)
  bad_levels <- setdiff(levels(x$date_type), DATE_TYPES)
  if (length(bad_levels) > 0) {
    stop("date_type 存在未定义的水平：", paste(bad_levels, collapse = ", "), call. = FALSE)
  }

  for (col in c("temp_c", "atemp_c", "hum_pct", "windspeed")) {
    if (!is.numeric(x[[col]])) stop(col, " 必须是数值", call. = FALSE)
    if (anyNA(x[[col]])) stop(col, " 存在缺失", call. = FALSE)
  }
  if (any(x$hum_pct < 0 | x$hum_pct > 100)) {
    stop("hum_pct 必须在 0 到 100 之间", call. = FALSE)
  }
  if (any(x$windspeed < 0)) stop("windspeed 不能为负", call. = FALSE)

  for (col in c("casual", "registered", "cnt")) {
    if (!is.numeric(x[[col]])) stop(col, " 必须是数值", call. = FALSE)
    if (anyNA(x[[col]])) stop(col, " 存在缺失", call. = FALSE)
    if (any(x[[col]] < 0)) stop(col, " 不能为负", call. = FALSE)
  }
  if (any(x$cnt != x$casual + x$registered)) {
    stop("cnt 必须等于 casual + registered", call. = FALSE)
  }

  if (anyDuplicated(paste(x$dteday, x$hr)) > 0) {
    stop("存在重复的日期与小时组合", call. = FALSE)
  }

  invisible(TRUE)
}

assert_split <- function(x, dates) {
  if (!is.data.frame(x)) stop("split 必须是 data.frame", call. = FALSE)

  missing_cols <- setdiff(SPLIT_COLS, names(x))
  if (length(missing_cols) > 0) {
    stop("split 缺列：", paste(missing_cols, collapse = ", "), call. = FALSE)
  }

  if (!inherits(x$dteday, "Date")) stop("split 的 dteday 必须是 Date", call. = FALSE)
  if (anyNA(x$dteday)) stop("split 的 dteday 存在缺失", call. = FALSE)
  if (!all(x$split %in% c("train", "test"))) {
    stop("split 只能取 train 或 test", call. = FALSE)
  }
  if (!all(c("train", "test") %in% x$split)) {
    stop("split 必须同时包含 train 与 test", call. = FALSE)
  }
  if (anyDuplicated(x$dteday) > 0) stop("split 中日期重复", call. = FALSE)

  dates <- as.Date(dates)
  if (!setequal(x$dteday, dates)) stop("split 未覆盖全部日期", call. = FALSE)

  month <- format(x$dteday, "%Y-%m")
  if (any(table(month, x$split) == 0)) {
    stop("有月份只出现在一个集合里", call. = FALSE)
  }

  invisible(TRUE)
}

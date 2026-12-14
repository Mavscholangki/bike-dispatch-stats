# 把原始记录清洗成建模输入。
# 依赖 constants.R、contract.R、restore_units.R、merge_weather.R、classify_date.R。

RAW_COLS <- c(
  "dteday", "yr", "mnth", "hr", "season", "weathersit",
  "temp", "atemp", "hum", "windspeed", "casual", "registered", "cnt"
)

clean_hour <- function(x) {
  missing <- setdiff(RAW_COLS, names(x))
  if (length(missing) > 0) {
    stop("原始数据缺列：", paste(missing, collapse = ", "), call. = FALSE)
  }

  x$dteday <- as.Date(x$dteday)
  x <- restore_units(x)
  x <- merge_weather(x)
  x$date_type <- classify_date(x$dteday)

  out <- x[, HOUR_CLEAN_COLS, drop = FALSE]
  assert_hour_clean(out)
  out
}

# 把归一化的气象字段还原成可解释单位。
# 依赖 code/R/constants.R 中的量纲常量。

restore_units <- function(x) {
  required <- c("temp", "atemp", "hum", "windspeed")
  missing <- setdiff(required, names(x))
  if (length(missing) > 0) {
    stop("缺列：", paste(missing, collapse = ", "), call. = FALSE)
  }

  out <- x
  out$temp_c <- x$temp * diff(TEMP_RANGE) + TEMP_RANGE[["min"]]
  out$atemp_c <- x$atemp * diff(ATEMP_RANGE) + ATEMP_RANGE[["min"]]
  out$hum_pct <- x$hum * HUM_PCT_MAX
  out$windspeed <- x$windspeed * WINDSPEED_MAX
  out$temp <- NULL
  out$atemp <- NULL
  out$hum <- NULL
  out
}

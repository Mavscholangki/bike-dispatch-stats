# 把样本极少的天气等级并入次一级。
# 依赖 code/R/constants.R 中的 WEATHER_MERGE。

merge_weather <- function(x) {
  if (!"weathersit" %in% names(x)) {
    stop("缺列：weathersit", call. = FALSE)
  }

  out <- x
  key <- as.character(out$weathersit)
  hit <- key %in% names(WEATHER_MERGE)
  out$weathersit[hit] <- WEATHER_MERGE[key[hit]]
  out$weathersit <- as.integer(out$weathersit)
  out
}

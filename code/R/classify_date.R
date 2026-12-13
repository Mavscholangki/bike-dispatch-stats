# 把日期分为普通工作日、部分放假日、全民节假日与周末。
# 依赖 code/R/constants.R 中的日期常量。

classify_date <- function(dteday) {
  dteday <- as.Date(dteday)
  if (anyNA(dteday)) stop("dteday 存在缺失", call. = FALSE)

  out <- rep("普通工作日", length(dteday))
  out[dteday %in% PARTIAL_HOLIDAYS] <- "部分放假日"
  out[dteday %in% FULL_HOLIDAYS] <- "全民节假日"
  out[as.integer(format(dteday, "%u")) >= 6L] <- "周末"

  factor(out, levels = DATE_TYPES)
}

# 把逐小时记录对齐到完整时间轴，返回缺失的日期与小时。

find_missing_hours <- function(dteday, hr, from = min(dteday), to = max(dteday)) {
  dteday <- as.Date(dteday)
  if (length(dteday) == 0) stop("没有观测记录", call. = FALSE)

  from <- as.Date(from)
  to <- as.Date(to)
  if (from > to) stop("起始日期晚于结束日期", call. = FALSE)

  dates <- seq(from, to, by = "day")
  full <- data.frame(
    dteday = rep(dates, each = 24L),
    hr = rep(0:23, times = length(dates))
  )

  observed <- paste(dteday, as.integer(hr))
  missing <- full[!paste(full$dteday, full$hr) %in% observed, , drop = FALSE]
  rownames(missing) <- NULL
  missing$hr <- as.integer(missing$hr)
  missing
}

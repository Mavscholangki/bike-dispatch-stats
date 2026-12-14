# 检测极端观测并给出处理判定。
#
# 三条规则：按小时分层的 IQR 上界、白天零租借、连续同值。
# 阈值取自 constants.R；输出列固定，供 outputs/outliers.csv 与画像页消费。

OUTLIER_COLS <- c("dteday", "hr", "cnt", "method", "statistic", "verdict", "reason")

find_outliers <- function(x) {
  required <- c("dteday", "hr", "cnt")
  missing <- setdiff(required, names(x))
  if (length(missing) > 0) {
    stop("缺列：", paste(missing, collapse = ", "), call. = FALSE)
  }
  if (nrow(x) == 0) stop("没有观测记录", call. = FALSE)
  if (anyNA(x$dteday) || anyNA(x$hr) || anyNA(x$cnt)) {
    stop("dteday、hr、cnt 不能有缺失", call. = FALSE)
  }

  x <- x[, required, drop = FALSE]
  x$dteday <- as.Date(x$dteday)
  x$hr <- as.integer(x$hr)
  x <- x[order(x$dteday, x$hr), , drop = FALSE]
  rownames(x) <- NULL

  hits <- rbind(iqr_hits(x), zero_hits(x), flat_hits(x))
  if (is.null(hits)) {
    return(data.frame(
      dteday = as.Date(character()), hr = integer(), cnt = numeric(),
      method = character(), statistic = numeric(), verdict = character(),
      reason = character(), stringsAsFactors = FALSE
    ))
  }

  hits <- hits[order(hits$dteday, hits$hr, hits$method), , drop = FALSE]
  rownames(hits) <- NULL
  hits[, OUTLIER_COLS, drop = FALSE]
}

iqr_hits <- function(x) {
  fences <- do.call(rbind, lapply(sort(unique(x$hr)), function(h) {
    q <- stats::quantile(x$cnt[x$hr == h], c(0.25, 0.75), names = FALSE)
    data.frame(hr = h, upper = q[2] + OUTLIER_IQR_MULTIPLIER * (q[2] - q[1]))
  }))
  upper <- fences$upper[match(x$hr, fences$hr)]

  hit <- x$cnt > upper
  if (!any(hit)) return(NULL)
  data.frame(
    dteday = x$dteday[hit],
    hr = x$hr[hit],
    cnt = x$cnt[hit],
    method = "iqr_hour",
    statistic = upper[hit],
    verdict = "保留",
    reason = sprintf("超过该小时 IQR 上界（Q3 + %g×IQR）", OUTLIER_IQR_MULTIPLIER),
    stringsAsFactors = FALSE
  )
}

zero_hits <- function(x) {
  hit <- x$hr %in% OUTLIER_DAYTIME_HOURS & x$cnt == 0
  if (!any(hit)) return(NULL)
  data.frame(
    dteday = x$dteday[hit],
    hr = x$hr[hit],
    cnt = x$cnt[hit],
    method = "zero_daytime",
    statistic = 0,
    verdict = "标记",
    reason = sprintf("白天 %d–%d 时租借量为 0",
                     min(OUTLIER_DAYTIME_HOURS), max(OUTLIER_DAYTIME_HOURS)),
    stringsAsFactors = FALSE
  )
}

flat_hits <- function(x) {
  ts <- as.POSIXct(paste(x$dteday, sprintf("%02d:00:00", x$hr)), tz = "UTC")
  run <- cumsum(c(TRUE, diff(as.numeric(ts)) != 3600 | diff(x$cnt) != 0))
  len <- ave(seq_along(run), run, FUN = length)

  hit <- len >= OUTLIER_FLAT_HOURS
  if (!any(hit)) return(NULL)
  data.frame(
    dteday = x$dteday[hit],
    hr = x$hr[hit],
    cnt = x$cnt[hit],
    method = "flat_run",
    statistic = len[hit],
    verdict = "标记",
    reason = sprintf("连续 %d 小时同值", OUTLIER_FLAT_HOURS),
    stringsAsFactors = FALSE
  )
}

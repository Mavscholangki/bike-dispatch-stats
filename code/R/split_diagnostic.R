# 量化训练集与测试集的样本量与缺失分布差异。
# 输入为完整观测序列，缺失按最小到最大日期补齐。
# 依赖 find_missing_hours()、make_split() 与 constants.R 中的划分参数。

split_diagnostic <- function(dteday, hr, method = SPLIT_METHOD, seed = SPLIT_SEED) {
  dteday <- as.Date(dteday)
  if (length(dteday) == 0) stop("没有观测记录", call. = FALSE)
  if (length(hr) != length(dteday)) stop("dteday 与 hr 长度不一致", call. = FALSE)

  split <- make_split(dteday, method = method, seed = seed)
  missing <- find_missing_hours(dteday, hr)

  split_of <- function(dates) split$split[match(dates, split$dteday)]
  observed_split <- split_of(dteday)
  missing_split <- split_of(missing$dteday)

  rows <- lapply(c("train", "test"), function(s) {
    days <- sum(split$split == s)
    expected <- days * 24L
    missing_hours <- sum(missing_split == s)
    affected <- length(unique(missing$dteday[missing_split == s]))
    data.frame(
      method = method,
      split = s,
      days = days,
      expected_hours = expected,
      observed_hours = sum(observed_split == s),
      missing_hours = missing_hours,
      missing_rate = missing_hours / expected,
      affected_days = affected,
      affected_day_share = affected / days,
      stringsAsFactors = FALSE
    )
  })

  out <- do.call(rbind, rows)
  rownames(out) <- NULL
  out
}

# 由训练集需求分布生成高负荷二分类标签。
# 依赖 code/R/constants.R 中的 HIGH_LOAD_QUANTILE。

make_label <- function(cnt, split, quantile = HIGH_LOAD_QUANTILE) {
  if (!is.numeric(cnt) || length(cnt) == 0L) {
    stop("cnt 必须是非空数值向量", call. = FALSE)
  }
  if (anyNA(cnt)) {
    stop("cnt 存在缺失值", call. = FALSE)
  }
  if (any(cnt < 0)) {
    stop("cnt 不能为负", call. = FALSE)
  }

  if (!is.character(split) || length(split) != length(cnt)) {
    stop("split 必须是与 cnt 等长的字符向量", call. = FALSE)
  }
  if (anyNA(split) || !all(split %in% c("train", "test"))) {
    stop("split 只能取 train 或 test", call. = FALSE)
  }
  if (!any(split == "train")) {
    stop("split 必须包含训练集样本", call. = FALSE)
  }

  if (!is.numeric(quantile) || length(quantile) != 1L || is.na(quantile) ||
      quantile < 0 || quantile > 1) {
    stop("quantile 必须是 0 到 1 之间的单个数值", call. = FALSE)
  }

  train_cnt <- cnt[split == "train"]
  threshold <- as.numeric(stats::quantile(train_cnt, probs = quantile, names = FALSE))
  label <- as.integer(cnt >= threshold)
  positive_rate <- mean(label == 1L)

  list(
    label = label,
    threshold = threshold,
    positive_rate = positive_rate
  )
}

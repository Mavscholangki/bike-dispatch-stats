# 跨线产物契约与模型存盘。
#
# assert_*() 检查跨线 CSV 产物的结构，违反时当场报错；
# save_model() / load_model() 统一模型存盘方式，剥掉预测用不到的字段。

PREDICTIONS_COLS <- c("model", "split", "dteday", "hr", "pred", "lower", "upper", "actual")
SCORES_COLS <- c("model", "dteday", "hr", "prob", "label")

# ---- predictions.csv 契约（回归线产出，评估线与运力页消费）----
assert_predictions <- function(x) {
  if (!is.data.frame(x)) stop("predictions 必须是 data.frame", call. = FALSE)

  missing_cols <- setdiff(PREDICTIONS_COLS, names(x))
  if (length(missing_cols) > 0) {
    stop("predictions 缺列：", paste(missing_cols, collapse = ", "), call. = FALSE)
  }
  extra_cols <- setdiff(names(x), PREDICTIONS_COLS)
  if (length(extra_cols) > 0) {
    stop("predictions 存在未约定的列：", paste(extra_cols, collapse = ", "), call. = FALSE)
  }

  if (!is.character(x$model) || anyNA(x$model) || any(x$model == "")) {
    stop("model 必须是非空字符且无缺失", call. = FALSE)
  }
  if (anyNA(x$split) || !all(x$split %in% c("train", "test"))) {
    stop("split 只能取 train 或 test", call. = FALSE)
  }
  if (!inherits(x$dteday, "Date") || anyNA(x$dteday)) {
    stop("dteday 必须是 Date 且无缺失", call. = FALSE)
  }
  if (anyNA(x$hr) || any(x$hr < 0 | x$hr > 23)) {
    stop("hr 必须在 0 到 23 之间", call. = FALSE)
  }

  for (col in c("pred", "lower", "upper", "actual")) {
    if (!is.numeric(x[[col]])) stop(col, " 必须是数值", call. = FALSE)
    if (anyNA(x[[col]])) stop(col, " 存在缺失", call. = FALSE)
    if (any(x[[col]] < 0)) stop(col, " 不能为负", call. = FALSE)
  }
  if (any(x$lower > x$pred | x$pred > x$upper)) {
    stop("必须满足 lower <= pred <= upper", call. = FALSE)
  }

  invisible(TRUE)
}

# ---- scores.csv 契约（分类线产出，评估线与预警页消费）----
assert_scores <- function(x) {
  if (!is.data.frame(x)) stop("scores 必须是 data.frame", call. = FALSE)

  missing_cols <- setdiff(SCORES_COLS, names(x))
  if (length(missing_cols) > 0) {
    stop("scores 缺列：", paste(missing_cols, collapse = ", "), call. = FALSE)
  }
  extra_cols <- setdiff(names(x), SCORES_COLS)
  if (length(extra_cols) > 0) {
    stop("scores 存在未约定的列：", paste(extra_cols, collapse = ", "), call. = FALSE)
  }

  if (!is.character(x$model) || anyNA(x$model) || any(x$model == "")) {
    stop("model 必须是非空字符且无缺失", call. = FALSE)
  }
  if (!inherits(x$dteday, "Date") || anyNA(x$dteday)) {
    stop("dteday 必须是 Date 且无缺失", call. = FALSE)
  }
  if (anyNA(x$hr) || any(x$hr < 0 | x$hr > 23)) {
    stop("hr 必须在 0 到 23 之间", call. = FALSE)
  }

  if (!is.numeric(x$prob) || anyNA(x$prob) || any(x$prob < 0 | x$prob > 1)) {
    stop("prob 必须是 0 到 1 之间的数值且无缺失", call. = FALSE)
  }
  if (!is.numeric(x$label) || anyNA(x$label) || !all(x$label %in% c(0, 1))) {
    stop("label 只能取 0 或 1", call. = FALSE)
  }

  invisible(TRUE)
}

# ---- 模型存盘 ----
# 剥掉 data、model 框、fitted.values、residuals 等重字段，只留 predict() 需要的部件。
# lm/glm 的 model 框可由 terms + coefficients 重建，effects 只服务于拟合摘要，一并剥掉。
# qr 只保留 predict() 需要的上三角 R 矩阵、pivot 与 rank：完整 qr 随样本量线性膨胀，
# 模型文件会轻易超过 100 KB。注意 residuals 剥掉后，从文件加载的模型只能做点预测，
# 预测区间需在拟合后、存盘前算好。
# e1071 朴素贝叶斯的 model 字段是公式、predict() 依赖它，保留。
compact_qr <- function(q) {
  # 保留 ncol × ncol 的 R 矩阵，秩亏时最后几行为 0；predict.lm() 依赖这个维度。
  q$qr <- qr.R(q)
  q
}

save_model <- function(m, path) {
  strip <- c("data", "fitted.values", "residuals")
  if (inherits(m, "lm")) {
    strip <- c(strip, "model", "effects")
    if (!is.null(m$qr)) m$qr <- compact_qr(m$qr)
  }

  for (field in strip) {
    if (!is.null(m[[field]])) m[[field]] <- NULL
  }

  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  saveRDS(m, path)
  invisible(path)
}

load_model <- function(path) {
  if (!file.exists(path)) {
    stop("模型文件不存在：", path, call. = FALSE)
  }
  readRDS(path)
}

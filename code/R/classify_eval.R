# 分类预警线的共用评分与指标工具：组装 scores.csv、评估分类指标并增量更新。
# 写 scores.csv 时依赖 code/R/outputs.R 中的 assert_scores() 与 SCORES_COLS。

CLASSIFY_MODELS <- c("classify_lr", "classify_nb", "classify_bn")

CLASSIFY_METRICS_COLS <- c(
  "model", "split", "auc", "accuracy", "precision", "recall", "f1", "brier", "threshold"
)

# 统一写入 LF UTF-8 CSV，避免跨平台换行符差异。
write_csv_lf <- function(df, path) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  tmp_con <- textConnection("csv_lines", open = "w", local = TRUE)
  utils::write.table(
    df,
    file = tmp_con,
    sep = ",",
    row.names = FALSE,
    col.names = TRUE,
    qmethod = "double"
  )
  close(tmp_con)
  out_bytes <- charToRaw(enc2utf8(paste0(paste(csv_lines, collapse = "\n"), "\n")))
  bin_con <- file(path, open = "wb")
  writeBin(out_bytes, bin_con)
  close(bin_con)
  invisible(path)
}

# 按天将 split 映射至数据行。
match_classify_split <- function(d, sp) {
  idx <- match(as.Date(d$dteday), as.Date(sp$dteday))
  if (anyNA(idx)) {
    stop("划分未覆盖全部日期", call. = FALSE)
  }
  sp$split[idx]
}

# 组装单个分类模型的 scores 行，顺序与 SCORES_COLS 一致。
classify_score_rows <- function(model_name, d, prob, label) {
  if (!is.character(model_name) || length(model_name) != 1L || !nzchar(model_name)) {
    stop("model_name 必须是非空字符", call. = FALSE)
  }
  if (!is.data.frame(d) || nrow(d) == 0L) {
    stop("d 必须是非空 data.frame", call. = FALSE)
  }
  if (length(prob) != nrow(d) || length(label) != nrow(d)) {
    stop("prob、label 与 d 行数不一致", call. = FALSE)
  }

  out <- data.frame(
    model = rep(model_name, nrow(d)),
    dteday = as.Date(d$dteday),
    hr = as.integer(d$hr),
    prob = as.numeric(prob),
    label = as.integer(label),
    stringsAsFactors = FALSE
  )
  assert_scores(out)
  out
}

# 写入/更新 outputs/scores.csv：同模型替换旧行，保留其他模型。
upsert_scores <- function(path, rows) {
  if (!exists("assert_scores", mode = "function") || !exists("SCORES_COLS")) {
    stop("写 scores.csv 需要先 source code/R/outputs.R", call. = FALSE)
  }
  if (!is.data.frame(rows) || nrow(rows) == 0L) {
    stop("rows 必须是非空 data.frame", call. = FALSE)
  }
  if (length(unique(rows$model)) != 1L) {
    stop("每次只能写入一个模型的预测概率", call. = FALSE)
  }

  rows <- rows[, SCORES_COLS, drop = FALSE]
  assert_scores(rows)

  if (file.exists(path)) {
    old <- utils::read.csv(path, stringsAsFactors = FALSE, encoding = "UTF-8")
    old$dteday <- as.Date(old$dteday)
    old <- old[old$model != rows$model[1L], SCORES_COLS, drop = FALSE]
    rows <- rbind(old, rows)
  }

  rows <- rows[order(rows$model, rows$dteday, rows$hr), , drop = FALSE]
  rownames(rows) <- NULL
  write_csv_lf(rows, path)
  invisible(rows)
}

# 计算测试集分类评估指标（AUC、准确率、精确率、召回率、F1、Brier 分数）。
eval_classify_metrics <- function(prob, label, threshold = 0.5) {
  if (!is.numeric(prob) || anyNA(prob) || any(prob < 0 | prob > 1)) {
    stop("prob 必须是 0 到 1 之间无缺失的数值", call. = FALSE)
  }
  if (!is.numeric(label) || anyNA(label) || !all(label %in% c(0, 1))) {
    stop("label 只能取 0 或 1", call. = FALSE)
  }
  if (length(prob) != length(label) || length(prob) == 0L) {
    stop("prob 与 label 必须非空且等长", call. = FALSE)
  }
  if (length(unique(label)) < 2L) {
    stop("label 必须同时包含正例与负例", call. = FALSE)
  }

  roc_obj <- pROC::roc(response = label, predictor = prob, quiet = TRUE, direction = "<")
  auc_val <- as.numeric(pROC::auc(roc_obj))

  pred_cls <- as.integer(prob >= threshold)
  tp <- sum(pred_cls == 1L & label == 1L)
  fp <- sum(pred_cls == 1L & label == 0L)
  fn <- sum(pred_cls == 0L & label == 1L)

  accuracy <- mean(pred_cls == label)
  precision <- if ((tp + fp) > 0L) tp / (tp + fp) else 0
  recall <- if ((tp + fn) > 0L) tp / (tp + fn) else 0
  f1 <- if ((precision + recall) > 0) 2 * precision * recall / (precision + recall) else 0
  brier <- mean((prob - label)^2)

  data.frame(
    auc = auc_val,
    accuracy = accuracy,
    precision = precision,
    recall = recall,
    f1 = f1,
    brier = brier,
    threshold = threshold,
    stringsAsFactors = FALSE
  )
}

classify_metric_row <- function(model_name, split_name, prob, label, threshold = 0.5) {
  if (!is.character(model_name) || length(model_name) != 1L || !nzchar(model_name)) {
    stop("model_name 必须是非空字符", call. = FALSE)
  }
  if (!split_name %in% c("train", "test")) {
    stop("split_name 只能取 train 或 test", call. = FALSE)
  }
  m <- eval_classify_metrics(prob, label, threshold = threshold)
  data.frame(
    model = model_name,
    split = split_name,
    m,
    stringsAsFactors = FALSE
  )[, CLASSIFY_METRICS_COLS, drop = FALSE]
}

# 写入/更新 outputs/classify_metrics.csv：按 (model, split) 替换旧行。
upsert_classify_metrics <- function(path, rows) {
  if (!is.data.frame(rows) || nrow(rows) == 0L) {
    stop("rows 必须是非空 data.frame", call. = FALSE)
  }
  missing <- setdiff(CLASSIFY_METRICS_COLS, names(rows))
  if (length(missing) > 0L) {
    stop("classify_metrics 缺列：", paste(missing, collapse = ", "), call. = FALSE)
  }
  rows <- rows[, CLASSIFY_METRICS_COLS, drop = FALSE]

  if (file.exists(path)) {
    old <- utils::read.csv(path, stringsAsFactors = FALSE, encoding = "UTF-8")
    keep <- !(paste(old$model, old$split) %in% paste(rows$model, rows$split))
    old <- old[keep, CLASSIFY_METRICS_COLS, drop = FALSE]
    rows <- rbind(old, rows)
  }

  rownames(rows) <- NULL
  write_csv_lf(rows, path)
  invisible(rows)
}

# 高负荷预警朴素贝叶斯模型（与逻辑回归共用同一套特征与划分）。
# 依赖 code/R/features_classify.R 构造分类特征。

NB_FORMULA_STR <- paste(
  "high_load ~ time_slot + date_type + weather_f + season_f + yr_f +",
  "temp_c + hum_pct + windspeed +",
  "nonwork_morning + nonwork_daytime + nonwork_evening"
)

# 在训练集上拟合朴素贝叶斯模型（拉普拉斯平滑避免零概率）。
fit_nb <- function(d, label, laplace = 1) {
  feat <- features_classify(d)
  if (!is.numeric(label) || length(label) != nrow(feat)) {
    stop("label 必须是与输入行数等长的数值向量", call. = FALSE)
  }
  if (anyNA(label) || !all(label %in% c(0, 1))) {
    stop("label 只能取 0 或 1", call. = FALSE)
  }
  if (length(unique(label)) < 2L) {
    stop("训练集 label 必须同时包含正例与负例", call. = FALSE)
  }

  feat$high_load <- factor(as.integer(label), levels = c(0L, 1L))
  form <- stats::as.formula(NB_FORMULA_STR, env = globalenv())
  e1071::naiveBayes(form, data = feat, laplace = laplace)
}

# 输出高负荷（"1"）的预测概率（严格落在 [0, 1]）。
predict_nb <- function(model, d) {
  if (!inherits(model, "naiveBayes")) {
    stop("model 必须是 naiveBayes 对象", call. = FALSE)
  }
  if (!requireNamespace("e1071", quietly = TRUE)) {
    stop("需要安装 e1071 包以加载 predict.naiveBayes 方法", call. = FALSE)
  }
  feat <- features_classify(d)
  raw_prob <- stats::predict(model, newdata = feat, type = "raw")
  prob <- as.numeric(raw_prob[, "1"])
  pmin(1, pmax(0, prob))
}

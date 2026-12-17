# 高负荷预警逻辑回归模型。
# 依赖 code/R/features_classify.R 构造分类特征。

LR_FORMULA_STR <- paste(
  "high_load ~ time_slot + date_type + weather_f + season_f + yr_f +",
  "temp_c + hum_pct + windspeed +",
  "nonwork_morning + nonwork_daytime + nonwork_evening"
)

# 在训练集上拟合逻辑回归模型；公式环境绑定到 globalenv()，避免序列化局部训练框。
fit_lr <- function(d, label) {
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

  feat$high_load <- as.integer(label)
  form <- stats::as.formula(LR_FORMULA_STR, env = globalenv())
  stats::glm(form, data = feat, family = stats::binomial())
}

# 输出高负荷预测概率（严格落在 [0, 1]）。
predict_lr <- function(model, d) {
  if (!inherits(model, "glm")) {
    stop("model 必须是 glm 对象", call. = FALSE)
  }
  feat <- features_classify(d)
  prob <- as.numeric(stats::predict(model, newdata = feat, type = "response"))
  pmin(1, pmax(0, prob))
}

# 剥除 glm 上随训练样本数线性膨胀但 predict() 不依赖的向量字段，再交由 save_model() 存盘。
save_lr_model <- function(model, path) {
  if (!inherits(model, "glm")) {
    stop("model 必须是 glm 对象", call. = FALSE)
  }
  for (field in c("y", "weights", "prior.weights", "linear.predictors")) {
    if (!is.null(model[[field]])) model[[field]] <- NULL
  }
  save_model(model, path)
}

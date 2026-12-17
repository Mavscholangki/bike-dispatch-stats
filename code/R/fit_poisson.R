# 泊松回归对照模型。
#
# 与 code/R/fit_demand.R 的对数线性模型共用同一套特征构造（build_demand_features）
# 与同一个训练/测试划分，区别只在响应变量与分布假设：
#   - 对数线性：log1p(target) ~ x，lm()，正态误差；
#   - 泊松：target ~ x，glm(family = poisson)，方差 = 均值。
# 因此泊松模型直接使用原始计数，不再做 log1p 变换。
#
# 使用前先 source code/R/fit_demand.R：本模块依赖 build_demand_features()、
# predict_demand() 与 demand_metrics()。

POISSON_COMPARE_COLS <- c(
  "target", "model", "aic", "deviance", "df_residual", "dispersion", "rmse", "mae"
)

# 在训练集上拟合泊松回归。响应为原始计数，解释变量与对数线性模型完全一致。
fit_poisson_model <- function(d, target) {
  if (!is.character(target) || length(target) != 1 || !target %in% DEMAND_TARGETS) {
    stop("target 只能是 registered 或 casual", call. = FALSE)
  }
  if (!target %in% names(d)) {
    stop("缺少响应列：", target, call. = FALSE)
  }

  y <- d[[target]]
  if (!is.numeric(y) || anyNA(y) || any(y < 0)) {
    stop("响应列 ", target, " 必须是无缺失的非负数值", call. = FALSE)
  }

  dat <- build_demand_features(d)
  dat[[target]] <- y

  # 与 fit_demand_model() 相同的解释变量，公式环境固定到全局环境。
  form <- stats::as.formula(
    paste0(
      target, " ~ yr + mnth + temp_c + temp_c_sq + ",
      "hum_pct + windspeed + hr + date_type + weathersit + date_type:hr"
    ),
    env = globalenv()
  )
  stats::glm(form, data = dat, family = stats::poisson())
}

# 泊松模型的原尺度点预测：type = "response" 给出期望计数。
predict_poisson <- function(model, d) {
  if (!inherits(model, "glm")) {
    stop("model 必须是 glm 对象", call. = FALSE)
  }

  newdata <- build_demand_features(d)
  as.numeric(stats::predict(model, newdata = newdata, type = "response"))
}

# 拟合优度：AIC、残差偏差、残差自由度与离散度。
# 离散度 = 残差偏差 / 残差自由度；明显大于 1 说明存在过度离散。
poisson_fit_stats <- function(model) {
  if (!inherits(model, "glm")) {
    stop("model 必须是 glm 对象", call. = FALSE)
  }

  dev <- as.numeric(stats::deviance(model))
  df <- as.numeric(stats::df.residual(model))
  data.frame(
    aic = as.numeric(stats::AIC(model)),
    deviance = dev,
    df_residual = df,
    dispersion = dev / df,
    stringsAsFactors = FALSE
  )
}

# 对数线性模型的同类统计量，供对照表使用。
# lm 的 deviance() 是 log1p 尺度上的残差平方和，离散度即残差方差。
loglinear_fit_stats <- function(model) {
  if (!inherits(model, "lm")) {
    stop("model 必须是 lm 对象", call. = FALSE)
  }

  dev <- as.numeric(stats::deviance(model))
  df <- as.numeric(stats::df.residual(model))
  data.frame(
    aic = as.numeric(stats::AIC(model)),
    deviance = dev,
    df_residual = df,
    dispersion = dev / df,
    stringsAsFactors = FALSE
  )
}

# 单个目标下泊松与对数线性的对照行。
# 两个模型在同一训练集上拟合、在同一测试集上评估；
# RMSE/MAE 都在原始计数尺度上，因此可以直接比较。
poisson_compare_rows <- function(train, test, target) {
  poisson <- fit_poisson_model(train, target)
  loglinear <- fit_demand_model(train, target)

  pred_poisson <- predict_poisson(poisson, test)
  pred_loglinear <- predict_demand(loglinear, test)$pred

  stats_poisson <- poisson_fit_stats(poisson)
  stats_loglinear <- loglinear_fit_stats(loglinear)
  metrics_poisson <- demand_metrics(test[[target]], pred_poisson)
  metrics_loglinear <- demand_metrics(test[[target]], pred_loglinear)

  rbind(
    data.frame(
      target = target,
      model = "poisson",
      aic = stats_poisson$aic,
      deviance = stats_poisson$deviance,
      df_residual = stats_poisson$df_residual,
      dispersion = stats_poisson$dispersion,
      rmse = metrics_poisson$rmse,
      mae = metrics_poisson$mae,
      stringsAsFactors = FALSE
    ),
    data.frame(
      target = target,
      model = "loglinear",
      aic = stats_loglinear$aic,
      deviance = stats_loglinear$deviance,
      df_residual = stats_loglinear$df_residual,
      dispersion = stats_loglinear$dispersion,
      rmse = metrics_loglinear$rmse,
      mae = metrics_loglinear$mae,
      stringsAsFactors = FALSE
    )
  )
}

# 两个目标的完整对照表。每个目标两行（poisson / loglinear），共 4 行。
poisson_compare_table <- function(train, test, targets = DEMAND_TARGETS) {
  if (!is.character(targets) || length(targets) == 0 ||
      !all(targets %in% DEMAND_TARGETS)) {
    stop("targets 只能取 registered 与 casual", call. = FALSE)
  }

  out <- do.call(rbind, lapply(targets, function(target) {
    poisson_compare_rows(train, test, target)
  }))
  rownames(out) <- NULL
  out[, POISSON_COMPARE_COLS, drop = FALSE]
}

# 需求弹性计算。
#
# 模型设定为 log1p(y) ~ 解释变量。对连续变量 x：
#   d log1p(y) / dx = beta_x
# 气温保留二次项，故 d log1p(y) / d temp = beta1 + 2 * beta2 * temp。
# y 较大时 log1p(y) ≈ log(y)，上述导数可读作半弹性：
#   x 每增加 1 单位，需求约变化 100 * 导数 百分比。
#
# 因子变量给相对基准水平的乘性变化 exp(beta) - 1：
#   y + 1 相对基准变为 exp(beta) 倍，y 较大时近似为 y 的百分比变化。

continuous_elasticity <- function(model, variable, at = NULL) {
  if (!inherits(model, "lm")) {
    stop("model 必须是 lm 对象", call. = FALSE)
  }
  if (!is.character(variable) || length(variable) != 1 || !nzchar(variable)) {
    stop("variable 必须是单个非空字符", call. = FALSE)
  }

  b <- stats::coef(model)

  if (identical(variable, "temp_c")) {
    if (!all(c("temp_c", "temp_c_sq") %in% names(b))) {
      stop("模型缺少气温一次项或二次项", call. = FALSE)
    }
    if (is.null(at) || !is.numeric(at) || length(at) != 1 || !is.finite(at)) {
      stop("气温弹性需要 at 给出典型气温", call. = FALSE)
    }
    return(as.numeric(b[["temp_c"]] + 2 * b[["temp_c_sq"]] * at))
  }

  if (!variable %in% names(b)) {
    stop("模型缺少系数：", variable, call. = FALSE)
  }
  as.numeric(b[[variable]])
}

factor_relative_change <- function(model, variable, level, baseline = NULL) {
  if (!inherits(model, "lm")) {
    stop("model 必须是 lm 对象", call. = FALSE)
  }
  if (!is.character(variable) || length(variable) != 1 || !nzchar(variable)) {
    stop("variable 必须是单个非空字符", call. = FALSE)
  }

  level <- as.character(level)
  if (length(level) != 1 || is.na(level)) {
    stop("level 必须是单个非缺失水平", call. = FALSE)
  }

  if (!is.null(baseline)) {
    baseline <- as.character(baseline)
    if (length(baseline) != 1 || is.na(baseline)) {
      stop("baseline 必须是单个非缺失水平", call. = FALSE)
    }
    if (identical(level, baseline)) {
      return(0)
    }
  }

  term <- paste0(variable, level)
  b <- stats::coef(model)
  if (!term %in% names(b)) {
    stop("模型缺少系数：", term, "（level 应为非基准水平）", call. = FALSE)
  }

  est <- b[[term]]
  if (is.na(est)) {
    return(NA_real_)
  }
  exp(est) - 1
}

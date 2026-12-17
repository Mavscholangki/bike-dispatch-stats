# 回归系数与弹性表。
#
# 从 lm 模型的 summary() 系数矩阵取估计值、标准误与 p 值，并为每一项换算弹性。
# 换算口径与 code/R/elasticity.R 一致：
#   - 连续变量：半弹性 d log1p(y) / dx = beta；
#   - 气温：一次项与二次项合并，在给定典型气温处取 beta_temp + 2 * beta_sq * temp；
#   - 因子水平：相对基准水平的乘性变化 exp(beta) - 1；
#   - 截距与二次项本身不单独给弹性（截距无对照基准，二次项已并入气温一次项）。
#
# 输出列固定为 term, estimate, std_error, elasticity, p_value。
# 一张表要容纳两个模型，因此 term 的格式为 "<模型名>:<系数名>"，例如
# "registered:temp_c"；模型名由调用方传入（registered / casual）。

COEF_REGRESS_COLS <- c("term", "estimate", "std_error", "elasticity", "p_value")

# 识别因子系数名属于哪个变量，返回变量名与水平；不是因子项则返回 NULL。
# 依赖因子变量的系数名形如 mnth2、hr10、weathersit3、date_type周末。
match_factor_term <- function(term) {
  for (variable in c("mnth", "hr", "date_type", "weathersit")) {
    if (startsWith(term, variable) && nchar(term) > nchar(variable)) {
      return(list(variable = variable, level = substring(term, nchar(variable) + 1)))
    }
  }
  NULL
}

# 单个模型的系数与弹性表。
coef_elasticity_table <- function(model, model_name, at_temp) {
  if (!inherits(model, "lm")) {
    stop("model 必须是 lm 对象", call. = FALSE)
  }
  if (!is.character(model_name) || length(model_name) != 1 || !nzchar(model_name)) {
    stop("model_name 必须是单个非空字符", call. = FALSE)
  }

  coef_matrix <- summary(model)$coefficients
  terms <- rownames(coef_matrix)
  estimate <- as.numeric(coef_matrix[, "Estimate"])
  std_error <- as.numeric(coef_matrix[, "Std. Error"])
  p_value <- as.numeric(coef_matrix[, "Pr(>|t|)"])

  elasticity <- vapply(terms, function(term) {
    if (identical(term, "(Intercept)")) {
      return(NA_real_)
    }
    if (grepl(":", term, fixed = TRUE)) {
      # 交互项表示两个因子的组合效应，不能换算成单变量弹性。
      return(NA_real_)
    }
    if (identical(term, "temp_c")) {
      return(as.numeric(continuous_elasticity(model, "temp_c", at = at_temp)))
    }
    if (identical(term, "temp_c_sq")) {
      # 二次项不单独解释，已并入 temp_c 在典型气温处的弹性。
      return(NA_real_)
    }
    if (term %in% c("yr", "hum_pct", "windspeed")) {
      return(as.numeric(continuous_elasticity(model, term)))
    }

    factor_term <- match_factor_term(term)
    if (!is.null(factor_term)) {
      return(as.numeric(factor_relative_change(
        model, factor_term$variable, factor_term$level
      )))
    }

    NA_real_
  }, numeric(1))

  data.frame(
    term = paste0(model_name, ":", terms),
    estimate = estimate,
    std_error = std_error,
    elasticity = elasticity,
    p_value = p_value,
    stringsAsFactors = FALSE
  )
}

# 多个模型合并成一张表，保持调用方给出的模型顺序。
coef_regress_table <- function(models, at_temp) {
  if (!is.list(models) || is.null(names(models)) || any(!nzchar(names(models)))) {
    stop("models 必须是带非空名称的 list", call. = FALSE)
  }

  out <- do.call(rbind, lapply(names(models), function(name) {
    coef_elasticity_table(models[[name]], name, at_temp)
  }))
  rownames(out) <- NULL
  out[, COEF_REGRESS_COLS, drop = FALSE]
}

# 列名契约：恰好五列，顺序固定，数值列类型正确。
assert_coef_regress <- function(x) {
  if (!is.data.frame(x)) stop("coef_regress 必须是 data.frame", call. = FALSE)
  if (!identical(names(x), COEF_REGRESS_COLS)) {
    stop(
      "coef_regress 的列必须恰好为 ",
      paste(COEF_REGRESS_COLS, collapse = ", "),
      call. = FALSE
    )
  }

  if (!is.character(x$term) || anyNA(x$term) || any(!nzchar(x$term))) {
    stop("term 必须是非空字符且无缺失", call. = FALSE)
  }
  for (col in c("estimate", "std_error", "elasticity", "p_value")) {
    if (!is.numeric(x[[col]])) stop(col, " 必须是数值", call. = FALSE)
  }

  invisible(TRUE)
}

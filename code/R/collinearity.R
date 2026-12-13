# 共线诊断：相关系数矩阵与方差膨胀因子。

cor_matrix <- function(x, vars) {
  if (length(vars) < 2) stop("至少需要两个变量", call. = FALSE)
  stats::cor(x[, vars, drop = FALSE], use = "complete.obs")
}

vif_table <- function(x, vars) {
  if (length(vars) < 2) stop("至少需要两个变量", call. = FALSE)

  vif <- vapply(vars, function(v) {
    others <- setdiff(vars, v)
    fit <- stats::lm(x[[v]] ~ ., data = x[, others, drop = FALSE])
    1 / (1 - summary(fit)$r.squared)
  }, numeric(1))

  data.frame(variable = vars, vif = unname(vif), stringsAsFactors = FALSE)
}

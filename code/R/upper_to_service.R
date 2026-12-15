# 保障率换算备车数、期望短缺与期望冗余。
#
# 口径：
# - 总需求点预测 = 注册用户点预测 + 临时用户点预测。
# - 训练集残差 = 总需求实际值 - 总需求点预测，原尺度。
#   用训练残差的经验分布构造预测分布，不假设正态。
# - 保障率 level 下，每个小时的备车数 =
#     max(0, 总预测 + 训练残差的 level 经验分位数)。
# - 期望短缺/冗余：把每个小时与每条训练残差组合成需求场景，
#   复用 code/R/eval_metrics.R 的 eval_metrics() 口径。
#
# 返回的 bikes 是测试集各小时备车数的平均值（辆/小时），
# mean_shortage / mean_surplus 也是逐小时（逐场景）平均。

check_numeric_vector <- function(x, name, nonnegative = FALSE) {
  if (!is.numeric(x)) {
    stop(name, " 必须是数值向量", call. = FALSE)
  }
  if (length(x) == 0) {
    stop(name, " 不能为空", call. = FALSE)
  }
  if (anyNA(x) || any(!is.finite(x))) {
    stop(name, " 存在缺失或非有限值", call. = FALSE)
  }
  if (nonnegative && any(x < 0)) {
    stop(name, " 不能为负", call. = FALSE)
  }
  invisible(TRUE)
}

# 总需求点预测：两个人群点预测逐行相加。
total_prediction <- function(registered_pred, casual_pred) {
  check_numeric_vector(registered_pred, "registered_pred", nonnegative = TRUE)
  check_numeric_vector(casual_pred, "casual_pred", nonnegative = TRUE)
  if (length(registered_pred) != length(casual_pred)) {
    stop("两个点预测长度不一致", call. = FALSE)
  }
  as.numeric(registered_pred) + as.numeric(casual_pred)
}

# 训练集总需求残差。先分别把实际值与预测值相加，再取差，
# 等价于两个模型残差之和，但口径固定在总需求上。
demand_residuals <- function(actual_registered, actual_casual,
                             pred_registered, pred_casual) {
  check_numeric_vector(actual_registered, "actual_registered", nonnegative = TRUE)
  check_numeric_vector(actual_casual, "actual_casual", nonnegative = TRUE)
  check_numeric_vector(pred_registered, "pred_registered", nonnegative = TRUE)
  check_numeric_vector(pred_casual, "pred_casual", nonnegative = TRUE)

  n <- length(actual_registered)
  if (length(actual_casual) != n || length(pred_registered) != n ||
      length(pred_casual) != n) {
    stop("实际值与预测值长度不一致", call. = FALSE)
  }

  actual <- as.numeric(actual_registered) + as.numeric(actual_casual)
  pred <- as.numeric(pred_registered) + as.numeric(pred_casual)
  actual - pred
}

# 单个保障率下的一行结果。
service_level_row <- function(total_pred, residuals, level) {
  check_numeric_vector(total_pred, "total_pred", nonnegative = TRUE)
  check_numeric_vector(residuals, "residuals")
  if (!is.numeric(level) || length(level) != 1 || !is.finite(level) ||
      level <= 0 || level >= 1) {
    stop("level 必须是 0 到 1 之间的单个数值", call. = FALSE)
  }

  q <- stats::quantile(residuals, probs = level, names = FALSE, type = 7)
  allocated <- pmax(0, as.numeric(total_pred) + q)

  # 每个小时 × 每条训练残差构成一个需求场景，逐小时对场景求短缺/冗余
  # 的平均，再对各小时取平均。设 a = 预测 - 投放、r 为训练残差，需求
  # 场景为 pmax(0, 预测 + r)，则短缺为 mean(max(0, a + r))；冗余按
  # 需求是否截断分两段：r <= -预测 时需求为 0，冗余恒为投放量；
  # -预测 < r <= -a 时冗余为 -a - r。对排序后的残差用累计和 +
  # findInterval 闭式计算，与逐小时 eval_metrics() 展开场景的口径
  # 完全等价，但复杂度从 O(n_h × n_r) 降到 O(n_h log n_r)，
  # 决策台滑块才能满足交互响应要求。
  residuals <- as.numeric(residuals)
  r_sorted <- sort(residuals)
  cs <- c(0, cumsum(r_sorted))
  n_r <- length(r_sorted)
  a <- as.numeric(total_pred) - allocated

  # r > -a 的部分贡献短缺：a + r；r <= -a 的部分贡献 0。
  j <- findInterval(-a, r_sorted)
  shortage <- (cs[n_r + 1] - cs[j + 1] + a * (n_r - j)) / n_r
  # r <= -预测 的部分需求截断到 0，冗余 = 投放量；其余用 -a - r。
  j0 <- findInterval(-as.numeric(total_pred), r_sorted)
  surplus <- (
    allocated * j0 + (-a) * (j - j0) - (cs[j + 1] - cs[j0 + 1])
  ) / n_r

  data.frame(
    service_level = level,
    bikes = mean(allocated),
    mean_shortage = mean(shortage),
    mean_surplus = mean(surplus),
    stringsAsFactors = FALSE
  )
}

# 对一组保障率逐行计算，返回可写 CSV 的表。
service_level_table <- function(total_pred, residuals, levels) {
  if (!is.numeric(levels) || length(levels) == 0 || anyNA(levels)) {
    stop("levels 必须是非空数值向量", call. = FALSE)
  }

  rows <- lapply(levels, function(p) service_level_row(total_pred, residuals, p))
  out <- do.call(rbind, rows)
  rownames(out) <- NULL
  out
}

# 三种投放策略的投放量构造、策略对比与配对假设检验。
#
# 三种策略（见 docs/strategy-test.md 的完整口径）：
# - fixed：全年固定分位。训练集全部小时总需求的分位，每小时投放同一个量。
# - hourly：分小时历史分位。训练集同一小时（0–23 时）总需求的分位，随小时变化。
# - dynamic：回归动态上界。总需求点预测 + 训练集总需求残差的分位，
#   与 code/R/upper_to_service.R 的 F12 口径一致。
#
# 三个策略的参数都只在训练集上估计，评估只在测试集上进行；
# 对比统一使用 STRATEGY_LEVEL（默认 90%），与决策台默认保障率一致。
# 指标复用 code/R/eval_metrics.R 的 eval_metrics() 口径。

STRATEGY_NAMES <- c(
  fixed = "全年固定分位",
  hourly = "分小时历史分位",
  dynamic = "回归动态上界"
)

check_strategy_level <- function(level) {
  if (!is.numeric(level) || length(level) != 1 || !is.finite(level) ||
      level <= 0 || level >= 1) {
    stop("level 必须是 0 到 1 之间的单个数值", call. = FALSE)
  }
  invisible(TRUE)
}

# 策略一：全年固定分位。所有测试小时投放同一个量。
fixed_quantile_allocation <- function(train_cnt, n_test, level = STRATEGY_LEVEL) {
  check_strategy_level(level)
  if (!is.numeric(train_cnt) || length(train_cnt) == 0 || anyNA(train_cnt) ||
      any(!is.finite(train_cnt)) || any(train_cnt < 0)) {
    stop("train_cnt 必须是非空、无缺失、非负的数值向量", call. = FALSE)
  }
  if (!is.numeric(n_test) || length(n_test) != 1 || n_test < 1 ||
      n_test != floor(n_test)) {
    stop("n_test 必须是正整数", call. = FALSE)
  }

  q <- stats::quantile(
    as.numeric(train_cnt), probs = level, names = FALSE, type = 7
  )
  rep(as.numeric(q), as.integer(n_test))
}

# 策略二：分小时历史分位。按测试小时对应训练集同小时的分位。
# 训练集某小时完全没有样本时，回退到训练集全年分位，避免返回 NA。
hourly_quantile_allocation <- function(train_cnt, train_hr, test_hr,
                                       level = STRATEGY_LEVEL) {
  check_strategy_level(level)
  if (!is.numeric(train_cnt) || length(train_cnt) == 0 || anyNA(train_cnt) ||
      any(!is.finite(train_cnt)) || any(train_cnt < 0)) {
    stop("train_cnt 必须是非空、无缺失、非负的数值向量", call. = FALSE)
  }
  if (length(train_cnt) != length(train_hr)) {
    stop("train_cnt 与 train_hr 长度不一致", call. = FALSE)
  }
  if (anyNA(train_hr) || any(train_hr < 0 | train_hr > 23) ||
      any(train_hr != floor(train_hr))) {
    stop("train_hr 必须是 0 到 23 之间的整数", call. = FALSE)
  }
  if (length(test_hr) == 0) {
    stop("test_hr 不能为空", call. = FALSE)
  }
  if (anyNA(test_hr) || any(test_hr < 0 | test_hr > 23) ||
      any(test_hr != floor(test_hr))) {
    stop("test_hr 必须是 0 到 23 之间的整数", call. = FALSE)
  }

  overall <- stats::quantile(
    as.numeric(train_cnt), probs = level, names = FALSE, type = 7
  )
  qs <- tapply(
    as.numeric(train_cnt), as.integer(train_hr),
    stats::quantile, probs = level, names = FALSE, type = 7
  )
  out <- qs[as.character(as.integer(test_hr))]
  out[is.na(out)] <- as.numeric(overall)
  as.numeric(out)
}

# 策略三：回归动态上界。总需求点预测加训练残差的分位，负值截断到 0。
dynamic_upper_allocation <- function(total_pred, residuals,
                                     level = STRATEGY_LEVEL) {
  check_strategy_level(level)
  if (!is.numeric(total_pred) || length(total_pred) == 0 ||
      anyNA(total_pred) || any(!is.finite(total_pred)) || any(total_pred < 0)) {
    stop("total_pred 必须是非空、无缺失、非负的数值向量", call. = FALSE)
  }
  if (!is.numeric(residuals) || length(residuals) == 0 ||
      anyNA(residuals) || any(!is.finite(residuals))) {
    stop("residuals 必须是非空、无缺失的数值向量", call. = FALSE)
  }

  q <- stats::quantile(
    as.numeric(residuals), probs = level, names = FALSE, type = 7
  )
  pmax(0, as.numeric(total_pred) + as.numeric(q))
}

# 三种策略在同一保障率下的对照表：达标率、平均短缺、平均冗余，
# 指标来自 eval_metrics()，另附平均投放量供解读。
strategy_comparison <- function(actual, allocations, level = STRATEGY_LEVEL) {
  check_strategy_level(level)
  if (!is.numeric(actual) || length(actual) == 0 || anyNA(actual) ||
      any(!is.finite(actual)) || any(actual < 0)) {
    stop("actual 必须是非空、无缺失、非负的数值向量", call. = FALSE)
  }
  if (!is.list(allocations) || length(allocations) == 0 ||
      is.null(names(allocations)) || any(names(allocations) == "")) {
    stop("allocations 必须是带名字的非空列表", call. = FALSE)
  }

  rows <- lapply(names(allocations), function(nm) {
    a <- allocations[[nm]]
    if (length(a) != length(actual)) {
      stop("策略 ", nm, " 的投放量与 actual 长度不一致", call. = FALSE)
    }
    m <- eval_metrics(a, actual)
    data.frame(
      strategy = nm,
      level = level,
      n_hours = length(actual),
      mean_allocated = mean(a),
      fulfill_rate = m$fulfill_rate,
      mean_shortage = m$mean_shortage,
      mean_surplus = m$mean_surplus,
      stringsAsFactors = FALSE
    )
  })
  out <- do.call(rbind, rows)
  rownames(out) <- NULL
  out
}

# 两个策略逐小时短缺 / 冗余序列的配对检验。
# 返回 2 行（shortage、surplus），列含配对 t 检验与 Wilcoxon 符号秩检验的
# 统计量与 p 值。两组序列完全相同（差恒为 0）时统计量无定义，p 值记为 NA。
pairwise_strategy_test <- function(actual, allocated_a, allocated_b) {
  if (!is.numeric(actual) || length(actual) == 0 || anyNA(actual) ||
      any(!is.finite(actual)) || any(actual < 0)) {
    stop("actual 必须是非空、无缺失、非负的数值向量", call. = FALSE)
  }
  if (length(allocated_a) != length(actual) ||
      length(allocated_b) != length(actual)) {
    stop("投放量与 actual 长度不一致", call. = FALSE)
  }

  shortage_a <- pmax(0, as.numeric(actual) - as.numeric(allocated_a))
  shortage_b <- pmax(0, as.numeric(actual) - as.numeric(allocated_b))
  surplus_a <- pmax(0, as.numeric(allocated_a) - as.numeric(actual))
  surplus_b <- pmax(0, as.numeric(allocated_b) - as.numeric(actual))

  one_metric <- function(x, y) {
    tt <- tryCatch(
      stats::t.test(x, y, paired = TRUE),
      error = function(e) NULL
    )
    wt <- tryCatch(
      stats::wilcox.test(x, y, paired = TRUE, exact = FALSE),
      error = function(e) NULL
    )
    data.frame(
      n = length(x),
      mean_a = mean(x),
      mean_b = mean(y),
      diff_mean = mean(x) - mean(y),
      t_statistic = if (!is.null(tt)) as.numeric(tt$statistic) else NA_real_,
      t_p_value = if (!is.null(tt)) as.numeric(tt$p.value) else NA_real_,
      wilcoxon_statistic =
        if (!is.null(wt)) as.numeric(wt$statistic) else NA_real_,
      wilcoxon_p_value =
        if (!is.null(wt)) as.numeric(wt$p.value) else NA_real_,
      stringsAsFactors = FALSE
    )
  }

  out <- rbind(
    cbind(metric = "shortage", one_metric(shortage_a, shortage_b)),
    cbind(metric = "surplus", one_metric(surplus_a, surplus_b))
  )
  rownames(out) <- NULL
  out
}

# 全部策略两两配对，返回一张长表。
strategy_pair_tests <- function(actual, allocations) {
  if (!is.list(allocations) || length(allocations) < 2 ||
      is.null(names(allocations))) {
    stop("allocations 至少需要两个带名字的策略", call. = FALSE)
  }

  pairs <- utils::combn(names(allocations), 2, simplify = FALSE)
  rows <- lapply(pairs, function(p) {
    r <- pairwise_strategy_test(actual, allocations[[p[1]]], allocations[[p[2]]])
    cbind(strategy_a = p[1], strategy_b = p[2], r, stringsAsFactors = FALSE)
  })
  out <- do.call(rbind, rows)
  rownames(out) <- NULL
  out
}

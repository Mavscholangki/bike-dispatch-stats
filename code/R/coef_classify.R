# 逻辑回归分类模型的系数、优势比（OR）提取与逐项解读。

COEF_CLASSIFY_COLS <- c("term", "estimate", "std_error", "odds_ratio", "p_value")

# 各类别变量参照水平表，供文档与前端页面共用。
classify_ref_levels <- function() {
  data.frame(
    variable = c("time_slot", "date_type", "weather_f", "season_f", "yr_f"),
    label = c("业务时段", "日期类型", "天气等级", "季节", "年份"),
    reference = c("日间（10–15 时）", "普通工作日", "晴（合并前 1 级）", "冬（season = 1）", "2011（yr = 0）"),
    reason = c(
      "样本充足且正例率约 28.5%，规避深夜零正例造成的完全分离",
      "作为基准工作模式对比部分放假日、全民节假日与周末",
      "好天气基准，雾阴/雨雪的 OR < 1 直观反映恶劣天气衰减比例",
      "需求低谷基准，春夏秋 OR > 1 反映季节抬升倍数",
      "基期年份，2012 年 OR 反映系统扩张带来的基线抬升"
    ),
    stringsAsFactors = FALSE
  )
}

# 从完整 glm 对象提取系数、标准误、优势比 exp(estimate) 与 Wald p 值。
extract_classify_coef <- function(model) {
  if (!inherits(model, "glm")) {
    stop("model 必须是 glm 对象", call. = FALSE)
  }

  coef_mat <- summary(model)$coefficients
  estimate <- as.numeric(coef_mat[, "Estimate"])
  std_error <- as.numeric(coef_mat[, "Std. Error"])
  p_value <- as.numeric(coef_mat[, "Pr(>|z|)"])

  out <- data.frame(
    term = rownames(coef_mat),
    estimate = estimate,
    std_error = std_error,
    odds_ratio = exp(estimate),
    p_value = p_value,
    stringsAsFactors = FALSE
  )
  rownames(out) <- NULL
  assert_coef_classify(out)
  out
}

# 校验系数与优势比表结构。
assert_coef_classify <- function(x) {
  if (!is.data.frame(x)) stop("coef_classify 必须是 data.frame", call. = FALSE)
  if (!identical(names(x), COEF_CLASSIFY_COLS)) {
    stop("coef_classify 的列必须恰好为 ", paste(COEF_CLASSIFY_COLS, collapse = ", "), call. = FALSE)
  }
  if (!is.character(x$term) || anyNA(x$term) || any(!nzchar(x$term))) {
    stop("term 必须是非空字符且无缺失", call. = FALSE)
  }
  for (col in c("estimate", "std_error", "odds_ratio", "p_value")) {
    if (!is.numeric(x[[col]]) || anyNA(x[[col]])) {
      stop(col, " 必须是无缺失的数值", call. = FALSE)
    }
  }
  if (any(x$odds_ratio <= 0)) stop("odds_ratio 必须为正数", call. = FALSE)
  if (any(x$p_value < 0 | x$p_value > 1)) stop("p_value 必须在 0 到 1 之间", call. = FALSE)
  invisible(TRUE)
}

# 为单个系数生成一句话业务解读（数值由输入动态拼入，不硬编码）。
explain_classify_term <- function(term, estimate, odds_ratio, p_value) {
  sig_note <- if (p_value >= 0.05) {
    sprintf("（p = %.3f，统计上不显著）", p_value)
  } else if (p_value < 0.001) {
    "（p < 0.001）"
  } else {
    sprintf("（p = %.4f）", p_value)
  }

  fmt_or <- function(x) {
    if (x >= 10) sprintf("%.1f 倍", x)
    else if (x >= 1) sprintf("%.2f 倍（上升 %.1f%%）", x, (x - 1) * 100)
    else sprintf("%.2f 倍（下降 %.1f%%）", x, (1 - x) * 100)
  }

  if (identical(term, "(Intercept)")) {
    return(sprintf("基准情景（日间/普通工作日/晴/冬/2011 且连续项为 0）的基准优势比为 %.4f%s。", odds_ratio, sig_note))
  }
  if (identical(term, "temp_c")) {
    return(sprintf("气温每升高 1°C，高负荷优势变为原来的 %s%s。", fmt_or(odds_ratio), sig_note))
  }
  if (identical(term, "hum_pct")) {
    return(sprintf("相对湿度每升高 1 个百分点，高负荷优势变为原来的 %s%s。", fmt_or(odds_ratio), sig_note))
  }
  if (identical(term, "windspeed")) {
    return(sprintf("风速每升高 1 km/h，高负荷优势变为原来的 %s%s。", fmt_or(odds_ratio), sig_note))
  }
  if (identical(term, "nonwork_morning")) {
    return(sprintf("非工作日早高峰交互项：周末/全民节假日早高峰高负荷优势额外降至工作日的 %.3f 倍%s。", odds_ratio, sig_note))
  }
  if (identical(term, "nonwork_daytime")) {
    return(sprintf("非工作日日间交互项：周末/全民节假日日间休闲需求集中，高负荷优势放大为工作日的 %s%s。", fmt_or(odds_ratio), sig_note))
  }
  if (identical(term, "nonwork_evening")) {
    return(sprintf("非工作日晚高峰交互项：用于与早高峰/日间横向对比，优势比为 %.2f 倍%s。", odds_ratio, sig_note))
  }

  factor_map <- list(
    time_slot = "日间",
    date_type = "普通工作日",
    weather_f = "晴",
    season_f = "冬",
    yr_f = "2011"
  )
  for (v in names(factor_map)) {
    if (startsWith(term, v) && nchar(term) > nchar(v)) {
      lvl <- substring(term, nchar(v) + 1L)
      ref <- factor_map[[v]]
      if (identical(v, "date_type") && identical(lvl, "部分放假日")) {
        return(sprintf("相对「%s」，「%s」优势比为 %s，验证部分放假日通勤高负荷规律与工作日接近%s。", ref, lvl, fmt_or(odds_ratio), sig_note))
      }
      return(sprintf("相对参照水平「%s」，「%s」的高负荷优势变为原来的 %s%s。", ref, lvl, fmt_or(odds_ratio), sig_note))
    }
  }

  sprintf("系数 %.4f，对应优势比 %.3f%s。", estimate, odds_ratio, sig_note)
}

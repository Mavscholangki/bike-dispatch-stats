# 日期类型与天气对小时租借量的双因素方差分析。
#
# 计数右偏，主分析用 log1p(cnt)，原始 cnt 尺度一并输出作对照。
# 按 date_type -> weathersit -> 交互项 的顺序做 Type I 平方和。

anova_date_weather <- function(x) {
  required <- c("date_type", "weathersit", "cnt")
  missing <- setdiff(required, names(x))
  if (length(missing) > 0) {
    stop("缺列：", paste(missing, collapse = ", "), call. = FALSE)
  }
  if (!is.factor(x$date_type)) stop("date_type 必须是因子", call. = FALSE)
  if (!is.factor(x$weathersit)) stop("weathersit 必须是因子", call. = FALSE)
  if (anyNA(x$cnt)) stop("cnt 存在缺失", call. = FALSE)

  responses <- list("log1p(cnt)" = log1p(x$cnt), "cnt" = x$cnt)
  rows <- lapply(names(responses), function(name) {
    fit <- stats::aov(responses[[name]] ~ date_type * weathersit, data = x)
    tab <- stats::anova(fit)
    terms <- setdiff(rownames(tab), "Residuals")
    ss_res <- stats::deviance(fit)
    df_res <- stats::df.residual(fit)

    out <- data.frame(
      response = name,
      term = terms,
      df = tab[terms, "Df"],
      sumsq = tab[terms, "Sum Sq"],
      meansq = tab[terms, "Mean Sq"],
      F = tab[terms, "F value"],
      p_value = tab[terms, "Pr(>F)"],
      partial_eta_sq = tab[terms, "Sum Sq"] / (tab[terms, "Sum Sq"] + ss_res),
      stringsAsFactors = FALSE
    )
    rbind(out, data.frame(
      response = name,
      term = "Residuals",
      df = df_res,
      sumsq = ss_res,
      meansq = ss_res / df_res,
      F = NA_real_,
      p_value = NA_real_,
      partial_eta_sq = NA_real_
    ))
  })

  out <- do.call(rbind, rows)
  rownames(out) <- NULL
  out
}

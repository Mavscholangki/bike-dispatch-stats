# 模型选择对照实验。
#
# 在同一个训练/测试划分上比较若干设定，判断加入气温二次项与交互项是否值得：
#   - 响应统一为 log1p(target)，用 lm() 拟合，与原对数线性模型一致；
#   - AIC 与调整 R² 在 log1p 尺度上计算；
#   - RMSE/MAE 用 expm1() 反变换回原始计数尺度，再截断到 0，与生产口径一致。
#
# 使用前先 source code/R/fit_demand.R（build_demand_features 与 demand_metrics）。

# 候选设定。reference 是取舍时的对照候选：测试集 RMSE 低于对照且被最终模型包含才记为「采纳」。
# 交互项都建立在「含气温二次项」的设定之上，避免把二次项与交互项的效果混在一起。
selection_candidates <- function() {
  data.frame(
    candidate = c("baseline", "temp_sq", "temp_sq_date_hr", "temp_sq_weather_temp"),
    label = c(
      "基线（无气温二次项）",
      "加气温二次项",
      "二次项 + 日期类型×时段",
      "二次项 + 天气×气温"
    ),
    rhs = c(
      "~ yr + mnth + temp_c + hum_pct + windspeed + hr + date_type + weathersit",
      "~ yr + mnth + temp_c + temp_c_sq + hum_pct + windspeed + hr + date_type + weathersit",
      paste0(
        "~ yr + mnth + temp_c + temp_c_sq + hum_pct + windspeed + hr + ",
        "date_type + weathersit + date_type:hr"
      ),
      paste0(
        "~ yr + mnth + temp_c + temp_c_sq + hum_pct + windspeed + hr + ",
        "date_type + weathersit + weathersit:temp_c"
      )
    ),
    reference = c(NA_character_, "baseline", "temp_sq", "temp_sq"),
    stringsAsFactors = FALSE
  )
}

SELECTION_COLS <- c(
  "target", "candidate", "label", "reference", "aic", "adj_r2",
  "train_rmse", "train_mae", "test_rmse", "test_mae", "decision"
)

# 按候选设定的右端项拟合一个对数线性模型。
fit_selection_model <- function(d, target, rhs) {
  if (!is.character(target) || length(target) != 1 || !target %in% DEMAND_TARGETS) {
    stop("target 只能是 registered 或 casual", call. = FALSE)
  }
  if (!is.character(rhs) || length(rhs) != 1 || !startsWith(rhs, "~")) {
    stop("rhs 必须是形如 ~ x1 + x2 的公式右端项", call. = FALSE)
  }

  dat <- build_demand_features(d)
  dat[[target]] <- d[[target]]

  form <- stats::as.formula(paste0("log1p(", target, ") ", rhs), env = globalenv())
  stats::lm(form, data = dat)
}

# 模型在训练集与测试集上的指标。
selection_metrics <- function(model, train, test, target) {
  if (!inherits(model, "lm")) {
    stop("model 必须是 lm 对象", call. = FALSE)
  }

  pred_train <- pmax(0, expm1(stats::predict(model, newdata = build_demand_features(train))))
  pred_test <- pmax(0, expm1(stats::predict(model, newdata = build_demand_features(test))))

  m_train <- demand_metrics(train[[target]], pred_train)
  m_test <- demand_metrics(test[[target]], pred_test)

  data.frame(
    aic = as.numeric(stats::AIC(model)),
    adj_r2 = as.numeric(summary(model)$adj.r.squared),
    train_rmse = m_train$rmse,
    train_mae = m_train$mae,
    test_rmse = m_test$rmse,
    test_mae = m_test$mae,
    stringsAsFactors = FALSE
  )
}

# 单个目标下遍历全部候选设定。最终模型取测试集 RMSE 最小的候选；
# decision 仅在「测试集 RMSE 低于对照」且「设定被最终模型包含」时记为「采纳」，
# 否则「不采纳」；baseline 本身记为「参照」。
run_model_selection <- function(train, test, target, candidates = selection_candidates()) {
  rows <- lapply(seq_len(nrow(candidates)), function(i) {
    spec <- candidates[i, , drop = FALSE]
    model <- fit_selection_model(train, target, spec$rhs)
    metrics <- selection_metrics(model, train, test, target)
    cbind(
      data.frame(
        target = target,
        candidate = spec$candidate,
        label = spec$label,
        reference = spec$reference,
        stringsAsFactors = FALSE
      ),
      metrics
    )
  })
  out <- do.call(rbind, rows)

  rmse_by_candidate <- stats::setNames(out$test_rmse, out$candidate)
  # 最终模型取测试集 RMSE 最小的候选；只有被最终模型包含的设定才记为「采纳」。
  best <- out$candidate[which.min(out$test_rmse)]
  best_terms <- attr(
    stats::terms(stats::as.formula(candidates$rhs[candidates$candidate == best])),
    "term.labels"
  )
  out$decision <- vapply(seq_len(nrow(out)), function(i) {
    ref <- out$reference[i]
    if (is.na(ref)) return("参照")
    terms_i <- attr(stats::terms(stats::as.formula(candidates$rhs[i])), "term.labels")
    improved <- out$test_rmse[i] < rmse_by_candidate[[ref]]
    in_final <- all(terms_i %in% best_terms)
    if (improved && in_final) "采纳" else "不采纳"
  }, character(1))

  rownames(out) <- NULL
  out[, SELECTION_COLS, drop = FALSE]
}

# 两个目标合并的对照表：每个目标 4 行，共 8 行。
run_model_selection_all <- function(train, test, targets = DEMAND_TARGETS,
                                    candidates = selection_candidates()) {
  out <- do.call(rbind, lapply(targets, function(target) {
    run_model_selection(train, test, target, candidates)
  }))
  rownames(out) <- NULL
  out
}

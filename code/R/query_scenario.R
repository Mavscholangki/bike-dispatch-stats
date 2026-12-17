# 基于贝叶斯网络的情景条件概率查询与差异解释。
# 依赖 code/R/fit_bn.R 的 bn_joint_table() 与 features_classify.R 中的因子水平常量。

# 校验并标准化情景证据输入（未指定条件传 NULL，推理时自动边缘化）。
normalize_bn_evidence <- function(date_type = NULL, time_slot = NULL,
                                  weather = NULL, season = NULL) {
  out <- list()

  if (!is.null(date_type)) {
    val <- as.character(date_type)
    if (length(val) != 1L || is.na(val) || !val %in% DATE_TYPES) {
      stop("date_type 必须是 ", paste(DATE_TYPES, collapse = " / "), " 之一", call. = FALSE)
    }
    out$date_type <- val
  }

  if (!is.null(time_slot)) {
    val <- as.character(time_slot)
    if (length(val) != 1L || is.na(val) || !val %in% TIME_SLOTS) {
      stop("time_slot 必须是 ", paste(TIME_SLOTS, collapse = " / "), " 之一", call. = FALSE)
    }
    out$time_slot <- val
  }

  if (!is.null(weather)) {
    if (is.numeric(weather) && length(weather) == 1L && weather %in% 1:3) {
      val <- CLASSIFY_WEATHER_LABELS[as.integer(weather)]
    } else {
      val <- as.character(weather)
    }
    if (length(val) != 1L || is.na(val) || !val %in% CLASSIFY_WEATHER_LABELS) {
      stop("weather 必须是 ", paste(CLASSIFY_WEATHER_LABELS, collapse = " / "), " 之一", call. = FALSE)
    }
    out$weather_f <- val
  }

  if (!is.null(season)) {
    if (is.numeric(season) && length(season) == 1L && season %in% 1:4) {
      val <- CLASSIFY_SEASON_LABELS[as.integer(season)]
    } else {
      val <- as.character(season)
    }
    if (length(val) != 1L || is.na(val) || !val %in% CLASSIFY_SEASON_LABELS) {
      stop("season 必须是 ", paste(CLASSIFY_SEASON_LABELS, collapse = " / "), " 之一", call. = FALSE)
    }
    out$season_f <- val
  }

  out
}

# 从联合概率表中按证据筛选并计算精确条件概率 P(high_load = "high" | evidence)。
eval_joint_evidence <- function(jt, ev) {
  mask <- rep(TRUE, nrow(jt))
  for (nm in names(ev)) {
    mask <- mask & (jt[[nm]] == ev[[nm]])
  }
  sub <- jt[mask, , drop = FALSE]
  ev_prob <- sum(sub$.prob)
  if (!is.finite(ev_prob) || ev_prob <= 0) {
    stop("给定证据组合的联合概率为 0，请检查 Bayes 平滑参数", call. = FALSE)
  }
  high_prob <- sum(sub$.prob[sub[[BN_TARGET_NODE]] == "high"]) / ev_prob
  list(prob = high_prob, evidence_prob = ev_prob)
}

SCENARIO_NODE_ZH <- c(
  date_type = "日期类型",
  time_slot = "业务时段",
  weather_f = "天气等级",
  season_f = "季节"
)

# 对单个情景返回条件概率、与全样本先验概率的差值及各条件贡献说明。
query_scenario <- function(bn_fit, date_type = NULL, time_slot = NULL,
                           weather = NULL, season = NULL) {
  if (!inherits(bn_fit, "bn.fit")) {
    stop("bn_fit 必须是 bn.fit 对象", call. = FALSE)
  }

  ev <- normalize_bn_evidence(
    date_type = date_type,
    time_slot = time_slot,
    weather = weather,
    season = season
  )
  jt <- bn_joint_table(bn_fit)

  prior <- eval_joint_evidence(jt, list())$prob
  full_res <- eval_joint_evidence(jt, ev)

  # 逐项移除单个条件（留一法）度量该证据在当前组合下的边际贡献。
  contrib <- if (length(ev) > 0L) {
    vapply(names(ev), function(nm) {
      without <- ev[setdiff(names(ev), nm)]
      full_res$prob - eval_joint_evidence(jt, without)$prob
    }, numeric(1))
  } else {
    numeric(0)
  }

  ev_desc <- if (length(ev) == 0L) {
    "未限定任何条件（先验边缘分布）"
  } else {
    paste(sprintf("%s=%s", SCENARIO_NODE_ZH[names(ev)], unlist(ev)), collapse = "，")
  }

  contrib_desc <- if (length(contrib) > 0L) {
    parts <- sprintf(
      "%s（%s）使概率 %+.1f 个百分点",
      SCENARIO_NODE_ZH[names(contrib)],
      unlist(ev[names(contrib)]),
      100 * contrib
    )
    paste0("；其中各条件边际贡献：", paste(parts, collapse = "、"))
  } else {
    ""
  }

  rare_note <- if (full_res$evidence_prob < 1e-4) {
    "（该组合在训练集中极罕见或未出现，概率已由 Bayes 平滑先验稳健外推）"
  } else {
    ""
  }

  explanation <- sprintf(
    "情景【%s】下高负荷条件概率为 %.1f%%，较全样本无条件均值（%.1f%%）变化 %+.1f 个百分点%s%s。",
    ev_desc, 100 * full_res$prob, 100 * prior, 100 * (full_res$prob - prior),
    contrib_desc, rare_note
  )

  list(
    prob = full_res$prob,
    prior = prior,
    delta = full_res$prob - prior,
    evidence_prob = full_res$evidence_prob,
    evidence = ev,
    contributions = contrib,
    explanation = explanation
  )
}

# 比较两组不同证据，量化并说明差异来源。
compare_scenarios <- function(bn_fit, scenario_a, scenario_b) {
  if (!inherits(bn_fit, "bn.fit")) {
    stop("bn_fit 必须是 bn.fit 对象", call. = FALSE)
  }
  if (!is.list(scenario_a) || !is.list(scenario_b)) {
    stop("scenario_a 与 scenario_b 必须是 list", call. = FALSE)
  }

  res_a <- do.call(query_scenario, c(list(bn_fit = bn_fit), scenario_a))
  res_b <- do.call(query_scenario, c(list(bn_fit = bn_fit), scenario_b))
  diff_prob <- res_b$prob - res_a$prob

  all_keys <- union(names(res_a$evidence), names(res_b$evidence))
  changed_keys <- Filter(function(k) {
    !identical(res_a$evidence[[k]], res_b$evidence[[k]])
  }, all_keys)

  jt <- bn_joint_table(bn_fit)
  step_notes <- character()
  cur_ev <- res_a$evidence
  cur_p <- res_a$prob

  for (k in changed_keys) {
    next_ev <- cur_ev
    if (k %in% names(res_b$evidence)) {
      next_ev[[k]] <- res_b$evidence[[k]]
    } else {
      next_ev[[k]] <- NULL
    }
    next_p <- eval_joint_evidence(jt, next_ev)$prob
    delta_k <- next_p - cur_p
    from_val <- if (k %in% names(res_a$evidence)) res_a$evidence[[k]] else "未限定"
    to_val <- if (k %in% names(res_b$evidence)) res_b$evidence[[k]] else "未限定"
    step_notes <- c(step_notes, sprintf(
      "%s由「%s」改为「%s」带来 %+.1f 个百分点变化",
      SCENARIO_NODE_ZH[[k]], from_val, to_val, 100 * delta_k
    ))
    cur_ev <- next_ev
    cur_p <- next_p
  }

  explanation <- if (length(step_notes) == 0L) {
    sprintf("两组证据相同，高负荷条件概率均为 %.1f%%。", 100 * res_a$prob)
  } else {
    sprintf(
      "情景 B（%.1f%%）相对情景 A（%.1f%%）总变化 %+.1f 个百分点，差异来源：%s。",
      100 * res_b$prob, 100 * res_a$prob, 100 * diff_prob,
      paste(step_notes, collapse = "；")
    )
  }

  list(
    prob_a = res_a$prob,
    prob_b = res_b$prob,
    diff = diff_prob,
    changed_factors = changed_keys,
    explanation = explanation
  )
}

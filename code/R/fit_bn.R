# 高负荷预警离散贝叶斯网络：结构学习、参数学习、精确概率推理与结构图导出。
# 依赖 code/R/features_classify.R 提供的离散因子定义。

BN_PREDICTOR_NODES <- c("season_f", "date_type", "time_slot", "weather_f")
BN_TARGET_NODE <- "high_load"
BN_NODES <- c(BN_PREDICTOR_NODES, BN_TARGET_NODE)
BN_HIGH_LEVELS <- c("normal", "high")

# 构造贝叶斯网络使用的纯离散数据框，复用 features_classify() 的编码口径。
build_bn_data <- function(d, label = NULL) {
  feat <- features_classify(d)
  out <- feat[, BN_PREDICTOR_NODES, drop = FALSE]

  if (!is.null(label)) {
    if (!is.numeric(label) || length(label) != nrow(out)) {
      stop("label 必须是与输入行数等长的数值向量", call. = FALSE)
    }
    if (anyNA(label) || !all(label %in% c(0, 1))) {
      stop("label 只能取 0 或 1", call. = FALSE)
    }
    out[[BN_TARGET_NODE]] <- factor(
      ifelse(label == 1L, "high", "normal"),
      levels = BN_HIGH_LEVELS
    )
  }

  out
}

# 领域黑名单：禁止结果反向指向环境/日历节点，禁止日历/时段指向季节或天气。
bn_domain_blacklist <- function() {
  bl <- rbind(
    data.frame(from = BN_TARGET_NODE, to = BN_PREDICTOR_NODES, stringsAsFactors = FALSE),
    data.frame(from = c("date_type", "time_slot", "weather_f"), to = "season_f", stringsAsFactors = FALSE),
    data.frame(from = c("time_slot", "weather_f"), to = "date_type", stringsAsFactors = FALSE),
    data.frame(from = c("date_type", "time_slot"), to = "weather_f", stringsAsFactors = FALSE),
    data.frame(from = "weather_f", to = "time_slot", stringsAsFactors = FALSE)
  )
  rownames(bl) <- NULL
  bl
}

# 领域白名单：强制保留天气对高负荷状态的有向边，避免 BIC 惩罚将物理天气效应剪除。
bn_domain_whitelist <- function() {
  data.frame(from = "weather_f", to = BN_TARGET_NODE, stringsAsFactors = FALSE)
}

# 拟合离散贝叶斯网络：爬山法结构学习 + 贝叶斯参数平滑估计（避免零概率/NaN）。
fit_bn <- function(d, label, iss = 10) {
  if (!is.numeric(iss) || length(iss) != 1L || is.na(iss) || iss <= 0) {
    stop("iss 必须是正数", call. = FALSE)
  }
  bn_dat <- build_bn_data(d, label = label)
  if (length(unique(bn_dat[[BN_TARGET_NODE]])) < 2L) {
    stop("训练集 label 必须同时包含正例与负例", call. = FALSE)
  }

  dag <- bnlearn::hc(
    bn_dat,
    score = "bic",
    blacklist = bn_domain_blacklist(),
    whitelist = bn_domain_whitelist()
  )
  bnlearn::bn.fit(dag, data = bn_dat, method = "bayes", iss = iss)
}

# 由 bn.fit 的全部条件概率表（CPT）计算 5 节点联合概率分布表。
bn_joint_table <- function(bn_fit) {
  if (!inherits(bn_fit, "bn.fit")) {
    stop("bn_fit 必须是 bn.fit 对象", call. = FALSE)
  }

  nodes <- names(bn_fit)
  lvls <- lapply(nodes, function(nm) {
    dn <- dimnames(bn_fit[[nm]]$prob)
    dn[[1L]]
  })
  names(lvls) <- nodes

  grid <- expand.grid(lvls, KEEP.OUT.ATTRS = FALSE, stringsAsFactors = FALSE)
  prob <- rep(1, nrow(grid))

  for (nm in nodes) {
    cpt <- bn_fit[[nm]]$prob
    dn <- dimnames(cpt)
    cols <- names(dn)
    if (length(cols) <= 1L) {
      idx <- match(grid[[nm]], dn[[1L]])
      prob <- prob * as.numeric(cpt[idx])
    } else {
      idx_mat <- do.call(cbind, lapply(seq_along(cols), function(j) {
        match(grid[[cols[j]]], dn[[j]])
      }))
      prob <- prob * as.numeric(cpt[idx_mat])
    }
  }

  total <- sum(prob)
  if (!is.finite(total) || total <= 0) {
    stop("联合概率表归一化失败", call. = FALSE)
  }
  grid$.prob <- prob / total
  grid
}

# 基于联合概率表计算精确条件概率 P(high_load = "high" | 全部观测节点)，无蒙特卡洛抖动。
predict_bn <- function(bn_fit, d) {
  if (!inherits(bn_fit, "bn.fit")) {
    stop("bn_fit 必须是 bn.fit 对象", call. = FALSE)
  }

  obs <- build_bn_data(d)
  jt <- bn_joint_table(bn_fit)

  key_cols <- BN_PREDICTOR_NODES
  jt_key <- do.call(paste, c(jt[key_cols], list(sep = "\r")))
  is_high <- jt[[BN_TARGET_NODE]] == "high"

  p_high <- tapply(jt$.prob * as.numeric(is_high), jt_key, sum)
  p_all <- tapply(jt$.prob, jt_key, sum)
  cond_prob <- p_high / p_all

  obs_key <- do.call(paste, c(lapply(obs[key_cols], as.character), list(sep = "\r")))
  prob <- as.numeric(cond_prob[obs_key])
  pmin(1, pmax(0, prob))
}

# 导出学到的网络有向边表。
bn_arcs_table <- function(bn_fit) {
  if (!inherits(bn_fit, "bn.fit")) {
    stop("bn_fit 必须是 bn.fit 对象", call. = FALSE)
  }
  arcs <- bnlearn::arcs(bn_fit)
  data.frame(from = arcs[, "from"], to = arcs[, "to"], stringsAsFactors = FALSE)
}

# 绘制贝叶斯网络结构图并保存至指定路径。
plot_bn_dag <- function(bn_fit, out_path) {
  if (!inherits(bn_fit, "bn.fit")) {
    stop("bn_fit 必须是 bn.fit 对象", call. = FALSE)
  }

  coords <- data.frame(
    node = BN_NODES,
    label = c(
      "季节\n(season_f)",
      "日期类型\n(date_type)",
      "业务时段\n(time_slot)",
      "天气等级\n(weather_f)",
      "高负荷状态\n(high_load)"
    ),
    x = c(1.0, 2.3, 3.7, 5.0, 3.0),
    y = c(2.6, 2.6, 2.6, 2.6, 1.1),
    role = c("环境", "日历", "时段", "天气", "目标"),
    stringsAsFactors = FALSE
  )

  arcs <- bn_arcs_table(bn_fit)
  edges <- merge(arcs, coords[, c("node", "x", "y")], by.x = "from", by.y = "node")
  names(edges)[names(edges) %in% c("x", "y")] <- c("x_from", "y_from")
  edges <- merge(edges, coords[, c("node", "x", "y")], by.x = "to", by.y = "node")
  names(edges)[names(edges) %in% c("x", "y")] <- c("x_to", "y_to")

  dx <- edges$x_to - edges$x_from
  dy <- edges$y_to - edges$y_from
  dist <- sqrt(dx^2 + dy^2)
  pad_x <- 0.34
  pad_y <- 0.24
  shrink_start <- pmin(0.28, pad_x / pmax(dist, 1e-6))
  shrink_end <- pmin(0.28, (pad_x + 0.04) / pmax(dist, 1e-6))
  edges$x1 <- edges$x_from + dx * shrink_start
  edges$y1 <- edges$y_from + dy * shrink_start + ifelse(abs(dy) < 0.1, 0.08, 0)
  edges$x2 <- edges$x_to - dx * shrink_end
  edges$y2 <- edges$y_to - dy * shrink_end + ifelse(abs(dy) < 0.1, 0.08, 0)
  # 对水平同层边使用轻度弧度，避免跨节点穿行。
  horiz <- abs(dy) < 0.1

  base_font <- if (identical(Sys.info()[["sysname"]], "Windows")) "Microsoft YaHei" else ""

  p <- ggplot2::ggplot() +
    ggplot2::geom_segment(
      data = edges[!horiz, , drop = FALSE],
      ggplot2::aes(x = x1, y = y1, xend = x2, yend = y2),
      arrow = ggplot2::arrow(length = ggplot2::unit(0.25, "cm"), type = "closed"),
      linewidth = 0.85,
      color = "#3B5B78"
    ) +
    ggplot2::geom_curve(
      data = edges[horiz, , drop = FALSE],
      ggplot2::aes(x = x1, y = y1, xend = x2, yend = y2),
      curvature = -0.25,
      arrow = ggplot2::arrow(length = ggplot2::unit(0.25, "cm"), type = "closed"),
      linewidth = 0.85,
      color = "#5A7D9A"
    ) +
    ggplot2::geom_label(
      data = coords,
      ggplot2::aes(x = x, y = y, label = label, fill = role),
      size = 3.8,
      fontface = "bold",
      family = base_font,
      label.padding = ggplot2::unit(0.45, "lines"),
      label.r = ggplot2::unit(0.2, "lines"),
      color = "#1A2530"
    ) +
    ggplot2::scale_fill_manual(
      values = c(
        "环境" = "#E8F1F5",
        "日历" = "#E8F1F5",
        "时段" = "#E8F1F5",
        "天气" = "#FCEFD9",
        "目标" = "#F8D7DA"
      ),
      guide = "none"
    ) +
    ggplot2::coord_cartesian(xlim = c(0.3, 5.7), ylim = c(0.5, 3.4)) +
    ggplot2::labs(
      title = "高负荷预警贝叶斯网络有向无环图（DAG）",
      subtitle = sprintf("5 个离散节点，%d 条有向边（爬山法 BIC + 领域因果约束，Bayes 平滑 iss = 10）", nrow(arcs))
    ) +
    ggplot2::theme_void(base_family = base_font, base_size = 11) +
    ggplot2::theme(
      plot.title = ggplot2::element_text(face = "bold", hjust = 0.5, margin = ggplot2::margin(t = 8, b = 4)),
      plot.subtitle = ggplot2::element_text(hjust = 0.5, color = "#4A5568", margin = ggplot2::margin(b = 8)),
      plot.background = ggplot2::element_rect(fill = "white", color = NA)
    )

  dir.create(dirname(out_path), recursive = TRUE, showWarnings = FALSE)
  ggplot2::ggsave(out_path, plot = p, width = 8.5, height = 4.6, dpi = 160, bg = "white")
  invisible(out_path)
}

# 三模型（逻辑回归、朴素贝叶斯、贝叶斯网络）ROC 曲线组装与绘制。
# 依赖 pROC 与 ggplot2；输入由 scores.csv 与 classify_metrics.csv 口径组成。

CLASSIFY_MODEL_LABELS <- c(
  classify_lr = "逻辑回归",
  classify_nb = "朴素贝叶斯",
  classify_bn = "贝叶斯网络"
)

# 计算单个或多模型的 ROC 曲线点集（按 1 - 特异度 即 FPR 升序排列）。
compute_roc_df <- function(scores_df) {
  if (!is.data.frame(scores_df) || nrow(scores_df) == 0L) {
    stop("scores_df 必须是非空 data.frame", call. = FALSE)
  }
  req <- c("model", "prob", "label")
  miss <- setdiff(req, names(scores_df))
  if (length(miss) > 0L) {
    stop("scores_df 缺列：", paste(miss, collapse = ", "), call. = FALSE)
  }

  models <- unique(scores_df$model)
  parts <- lapply(models, function(m) {
    sub <- scores_df[scores_df$model == m, , drop = FALSE]
    roc_obj <- pROC::roc(
      response = sub$label,
      predictor = sub$prob,
      quiet = TRUE,
      direction = "<"
    )
    auc_val <- as.numeric(pROC::auc(roc_obj))
    df <- data.frame(
      model = m,
      fpr = 1 - as.numeric(roc_obj$specificities),
      tpr = as.numeric(roc_obj$sensitivities),
      auc = auc_val,
      stringsAsFactors = FALSE
    )
    df <- df[order(df$fpr, df$tpr), , drop = FALSE]
    df
  })

  out <- do.call(rbind, parts)
  rownames(out) <- NULL
  out
}

# 绘制三模型 ROC 对比图（含图例与 AUC 标注）并导出至 PNG。
plot_roc_curves <- function(scores_df, out_path) {
  roc_df <- compute_roc_df(scores_df)

  auc_by_model <- tapply(roc_df$auc, roc_df$model, function(x) x[1L])
  ordered_models <- names(sort(auc_by_model, decreasing = TRUE))

  legend_labels <- vapply(ordered_models, function(m) {
    zh <- if (m %in% names(CLASSIFY_MODEL_LABELS)) CLASSIFY_MODEL_LABELS[[m]] else m
    sprintf("%s (AUC = %.4f)", zh, auc_by_model[[m]])
  }, character(1))
  names(legend_labels) <- ordered_models

  roc_df$model_legend <- factor(
    legend_labels[roc_df$model],
    levels = unname(legend_labels)
  )

  palette_vals <- c("#1B6CA8", "#D95F02", "#2A9D8F")
  if (length(ordered_models) <= length(palette_vals)) {
    color_map <- stats::setNames(palette_vals[seq_along(ordered_models)], unname(legend_labels))
  } else {
    color_map <- NULL
  }

  base_font <- if (identical(Sys.info()[["sysname"]], "Windows")) "Microsoft YaHei" else ""

  p <- ggplot2::ggplot(roc_df, ggplot2::aes(x = fpr, y = tpr, color = model_legend)) +
    ggplot2::geom_abline(
      intercept = 0, slope = 1, linetype = "dashed", color = "#94A3B8", linewidth = 0.6
    ) +
    ggplot2::geom_line(linewidth = 1.05) +
    ggplot2::coord_equal(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
    ggplot2::labs(
      title = "高负荷预警三模型 ROC 曲线对比（测试集）",
      subtitle = "基于同一套 day_random 训练/测试划分与 75% 分位高负荷标签",
      x = "假正例率（1 - 特异度，FPR）",
      y = "真正例率（召回率，TPR）",
      color = "模型与测试集 AUC"
    ) +
    ggplot2::theme_minimal(base_family = base_font, base_size = 11) +
    ggplot2::theme(
      plot.title = ggplot2::element_text(face = "bold"),
      plot.subtitle = ggplot2::element_text(color = "#4A5568"),
      legend.position = c(0.66, 0.22),
      legend.background = ggplot2::element_rect(fill = "white", color = "#CBD5E1", linewidth = 0.4),
      legend.title = ggplot2::element_text(face = "bold", size = 9.5),
      legend.text = ggplot2::element_text(size = 9.5),
      panel.grid.minor = ggplot2::element_blank(),
      plot.background = ggplot2::element_rect(fill = "white", color = NA)
    )

  if (!is.null(color_map)) {
    p <- p + ggplot2::scale_color_manual(values = color_map)
  }

  dir.create(dirname(out_path), recursive = TRUE, showWarnings = FALSE)
  ggplot2::ggsave(out_path, plot = p, width = 7.2, height = 6.2, dpi = 160, bg = "white")
  invisible(out_path)
}

# P4 策略评估页：三种投放策略对比（F14）、保障率权衡曲线（F15）、
# 残差诊断（F16）、模型优化记录（F17）、划分种子稳健性（D-7）。
# 落位：D-5。所有数字与图表都来自仓库内的脚本产物，不在页面里现算。
# 产物缺失时给出提示与重跑命令，不直接报错。

eval_root <- function() {
  dir <- normalizePath(getwd(), winslash = "/", mustWork = FALSE)
  while (!file.exists(file.path(dir, "data", "raw", "hour.csv"))) {
    parent <- dirname(dir)
    if (identical(parent, dir)) return(getwd())
    dir <- parent
  }
  dir
}

eval_dir <- eval_root()

source(file.path(eval_dir, "code", "R", "constants.R"))
source(file.path(eval_dir, "code", "R", "strategy.R"))

eval_need_file <- function(path, hint) {
  validate(need(file.exists(path), paste0("缺少 ", path, "。", hint)))
  path
}

eval_model_label <- function(name) {
  ifelse(name == "registered", "注册用户", "临时用户")
}

eval_strategy_label <- function(name) {
  out <- STRATEGY_NAMES[name]
  out[is.na(out)] <- name[is.na(out)]
  unname(out)
}

eval_format_pct <- function(x) {
  sprintf("%.1f%%", 100 * as.numeric(x))
}

eval_format_p <- function(p) {
  ifelse(is.na(p), "—", ifelse(p < 0.001, "<0.001", formatC(p, format = "f", digits = 4)))
}

eval_fmt_num <- function(x, digits = 2) formatC(as.numeric(x), format = "f", digits = digits)

mod_eval_ui <- function(id) {
  ns <- NS(id)
  tagList(
    # 图片容器约束：图片永远不超过内容宽度、按比例缩放、块级排布，
    # 与下方的表格之间保留明确间距，避免图片按原始像素撑开页面压住表格。
    tags$style(HTML("
      .eval-figure .shiny-image-output {
        height: auto !important;
      }
      .eval-figure img {
        display: block;
        max-width: 100%;
        height: auto !important;
      }
      .eval-figure {
        margin-bottom: 24px;
      }
      .eval-figure + .shiny-html-output,
      .eval-figure + .shiny-text-output {
        margin-top: 12px;
      }
    ")),
    h3("策略评估"),
    p("口径：所有数字与图表都由 code/scripts/25–28 生成，页面只读产物；
      细节见 docs/strategy-test.md、docs/tradeoff.md、docs/residual-diagnostic.md、
      docs/seed-robustness.md。"),
    tabsetPanel(
      id = ns("tabs"),
      tabPanel(
        "三策略对比",
        h4("三种投放策略（保障率统一 90%）"),
        tableOutput(ns("strategy_table")),
        textOutput(ns("strategy_note")),
        hr(),
        h4("策略间逐小时短缺的配对检验"),
        p("三种策略两两配对，对逐小时短缺序列做配对 t 检验与 Wilcoxon 符号秩检验。
          相邻小时高度相关，p 值偏乐观，只作方向判断的辅助。"),
        tableOutput(ns("paired_table"))
      ),
      tabPanel(
        "保障率权衡",
        h4("保障率 vs 期望短缺 / 期望冗余"),
        div(class = "eval-figure", imageOutput(ns("tradeoff_plot"))),
        tableOutput(ns("recommended_table")),
        textOutput(ns("recommended_note"))
      ),
      tabPanel(
        "残差诊断",
        h4("需求回归残差诊断（log1p 尺度，训练集）"),
        p("两个生产模型各一张 2×2 图：残差 vs 拟合值、学生化残差 QQ 图、
          尺度-位置图、学生化残差 vs 杠杆。"),
        h5("注册用户模型"),
        div(class = "eval-figure", imageOutput(ns("residual_registered_plot"))),
        h5("临时用户模型"),
        div(class = "eval-figure", imageOutput(ns("residual_casual_plot"))),
        tableOutput(ns("residual_summary_table"))
      ),
      tabPanel(
        "优化记录",
        h4("模型优化对照（基线 → 加气温二次项 → 加交互项）"),
        p("同一训练/测试划分下逐个设定对照，只有测试集 RMSE 严格低于参照才记为「采纳」；
          完整取舍理由见 docs/model-selection.md。"),
        tableOutput(ns("model_selection_table"))
      ),
      tabPanel(
        "划分稳健性",
        h4("20 个划分种子下的主指标"),
        p("按天分层随机划分对种子敏感，主指标报 20 个种子的范围与中位数，
          不报单个数；主划分种子 42 只作对照，不更换。"),
        tableOutput(ns("seed_table")),
        textOutput(ns("seed_note"))
      )
    )
  )
}

mod_eval_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    strategy_path <- file.path(eval_dir, "outputs", "strategy.csv")
    paired_path <- file.path(eval_dir, "outputs", "strategy_test.csv")
    recommended_path <- file.path(eval_dir, "outputs", "tradeoff_recommended.csv")
    tradeoff_png <- file.path(eval_dir, "report", "figs", "tradeoff.png")
    residual_registered_png <- file.path(eval_dir, "report", "figs", "residual_registered.png")
    residual_casual_png <- file.path(eval_dir, "report", "figs", "residual_casual.png")
    residual_summary_path <- file.path(eval_dir, "outputs", "residual_summary.csv")
    model_selection_path <- file.path(eval_dir, "outputs", "model_selection.csv")
    seed_path <- file.path(eval_dir, "outputs", "seed_robustness.csv")
    metrics_path <- file.path(eval_dir, "outputs", "metrics.csv")

    strategy_data <- reactive({
      eval_need_file(strategy_path, "请先运行 Rscript code/scripts/25_strategy_compare.R。")
      read.csv(strategy_path, stringsAsFactors = FALSE)
    })

    paired_data <- reactive({
      eval_need_file(paired_path, "请先运行 Rscript code/scripts/25_strategy_compare.R。")
      read.csv(paired_path, stringsAsFactors = FALSE)
    })

    recommended_data <- reactive({
      eval_need_file(recommended_path, "请先运行 Rscript code/scripts/27_tradeoff.R。")
      read.csv(recommended_path, stringsAsFactors = FALSE)
    })

    residual_summary_data <- reactive({
      eval_need_file(
        residual_summary_path, "请先运行 Rscript code/scripts/26_residual_diagnostics.R。"
      )
      read.csv(residual_summary_path, stringsAsFactors = FALSE)
    })

    model_selection_data <- reactive({
      eval_need_file(
        model_selection_path, "请先运行 Rscript code/scripts/23_model_selection.R。"
      )
      read.csv(model_selection_path, stringsAsFactors = FALSE)
    })

    output$strategy_table <- renderTable({
      cmp <- strategy_data()
      best <- cmp$strategy[which.max(cmp$fulfill_rate)]
      data.frame(
        策略 = eval_strategy_label(cmp$strategy),
        保障率 = eval_format_pct(cmp$level),
        平均投放量 = eval_fmt_num(cmp$mean_allocated),
        达标率 = eval_format_pct(cmp$fulfill_rate),
        平均短缺 = eval_fmt_num(cmp$mean_shortage),
        平均冗余 = eval_fmt_num(cmp$mean_surplus),
        推荐 = ifelse(cmp$strategy == best, "✓ 达标率最高", ""),
        check.names = FALSE
      )
    }, striped = TRUE, hover = TRUE, spacing = "s")

    output$strategy_note <- renderText({
      cmp <- strategy_data()
      best <- cmp$strategy[which.max(cmp$fulfill_rate)]
      hour_min <- cmp$strategy[which.min(cmp$mean_shortage)]
      # 从产物表计算权衡比，不手抄数字。
      ratio <- (cmp$mean_surplus[cmp$strategy == "hourly"] -
        cmp$mean_surplus[cmp$strategy == "dynamic"]) /
        (cmp$mean_shortage[cmp$strategy == "dynamic"] -
          cmp$mean_shortage[cmp$strategy == "hourly"])
      sprintf(
        "达标率最高：%s（%s）；平均短缺最低：%s（%.2f 辆/小时）。
        短缺与冗余不可兼得：%s 每比 %s 少 1 辆/小时短缺，约多付出 %.1f 辆/小时冗余（见 docs/strategy-test.md 结论）。",
        eval_strategy_label(best), eval_format_pct(cmp$fulfill_rate[cmp$strategy == best]),
        eval_strategy_label(hour_min), cmp$mean_shortage[cmp$strategy == hour_min],
        eval_strategy_label("hourly"), eval_strategy_label("dynamic"), ratio
      )
    })

    output$paired_table <- renderTable({
      tt <- paired_data()
      tt <- tt[tt$metric == "shortage", ]
      data.frame(
        配对 = paste(
          eval_strategy_label(tt$strategy_a), "vs", eval_strategy_label(tt$strategy_b)
        ),
        短缺差 = eval_fmt_num(tt$diff_mean),
        `t 检验 p` = eval_format_p(tt$t_p_value),
        `Wilcoxon p` = eval_format_p(tt$wilcoxon_p_value),
        check.names = FALSE
      )
    }, striped = TRUE, hover = TRUE, spacing = "s")

    output$tradeoff_plot <- renderImage(deleteFile = FALSE, {
      eval_need_file(tradeoff_png, "请先运行 Rscript code/scripts/27_tradeoff.R。")
      list(
        src = tradeoff_png, contentType = "image/png",
        # 原图 1600×1100，按比例缩到 880×605 显示，避免溢出遮挡下方内容。
        width = 880, height = 605, alt = "保障率权衡曲线", deleteFile = FALSE
      )
    })

    output$recommended_table <- renderTable({
      rec <- recommended_data()
      data.frame(
        指标 = c("推荐保障率", "平均备车数（辆/小时）", "期望短缺（辆/小时）", "期望冗余（辆/小时）"),
        数值 = c(
          eval_format_pct(rec$level), eval_fmt_num(rec$bikes),
          eval_fmt_num(rec$mean_shortage), eval_fmt_num(rec$mean_surplus)
        ),
        check.names = FALSE
      )
    }, striped = TRUE, hover = TRUE, spacing = "s")

    output$recommended_note <- renderText({
      rec <- recommended_data()
      sprintf(
        "推荐规则：%s。推荐点处边际收益 %.3f 低于全区间平均 %.3f（短缺降幅 / 冗余升幅），
        继续提高保障率减少短缺的效率低于平均水平。",
        rec$rule[1], rec$marginal[1], rec$average[1]
      )
    })

    output$residual_registered_plot <- renderImage(deleteFile = FALSE, {
      eval_need_file(
        residual_registered_png, "请先运行 Rscript code/scripts/26_residual_diagnostics.R。"
      )
      list(
        src = residual_registered_png, contentType = "image/png",
        # 原图 1600×1300，按比例缩到 880×715 显示，避免溢出遮挡下方内容。
        width = 880, height = 715, alt = "注册用户残差诊断图", deleteFile = FALSE
      )
    })

    output$residual_casual_plot <- renderImage(deleteFile = FALSE, {
      eval_need_file(
        residual_casual_png, "请先运行 Rscript code/scripts/26_residual_diagnostics.R。"
      )
      list(
        src = residual_casual_png, contentType = "image/png",
        # 原图 1600×1300，按比例缩到 880×715 显示，避免溢出遮挡下方内容。
        width = 880, height = 715, alt = "临时用户残差诊断图", deleteFile = FALSE
      )
    })

    output$residual_summary_table <- renderTable({
      rs <- residual_summary_data()
      data.frame(
        模型 = eval_model_label(rs$model),
        `训练样本` = rs$n,
        `标记行` = rs$n_flagged,
        `|残差|-拟合 Spearman` = eval_fmt_num(rs$spearman_rho, 3),
        `偏差最大的年-月` = sprintf(
          "%s（%s）", rs$worst_month, eval_fmt_num(rs$worst_month_mean_resid, 3)
        ),
        `偏差最大的温度十分位` = sprintf(
          "%s（%s）", rs$worst_temp_decile, eval_fmt_num(rs$worst_temp_decile_mean_resid, 3)
        ),
        check.names = FALSE
      )
    }, striped = TRUE, hover = TRUE, spacing = "s")

    output$model_selection_table <- renderTable({
      ms <- model_selection_data()
      data.frame(
        模型 = eval_model_label(ms$target),
        设定 = ms$label,
        参照 = ifelse(is.na(ms$reference), "—", ms$reference),
        AIC = eval_fmt_num(ms$aic, 1),
        测试RMSE = eval_fmt_num(ms$test_rmse),
        测试MAE = eval_fmt_num(ms$test_mae),
        结论 = ms$decision,
        check.names = FALSE
      )
    }, striped = TRUE, hover = TRUE, spacing = "s")

    seed_summary <- reactive({
      eval_need_file(seed_path, "请先运行 Rscript code/scripts/28_seed_robustness.R。")
      eval_need_file(
        metrics_path, "请先运行 Rscript code/scripts/17_fit_registered.R 与 18_fit_casual.R。"
      )
      sd <- read.csv(seed_path, stringsAsFactors = FALSE)
      metrics <- read.csv(metrics_path, stringsAsFactors = FALSE)
      do.call(rbind, lapply(unique(sd$model), function(m) {
        s <- sd[sd$model == m, ]
        main <- metrics[metrics$model == m & metrics$split == "test", ]
        if (nrow(main) == 0) {
          position <- "—"
          main_rmse <- NA_real_
          main_mae <- NA_real_
        } else {
          main_rmse <- main$rmse[1]
          main_mae <- main$mae[1]
          position <- if (main_rmse < min(s$rmse)) {
            "低于全部 20 个种子"
          } else if (main_rmse > max(s$rmse)) {
            "高于全部 20 个种子"
          } else {
            sprintf("20 个种子中第 %d 低", sum(s$rmse <= main_rmse))
          }
        }
        data.frame(
          model = m, min = min(s$rmse), median = stats::median(s$rmse),
          max = max(s$rmse), main_rmse = main_rmse, main_mae = main_mae,
          position = position, stringsAsFactors = FALSE
        )
      }))
    })

    output$seed_table <- renderTable({
      ss <- seed_summary()
      data.frame(
        模型 = eval_model_label(ss$model),
        `RMSE 范围（20 种子）` = sprintf(
          "%s – %s", eval_fmt_num(ss$min), eval_fmt_num(ss$max)
        ),
        `RMSE 中位数` = eval_fmt_num(ss$median),
        `主划分 RMSE（种子 42）` = eval_fmt_num(ss$main_rmse),
        `主划分位置` = ss$position,
        `主划分 MAE` = eval_fmt_num(ss$main_mae),
        check.names = FALSE
      )
    }, striped = TRUE, hover = TRUE, spacing = "s")

    output$seed_note <- renderText({
      ss <- seed_summary()
      edge <- ss$model[ss$position %in% c("低于全部 20 个种子", "高于全部 20 个种子")]
      if (length(edge) > 0) {
        sprintf(
          "注意：%s 的主划分指标落在 20 个种子范围之外，主划分上偏乐观/悲观；
          种子 42 按契约固定不更换，报告引用时以区间与中位数为准。",
          paste(eval_model_label(edge), collapse = "、")
        )
      } else {
        "主划分种子 42 的指标都在 20 个种子的区间内。"
      }
    })
  })
}

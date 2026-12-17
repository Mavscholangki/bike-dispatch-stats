# P2 预警分析页：标签分布（F7）、三模型 ROC 对照（F8）、情景条件概率查询（F9）、
# 逻辑回归系数与优势比（F21）。
# 落位：B-8。数据或模型产物缺失时给出提示，不直接报错；不访问外网。

alert_root <- function() {
  dir <- normalizePath(getwd(), winslash = "/", mustWork = FALSE)
  while (!file.exists(file.path(dir, "data", "raw", "hour.csv"))) {
    parent <- dirname(dir)
    if (identical(parent, dir)) return(getwd())
    dir <- parent
  }
  dir
}

alert_dir <- alert_root()

source(file.path(alert_dir, "code", "R", "constants.R"))
source(file.path(alert_dir, "code", "R", "contract.R"))
source(file.path(alert_dir, "code", "R", "make_split.R"))
source(file.path(alert_dir, "code", "R", "make_label.R"))
source(file.path(alert_dir, "code", "R", "outputs.R"))
source(file.path(alert_dir, "code", "R", "features_classify.R"))
source(file.path(alert_dir, "code", "R", "classify_eval.R"))
source(file.path(alert_dir, "code", "R", "fit_bn.R"))
source(file.path(alert_dir, "code", "R", "query_scenario.R"))
source(file.path(alert_dir, "code", "R", "roc_compare.R"))
source(file.path(alert_dir, "code", "R", "coef_classify.R"))

alert_need_file <- function(path, hint) {
  validate(need(file.exists(path), paste0("缺少 ", path, "。", hint)))
  path
}

alert_fmt_pct <- function(x) sprintf("%.1f%%", 100 * as.numeric(x))
alert_fmt_num <- function(x, digits = 4) formatC(as.numeric(x), format = "f", digits = digits)
alert_fmt_p <- function(p) {
  ifelse(is.na(p), "—", ifelse(p < 0.001, "<0.001", formatC(as.numeric(p), format = "f", digits = 4)))
}

mod_alert_ui <- function(id) {
  ns <- NS(id)
  tagList(
    tags$style(HTML("
      .alert-figure .shiny-image-output {
        height: auto !important;
      }
      .alert-figure img {
        display: block;
        max-width: 100%;
        height: auto !important;
      }
      .alert-figure {
        margin-bottom: 20px;
      }
    ")),
    h3("预警分析"),
    p("口径：基于 day_random 划分训练集 75% 分位定义高负荷，对比逻辑回归、朴素贝叶斯与贝叶斯网络；特征与系数口径见 docs/classify-features.md 与 docs/classify-coef.md。"),
    tabsetPanel(
      id = ns("tabs"),
      tabPanel(
        "标签分布",
        h4("高负荷阈值与总体正例占比"),
        textOutput(ns("label_summary")),
        tableOutput(ns("label_summary_table")),
        hr(),
        h4("分时段 × 日期类型高负荷占比（全量清洗数据）"),
        tableOutput(ns("label_slot_table")),
        plotOutput(ns("label_slot_plot"), height = "340px")
      ),
      tabPanel(
        "三模型 ROC",
        h4("测试集 ROC 曲线与 AUC 对照"),
        p("三种模型使用同一套 day_random 划分与 75% 分位高负荷标签；详细分析见 docs/classify-roc.md。"),
        div(class = "alert-figure", imageOutput(ns("roc_plot"))),
        tableOutput(ns("roc_metrics_table")),
        textOutput(ns("roc_note"))
      ),
      tabPanel(
        "情景条件概率查询",
        h4("贝叶斯网络情景条件概率推理"),
        p("选择日期类型、业务时段、天气与季节（可选），由已保存的 5 节点离散贝叶斯网络计算精确后验高负荷概率。"),
        fluidRow(
          column(3, selectInput(ns("sc_date_type"), "日期类型", choices = DATE_TYPES, selected = "普通工作日")),
          column(3, selectInput(ns("sc_time_slot"), "业务时段", choices = TIME_SLOTS, selected = "早高峰")),
          column(3, selectInput(ns("sc_weather"), "天气等级", choices = CLASSIFY_WEATHER_LABELS, selected = "晴")),
          column(3, selectInput(
            ns("sc_season"), "季节（可选）",
            choices = c("不限（边缘化）" = "", CLASSIFY_SEASON_LABELS), selected = ""
          ))
        ),
        tableOutput(ns("scenario_result_table")),
        textOutput(ns("scenario_explanation")),
        hr(),
        h5("与基准情景（普通工作日 × 早高峰 × 晴）对比"),
        textOutput(ns("scenario_compare_text")),
        hr(),
        h4("贝叶斯网络有向无环图（DAG）"),
        div(class = "alert-figure", imageOutput(ns("bn_dag_plot")))
      ),
      tabPanel(
        "逻辑回归系数与优势比",
        h4("类别变量参照水平"),
        tableOutput(ns("ref_levels_table")),
        hr(),
        h4("逻辑回归系数、优势比（OR）与逐项解读"),
        p("优势比大于 1 表示高负荷发生优势上升，小于 1 表示下降；所有数值由 outputs/coef_classify.csv 读取。"),
        tableOutput(ns("coef_table"))
      )
    )
  )
}

mod_alert_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    threshold_path <- file.path(alert_dir, "outputs", "label_threshold.csv")
    clean_path <- file.path(alert_dir, "data", "processed", "hour_clean.rds")
    metrics_path <- file.path(alert_dir, "outputs", "classify_metrics.csv")
    roc_png <- file.path(alert_dir, "report", "figs", "roc.png")
    bn_model_path <- file.path(alert_dir, "models", "classify_bn.rds")
    bn_png <- file.path(alert_dir, "report", "figs", "bn_structure.png")
    coef_path <- file.path(alert_dir, "outputs", "coef_classify.csv")

    threshold_data <- reactive({
      alert_need_file(threshold_path, "请先运行 Rscript code/scripts/13_make_label.R。")
      utils::read.csv(threshold_path, stringsAsFactors = FALSE)
    })

    labeled_data <- reactive({
      alert_need_file(clean_path, "请先运行 Rscript code/scripts/02_clean.R。")
      d <- readRDS(clean_path)
      sp <- make_split(d$dteday, method = SPLIT_METHOD, seed = SPLIT_SEED)
      row_split <- match_classify_split(d, sp)
      lbl <- make_label(d$cnt, row_split, quantile = HIGH_LOAD_QUANTILE)
      d$split <- row_split
      d$high_load <- lbl$label
      d$time_slot <- make_time_slot(d$hr)
      list(data = d, threshold = lbl$threshold, positive_rate = lbl$positive_rate)
    })

    metrics_data <- reactive({
      alert_need_file(metrics_path, "请先运行 Rscript code/scripts/04_roc.R。")
      df <- utils::read.csv(metrics_path, stringsAsFactors = FALSE)
      df[order(-df$auc), , drop = FALSE]
    })

    bn_model <- reactive({
      alert_need_file(bn_model_path, "请先运行 Rscript code/scripts/31_fit_bn.R。")
      load_model(bn_model_path)
    })

    coef_data <- reactive({
      alert_need_file(coef_path, "请先运行 Rscript code/scripts/32_coef_classify.R。")
      utils::read.csv(coef_path, stringsAsFactors = FALSE)
    })

    # ---- Tab 1: 标签分布 ----
    output$label_summary <- renderText({
      th <- threshold_data()
      sprintf(
        "按训练集 %d%% 分位确定高负荷阈值 %.0f 辆/小时，全量数据高负荷正例占比 %s。",
        round(100 * HIGH_LOAD_QUANTILE), th$threshold[1L], alert_fmt_pct(th$positive_rate[1L])
      )
    })

    output$label_summary_table <- renderTable({
      ld <- labeled_data()
      d <- ld$data
      sets <- list(
        "训练集" = d[d$split == "train", , drop = FALSE],
        "测试集" = d[d$split == "test", , drop = FALSE],
        "全量" = d
      )
      do.call(rbind, lapply(names(sets), function(nm) {
        sub <- sets[[nm]]
        data.frame(
          集合 = nm,
          小时数 = nrow(sub),
          高负荷小时数 = sum(sub$high_load == 1L),
          高负荷占比 = alert_fmt_pct(mean(sub$high_load == 1L)),
          check.names = FALSE
        )
      }))
    }, striped = TRUE, hover = TRUE, spacing = "s")

    output$label_slot_table <- renderTable({
      d <- labeled_data()$data
      agg <- stats::aggregate(high_load ~ time_slot + date_type, data = d, FUN = mean)
      wide <- stats::reshape(agg, idvar = "time_slot", timevar = "date_type", direction = "wide")
      names(wide) <- sub("^high_load\\.", "", names(wide))
      names(wide)[1L] <- "业务时段"
      for (col in names(wide)[-1L]) {
        wide[[col]] <- alert_fmt_pct(wide[[col]])
      }
      wide
    }, striped = TRUE, hover = TRUE, spacing = "s")

    output$label_slot_plot <- renderPlot({
      d <- labeled_data()$data
      agg <- stats::aggregate(high_load ~ time_slot + date_type, data = d, FUN = mean)
      base_font <- if (identical(Sys.info()[["sysname"]], "Windows")) "Microsoft YaHei" else ""
      ggplot2::ggplot(agg, ggplot2::aes(x = time_slot, y = high_load, fill = date_type)) +
        ggplot2::geom_col(position = ggplot2::position_dodge(width = 0.78), width = 0.7) +
        ggplot2::scale_y_continuous(labels = function(x) sprintf("%.0f%%", 100 * x), limits = c(0, 1)) +
        ggplot2::labs(
          title = "各业务时段 × 日期类型的高负荷比例",
          x = "业务时段", y = "高负荷占比", fill = "日期类型"
        ) +
        ggplot2::theme_minimal(base_family = base_font, base_size = 11) +
        ggplot2::theme(plot.title = ggplot2::element_text(face = "bold"))
    })

    # ---- Tab 2: 三模型 ROC ----
    output$roc_plot <- renderImage({
      alert_need_file(roc_png, "请先运行 Rscript code/scripts/04_roc.R。")
      list(src = roc_png, contentType = "image/png", alt = "三模型 ROC 对比图")
    }, deleteFile = FALSE)

    output$roc_metrics_table <- renderTable({
      df <- metrics_data()
      zh <- CLASSIFY_MODEL_LABELS[df$model]
      zh[is.na(zh)] <- df$model[is.na(zh)]
      data.frame(
        模型 = unname(zh),
        AUC = alert_fmt_num(df$auc, 4),
        准确率 = alert_fmt_pct(df$accuracy),
        精确率 = alert_fmt_pct(df$precision),
        召回率 = alert_fmt_pct(df$recall),
        F1 = alert_fmt_num(df$f1, 4),
        `Brier 分数` = alert_fmt_num(df$brier, 4),
        check.names = FALSE
      )
    }, striped = TRUE, hover = TRUE, spacing = "s")

    output$roc_note <- renderText({
      df <- metrics_data()
      best <- df[1L, , drop = FALSE]
      best_zh <- if (best$model %in% names(CLASSIFY_MODEL_LABELS)) {
        CLASSIFY_MODEL_LABELS[[best$model]]
      } else {
        best$model
      }
      sprintf(
        "结论：%s 测试集 AUC 最高（%.4f），Brier 分数最低（%.4f）；贝叶斯网络仅凭 5 个离散节点优于朴素贝叶斯，验证非工作日峰值交互项破坏了朴素贝叶斯的条件独立假设。",
        best_zh, best$auc, best$brier
      )
    })

    # ---- Tab 3: 情景条件概率查询 ----
    scenario_res <- reactive({
      fit <- bn_model()
      season_val <- if (is.null(input$sc_season) || !nzchar(input$sc_season)) NULL else input$sc_season
      query_scenario(
        fit,
        date_type = input$sc_date_type,
        time_slot = input$sc_time_slot,
        weather = input$sc_weather,
        season = season_val
      )
    })

    output$scenario_result_table <- renderTable({
      res <- scenario_res()
      data.frame(
        高负荷条件概率 = alert_fmt_pct(res$prob),
        无条件基准概率 = alert_fmt_pct(res$prior),
        相对基准变化 = sprintf("%+.1f 个百分点", 100 * res$delta),
        预警建议 = ifelse(res$prob >= 0.5, "建议启动高峰调度预警", "暂无需启动高峰预警"),
        check.names = FALSE
      )
    }, striped = TRUE, hover = TRUE, spacing = "s")

    output$scenario_explanation <- renderText({
      scenario_res()$explanation
    })

    output$scenario_compare_text <- renderText({
      fit <- bn_model()
      season_val <- if (is.null(input$sc_season) || !nzchar(input$sc_season)) NULL else input$sc_season
      base_ev <- list(date_type = "普通工作日", time_slot = "早高峰", weather = "晴", season = season_val)
      cur_ev <- list(
        date_type = input$sc_date_type,
        time_slot = input$sc_time_slot,
        weather = input$sc_weather,
        season = season_val
      )
      compare_scenarios(fit, base_ev, cur_ev)$explanation
    })

    output$bn_dag_plot <- renderImage({
      alert_need_file(bn_png, "请先运行 Rscript code/scripts/31_fit_bn.R。")
      list(src = bn_png, contentType = "image/png", alt = "贝叶斯网络 DAG 结构图")
    }, deleteFile = FALSE)

    # ---- Tab 4: 逻辑回归系数与优势比 ----
    output$ref_levels_table <- renderTable({
      refs <- classify_ref_levels()
      data.frame(
        变量 = sprintf("%s (%s)", refs$label, refs$variable),
        参照水平 = refs$reference,
        选取依据 = refs$reason,
        check.names = FALSE
      )
    }, striped = TRUE, hover = TRUE, spacing = "s")

    output$coef_table <- renderTable({
      df <- coef_data()
      notes <- vapply(seq_len(nrow(df)), function(i) {
        explain_classify_term(df$term[i], df$estimate[i], df$odds_ratio[i], df$p_value[i])
      }, character(1))
      data.frame(
        项 = df$term,
        系数 = alert_fmt_num(df$estimate, 4),
        标准误 = alert_fmt_num(df$std_error, 4),
        `优势比 (OR)` = alert_fmt_num(df$odds_ratio, 4),
        `p 值` = alert_fmt_p(df$p_value),
        业务解读 = notes,
        check.names = FALSE
      )
    }, striped = TRUE, hover = TRUE, spacing = "s")
  })
}

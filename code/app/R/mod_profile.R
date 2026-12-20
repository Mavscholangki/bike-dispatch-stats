# P1 数据画像页：缺失分布、清洗前后对比、探索性图表、共线诊断、
# 日期类型与天气的方差分析、异常值清单。
# 落位：A-9。数据文件缺失时给出提示，不直接报错。

profile_root <- function() {
  dir <- normalizePath(getwd(), winslash = "/", mustWork = FALSE)
  while (!file.exists(file.path(dir, "data", "raw", "hour.csv"))) {
    parent <- dirname(dir)
    if (identical(parent, dir)) return(getwd())
    dir <- parent
  }
  dir
}

profile_dir <- profile_root()
profile_figs <- file.path(profile_dir, "report", "figs")
if (dir.exists(profile_figs)) {
  addResourcePath("profile-figs", profile_figs)
}

source(file.path(profile_dir, "code", "R", "find_missing_hours.R"))
source(file.path(profile_dir, "code", "R", "collinearity.R"))

profile_need_file <- function(path, hint) {
  validate(need(file.exists(path), paste0("缺少 ", path, "。", hint)))
  path
}

mod_profile_ui <- function(id) {
  ns <- NS(id)
  div(
    class = "page-card",
    h3("数据画像"),
    tabsetPanel(
      id = ns("tabs"),
      tabPanel(
        "缺失分布",
        textOutput(ns("missing_summary")),
        tableOutput(ns("missing_table"))
      ),
      tabPanel(
        "清洗前后对比",
        fluidRow(
          column(6, tableOutput(ns("clean_compare"))),
          column(6, tableOutput(ns("clean_columns")))
        ),
        fluidRow(
          column(
            6,
            h5("量纲还原示例（第一条记录）"),
            tableOutput(ns("unit_example"))
          ),
          column(
            6,
            h5("天气等级合并（4 级并入 3 级）"),
            tableOutput(ns("weather_merge"))
          )
        )
      ),
      tabPanel(
        "探索性图表",
        uiOutput(ns("figures"))
      ),
      tabPanel(
        "共线诊断",
        tableOutput(ns("vif"))
      ),
      tabPanel(
        "方差分析",
        tableOutput(ns("anova"))
      ),
      tabPanel(
        "异常值清单",
        tableOutput(ns("outlier_summary")),
        checkboxInput(ns("show_all_outliers"), "显示全部", value = FALSE),
        tableOutput(ns("outliers"))
      )
    )
  )
}

mod_profile_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    raw_path <- file.path(profile_dir, "data", "raw", "hour.csv")
    clean_path <- file.path(profile_dir, "data", "processed", "hour_clean.rds")
    anova_path <- file.path(profile_dir, "outputs", "anova.csv")
    outlier_path <- file.path(profile_dir, "outputs", "outliers.csv")

    raw_data <- reactive({
      profile_need_file(raw_path, "请确认原始数据已入库。")
      utils::read.csv(raw_path, stringsAsFactors = FALSE)
    })

    clean_data <- reactive({
      profile_need_file(clean_path, "请先运行 Rscript code/scripts/02_clean.R。")
      readRDS(clean_path)
    })

    missing_data <- reactive({
      d <- raw_data()
      find_missing_hours(d$dteday, d$hr)
    })

    output$missing_summary <- renderText({
      d <- raw_data()
      miss <- missing_data()
      first <- min(as.Date(d$dteday))
      last <- max(as.Date(d$dteday))
      sprintf(
        "原始数据 %d 行，覆盖 %s 至 %s；应有 %d 小时，缺失 %d 小时。",
        nrow(d), format(first), format(last),
        as.integer(last - first + 1L) * 24L, nrow(miss)
      )
    })

    output$missing_table <- renderTable({
      tab <- as.data.frame(table(年月 = format(missing_data()$dteday, "%Y-%m")))
      names(tab) <- c("年月", "缺失小时数")
      tab
    }, striped = TRUE, hover = TRUE, spacing = "s")

    output$clean_compare <- renderTable({
      d <- raw_data()
      clean <- clean_data()
      data.frame(
        项目 = c("行数", "列数"),
        清洗前 = c(nrow(d), ncol(d)),
        清洗后 = c(nrow(clean), ncol(clean))
      )
    }, striped = TRUE, hover = TRUE, spacing = "s")

    output$clean_columns <- renderTable({
      removed <- setdiff(names(raw_data()), names(clean_data()))
      added <- setdiff(names(clean_data()), names(raw_data()))
      data.frame(
        变化 = c(rep("删除", length(removed)), rep("新增", length(added))),
        字段 = c(removed, added)
      )
    }, striped = TRUE, hover = TRUE, spacing = "s")

    output$unit_example <- renderTable({
      r <- raw_data()[1, ]
      c1 <- clean_data()[1, ]
      data.frame(
        字段 = c("temp → temp_c", "atemp → atemp_c", "hum → hum_pct", "windspeed → windspeed"),
        清洗前 = c(
          sprintf("%.4f", r$temp), sprintf("%.4f", r$atemp),
          sprintf("%.2f", r$hum), sprintf("%.1f", r$windspeed)
        ),
        清洗后 = c(
          sprintf("%.2f°C", c1$temp_c), sprintf("%.2f°C", c1$atemp_c),
          sprintf("%.0f%%", c1$hum_pct), sprintf("%.1f km/h", c1$windspeed)
        ),
        check.names = FALSE
      )
    }, striped = TRUE, hover = TRUE, spacing = "s")

    output$weather_merge <- renderTable({
      d <- raw_data()
      clean <- clean_data()
      before <- as.integer(table(factor(d$weathersit, levels = 1:4)))
      after <- as.integer(table(factor(clean$weathersit, levels = 1:3)))
      data.frame(
        等级 = 1:4,
        清洗前 = before,
        清洗后 = c(after, 0L),
        check.names = FALSE
      )
    }, striped = TRUE, hover = TRUE, spacing = "s")

    output$atemp_note <- renderText({
      vt <- vif_data()
      vif_temp <- vt$vif[vt$variable == "temp"]
      sprintf(
        "atemp（体感温度）与 temp 高度相关（VIF 约 %.0f），清洗数据保留 atemp_c 以便复核；特征阶段只保留一个温度列，见上方共线诊断。",
        vif_temp
      )
    })

    output$figures <- renderUI({
      files <- c(
        "hour-date-type-heatmap.png" = "小时与日期类型的热力图",
        "monthly-trend.png" = "月度趋势",
        "weather-boxplot.png" = "天气与租借量箱线图",
        "correlation-matrix.png" = "相关性矩阵",
        "user-types.png" = "两类用户对比",
        "holiday-effect.png" = "节假日效应"
      )
      paths <- file.path(profile_figs, names(files))
      present <- file.exists(paths)
      if (!any(present)) {
        return(p("图表尚未生成。请先运行 Rscript code/scripts/03_eda.R。"))
      }
      div(
        class = "fig-grid",
        lapply(seq_along(files), function(i) {
          if (!present[i]) return(NULL)
          div(
            class = "fig-cell",
            h5(files[[i]]),
            tags$a(
              href = paste0("profile-figs/", names(files)[i]),
              target = "_blank",
              tags$img(src = paste0("profile-figs/", names(files)[i]), alt = files[[i]])
            )
          )
        })
      )
    })

    vif_data <- reactive({
      vars <- c("temp", "atemp", "hum", "windspeed")
      vif_table(raw_data(), vars)
    })

    vif_labels <- c(temp = "温度", atemp = "体感温度", hum = "湿度", windspeed = "风速")

    output$vif <- renderTable({
      vt <- vif_data()
      data.frame(变量 = unname(vif_labels[vt$variable]), VIF = vt$vif)
    }, striped = TRUE, hover = TRUE, spacing = "s", digits = 2)

    output$collinearity_note <- renderText({
      vt <- vif_data()
      high <- unname(vif_labels[vt$variable[vt$vif > 10]])
      if (length(high) == 0) {
        "没有变量的 VIF 超过 10。"
      } else {
        paste0(
          "VIF 超过 10 的变量：", paste(high, collapse = "、"),
          "。这些变量高度相关，特征阶段只保留一个温度列。"
        )
      }
    })

    anova_data <- reactive({
      profile_need_file(anova_path, "请先运行 Rscript code/scripts/14_anova.R。")
      utils::read.csv(anova_path, stringsAsFactors = FALSE)
    })

    output$anova <- renderTable({
      res <- anova_data()
      data.frame(
        响应 = res$response,
        项 = res$term,
        自由度 = res$df,
        平方和 = res$sumsq,
        均方 = res$meansq,
        F = res$F,
        p = ifelse(is.na(res$p_value), "", format.pval(res$p_value, digits = 3, eps = 1e-16)),
        `偏 eta 方` = res$partial_eta_sq,
        check.names = FALSE
      )
    }, striped = TRUE, hover = TRUE, spacing = "s", digits = 3)

    output$anova_note <- renderText({
      res <- anova_data()
      main <- res[res$response == "log1p(cnt)", ]
      p_of <- function(term) main$p_value[main$term == term]
      sig <- function(term) !is.na(p_of(term)) && p_of(term) < 0.05
      p_phrase <- function(p) {
        s <- format.pval(p, digits = 3, eps = 1e-16)
        if (grepl("^<", s)) paste0("p < ", sub("^<\\s*", "", s)) else paste0("p = ", s)
      }
      same <- all(vapply(
        c("date_type", "weathersit", "date_type:weathersit"),
        function(term) {
          raw_p <- res$p_value[res$response == "cnt" & res$term == term]
          sig(term) == (!is.na(raw_p) && raw_p < 0.05)
        },
        logical(1)
      ))
      sprintf(
        "log1p 尺度：date_type %s，weathersit %s，交互项 %s；交互项%s。原始 cnt 尺度结论%s。",
        p_phrase(p_of("date_type")),
        p_phrase(p_of("weathersit")),
        p_phrase(p_of("date_type:weathersit")),
        if (sig("date_type:weathersit")) "显著" else "不显著",
        if (same) "一致" else "不一致"
      )
    })

    outlier_data <- reactive({
      profile_need_file(outlier_path, "请先运行 Rscript code/scripts/16_outliers.R。")
      utils::read.csv(outlier_path, stringsAsFactors = FALSE)
    })

    outlier_methods <- c(
      iqr_hour = "按小时分层 IQR",
      zero_daytime = "白天零租借",
      flat_run = "连续同值"
    )
    outlier_verdicts <- c("保留", "标记", "剔除")

    output$outlier_summary <- renderTable({
      res <- outlier_data()
      data.frame(
        分类 = rep(c("方法", "判定"), c(length(outlier_methods), length(outlier_verdicts))),
        名称 = c(unname(outlier_methods), outlier_verdicts),
        条数 = c(
          as.integer(table(factor(res$method, levels = names(outlier_methods)))),
          as.integer(table(factor(res$verdict, levels = outlier_verdicts)))
        )
      )
    }, striped = TRUE, hover = TRUE, spacing = "s")

    output$outliers <- renderTable({
      res <- outlier_data()
      if (nrow(res) == 0) return(data.frame(提示 = "没有命中记录"))
      if (!isTRUE(input$show_all_outliers)) res <- utils::head(res, 10)
      data.frame(
        日期 = res$dteday,
        小时 = sprintf("%02d", res$hr),
        cnt = res$cnt,
        方法 = unname(outlier_methods[res$method]),
        统计量 = res$statistic,
        判定 = res$verdict,
        理由 = res$reason
      )
    }, striped = TRUE, hover = TRUE, spacing = "s")
  })
}

# P0 决策台（首页）：情景输入 -> 预警、备车数、区域配比三个答案（F18）。
# 落位：P0 系统侧。情景计算由 code/R/scenario.R 的 predict_scenario() 完成。

decision_root <- function() {
  dir <- normalizePath(getwd(), winslash = "/", mustWork = FALSE)
  while (!file.exists(file.path(dir, "data", "raw", "hour.csv"))) {
    parent <- dirname(dir)
    if (identical(parent, dir)) return(getwd())
    dir <- parent
  }
  dir
}

decision_dir <- decision_root()

source(file.path(decision_dir, "code", "R", "constants.R"))
source(file.path(decision_dir, "code", "R", "contract.R"))
source(file.path(decision_dir, "code", "R", "make_split.R"))
source(file.path(decision_dir, "code", "R", "outputs.R"))
source(file.path(decision_dir, "code", "R", "features_classify.R"))
source(file.path(decision_dir, "code", "R", "fit_lr.R"))
source(file.path(decision_dir, "code", "R", "fit_demand.R"))
source(file.path(decision_dir, "code", "R", "upper_to_service.R"))
source(file.path(decision_dir, "code", "R", "allocation.R"))
source(file.path(decision_dir, "code", "R", "scenario.R"))

decision_need_file <- function(path, hint) {
  validate(need(file.exists(path), paste0("缺少 ", path, "。", hint)))
  path
}

mod_decision_ui <- function(id) {
  ns <- NS(id)
  div(
    class = "page-card",
    h3("决策台"),
    fluidRow(
      column(3, selectInput(
        ns("date_type"), "日期类型",
        choices = DATE_TYPES, selected = SCENARIO_DEFAULTS$date_type
      )),
      column(3, sliderInput(
        ns("hr"), "小时",
        min = 0, max = 23, value = SCENARIO_DEFAULTS$hr, step = 1
      )),
      column(3, selectInput(
        ns("weathersit"), "天气等级",
        choices = setNames(1:3, CLASSIFY_WEATHER_LABELS),
        selected = SCENARIO_DEFAULTS$weathersit
      )),
      column(3, numericInput(
        ns("temp_c"), "温度（°C）",
        value = SCENARIO_DEFAULTS$temp_c, min = -8, max = 39, step = 0.5
      ))
    ),
    fluidRow(
      column(6, sliderInput(
        ns("service_level"), "服务保障率",
        min = 0.8, max = 0.98, value = SCENARIO_DEFAULTS$service_level, step = 0.01
      ))
    ),
    tags$details(
      class = "adv",
      tags$summary("高级设定"),
      fluidRow(
        column(4, selectInput(
          ns("mnth"), "月份",
          choices = setNames(1:12, paste0(1:12, " 月")),
          selected = SCENARIO_DEFAULTS$mnth
        )),
        column(4, selectInput(
          ns("season"), "季节",
          choices = setNames(1:4, CLASSIFY_SEASON_LABELS),
          selected = SCENARIO_DEFAULTS$season
        )),
        column(4, selectInput(
          ns("yr"), "年份",
          choices = setNames(c(0L, 1L), CLASSIFY_YR_LABELS),
          selected = SCENARIO_DEFAULTS$yr
        ))
      ),
      fluidRow(
        column(6, sliderInput(
          ns("hum_pct"), "湿度（%）",
          min = 0, max = 100, value = SCENARIO_DEFAULTS$hum_pct, step = 1
        )),
        column(6, sliderInput(
          ns("windspeed"), "风速（km/h）",
          min = 0, max = 67, value = SCENARIO_DEFAULTS$windspeed, step = 1
        ))
      )
    ),
    hr(),
    div(
      class = "kpi-row",
      div(
        class = "kpi-card",
        div(class = "kpi-label", "高负荷预警"),
        div(class = "kpi-value", textOutput(ns("kpi_alert"), inline = TRUE)),
        div(class = "kpi-sub", textOutput(ns("kpi_alert_sub"), inline = TRUE))
      ),
      div(
        class = "kpi-card",
        div(class = "kpi-label", "备车数（辆/小时）"),
        div(class = "kpi-value", textOutput(ns("kpi_bikes"), inline = TRUE)),
        div(class = "kpi-sub", textOutput(ns("kpi_bikes_sub"), inline = TRUE))
      ),
      div(
        class = "kpi-card",
        div(class = "kpi-label", "区域配比"),
        div(class = "kpi-value", textOutput(ns("kpi_ratio"), inline = TRUE)),
        div(class = "kpi-sub", "通勤区 / 休闲区 · 按人群占比推断")
      )
    ),
    div(class = "kpi-sub", textOutput(ns("assumptions")))
  )
}

mod_decision_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    clean_path <- file.path(decision_dir, "data", "processed", "hour_clean.rds")
    model_paths <- c(
      lr = file.path(decision_dir, "models", "classify_lr.rds"),
      registered = file.path(decision_dir, "models", "regress_registered.rds"),
      casual = file.path(decision_dir, "models", "regress_casual.rds")
    )

    clean_data <- reactive({
      decision_need_file(clean_path, "请先运行 Rscript code/scripts/02_clean.R。")
      d <- readRDS(clean_path)
      assert_hour_clean(d)
      d
    })

    stored_models <- reactive({
      missing <- model_paths[!file.exists(model_paths)]
      validate(need(
        length(missing) == 0,
        paste0(
          "缺少模型文件：", paste(missing, collapse = "、"),
          "。请先运行对应的拟合脚本。"
        )
      ))
      lapply(model_paths, load_model)
    })

    train_residuals <- reactive({
      d <- clean_data()
      sp <- make_split(d$dteday, method = SPLIT_METHOD, seed = SPLIT_SEED)
      d$split <- match_split(d, sp)
      train <- d[d$split == "train", ]
      models <- stored_models()
      demand_residuals(
        train$registered, train$casual,
        predict_demand(models$registered, train)$pred,
        predict_demand(models$casual, train)$pred
      )
    })

    scenario_result <- reactive({
      req(
        input$date_type, input$hr, input$weathersit, input$temp_c,
        input$service_level, input$mnth, input$season, input$hum_pct,
        input$windspeed, input$yr
      )
      predict_scenario(
        list(
          date_type = input$date_type,
          hr = as.integer(input$hr),
          weathersit = as.integer(input$weathersit),
          temp_c = as.numeric(input$temp_c),
          service_level = as.numeric(input$service_level),
          mnth = as.integer(input$mnth),
          season = as.integer(input$season),
          hum_pct = as.numeric(input$hum_pct),
          windspeed = as.numeric(input$windspeed),
          yr = as.integer(input$yr)
        ),
        stored_models(),
        train_residuals()
      )
    })

    output$kpi_alert <- renderText({
      out <- scenario_result()
      if (out$alert_prob >= 0.5) "启动" else "不启动"
    })

    output$kpi_alert_sub <- renderText({
      sprintf("高负荷概率 %.1f%%", 100 * scenario_result()$alert_prob)
    })

    output$kpi_bikes <- renderText({
      sprintf("%.1f", scenario_result()$bikes)
    })

    output$kpi_bikes_sub <- renderText({
      out <- scenario_result()
      sprintf("期望短缺 %.2f · 期望冗余 %.2f", out$mean_shortage, out$mean_surplus)
    })

    output$kpi_ratio <- renderText({
      out <- scenario_result()
      sprintf("%.1f%% / %.1f%%", 100 * out$registered_share, 100 * out$casual_share)
    })

    output$assumptions <- renderText({
      s <- scenario_result()$scenario
      sprintf(
        "当前设定：%s %02d:00 · %s · %.1f°C · 保障率 %.0f%% · %d 月 · %s · %d 年 · 湿度 %.0f%% · 风速 %.0f km/h",
        s$date_type, s$hr, CLASSIFY_WEATHER_LABELS[s$weathersit], s$temp_c,
        100 * s$service_level, s$mnth, CLASSIFY_SEASON_LABELS[s$season],
        2011 + s$yr, s$hum_pct, s$windspeed
      )
    })
  })
}

# P3 运力分析页：双响应回归预测、保障率 -> 备车数、区域配比、
# 回归系数与弹性解读。
# 落位：C-8。数据或模型产物缺失时给出提示，不直接报错。
#
# 两个标签页：
#   - 运力测算：测试集逐小时平均的双响应预测、保障率滑块联动备车数/短缺/冗余、
#     按人群占比推断的区域配比。
#   - 系数解读：两个需求回归模型的系数、弹性与逐项一句话解释。

capacity_root <- function() {
  dir <- normalizePath(getwd(), winslash = "/", mustWork = FALSE)
  while (!file.exists(file.path(dir, "data", "raw", "hour.csv"))) {
    parent <- dirname(dir)
    if (identical(parent, dir)) return(getwd())
    dir <- parent
  }
  dir
}

capacity_dir <- capacity_root()

source(file.path(capacity_dir, "code", "R", "constants.R"))
source(file.path(capacity_dir, "code", "R", "contract.R"))
source(file.path(capacity_dir, "code", "R", "make_split.R"))
source(file.path(capacity_dir, "code", "R", "outputs.R"))
source(file.path(capacity_dir, "code", "R", "eval_metrics.R"))
source(file.path(capacity_dir, "code", "R", "fit_demand.R"))
source(file.path(capacity_dir, "code", "R", "upper_to_service.R"))
source(file.path(capacity_dir, "code", "R", "allocation.R"))
source(file.path(capacity_dir, "code", "R", "elasticity.R"))
source(file.path(capacity_dir, "code", "R", "coef_regress.R"))

capacity_need_file <- function(path, hint) {
  validate(need(file.exists(path), paste0("缺少 ", path, "。", hint)))
  path
}

capacity_model_labels <- c(registered = "注册用户", casual = "临时用户")

capacity_model_label <- function(name) {
  out <- capacity_model_labels[name]
  out[is.na(out)] <- name[is.na(out)]
  unname(out)
}

capacity_format_pct <- function(x) {
  ifelse(is.na(x), "—", sprintf("%+.2f%%", 100 * as.numeric(x)))
}

capacity_format_p <- function(p) {
  ifelse(
    is.na(p), "—",
    ifelse(p < 0.001, "<0.001", formatC(as.numeric(p), format = "f", digits = 4))
  )
}

# 逐项生成一句话解释。数值全部来自当前模型与弹性表，不硬编码。
capacity_explain <- function(coefficient, model, elasticity, at_temp) {
  label <- capacity_model_label(model)
  change <- capacity_format_pct(elasticity)

  if (identical(coefficient, "(Intercept)")) {
    return("截距，没有对照基准，不单独解释弹性。")
  }
  if (grepl(":", coefficient, fixed = TRUE)) {
    return("日期类型与时段的交互项，表示该组合相对基准组合的额外变化，不单独换算弹性。")
  }
  if (identical(coefficient, "temp_c_sq")) {
    return("气温二次项，已并入气温一次项的弹性，不单独解释。")
  }
  if (identical(coefficient, "temp_c")) {
    return(sprintf(
      "气温每升高 1°C，%s需求约变化 %s（在典型气温 %.1f°C 处，半弹性近似）。",
      label, change, at_temp
    ))
  }
  if (identical(coefficient, "yr")) {
    return(sprintf(
      "每跨一年（yr 从 0 到 1），%s需求约变化 %s（半弹性，近似）。",
      label, change
    ))
  }
  if (identical(coefficient, "hum_pct")) {
    return(sprintf(
      "湿度每升高 1 个百分点，%s需求约变化 %s（半弹性，近似）。",
      label, change
    ))
  }
  if (identical(coefficient, "windspeed")) {
    return(sprintf(
      "风速每升高 1 km/h，%s需求约变化 %s（半弹性，近似）。",
      label, change
    ))
  }

  factor_term <- match_factor_term(coefficient)
  if (!is.null(factor_term)) {
    if (identical(factor_term$variable, "mnth")) {
      return(sprintf("相对 1 月，%s需求约变化 %s。", label, change))
    }
    if (identical(factor_term$variable, "hr")) {
      return(sprintf("相对 0 时，%s需求约变化 %s。", label, change))
    }
    if (identical(factor_term$variable, "weathersit")) {
      return(sprintf(
        "相对天气等级 1（晴或少云），%s需求约变化 %s。", label, change
      ))
    }
    if (identical(factor_term$variable, "date_type")) {
      return(sprintf("相对普通工作日，%s需求约变化 %s。", label, change))
    }
  }

  "不单独解释。"
}

mod_capacity_ui <- function(id) {
  ns <- NS(id)
  div(
    class = "page-card",
    h3("运力分析"),
    tabsetPanel(
      id = ns("tabs"),
      tabPanel(
        "运力测算",
        h4("双响应需求预测"),
        tags$details(
          tags$summary("逐小时预测（24 小时）"),
          tableOutput(ns("hourly_prediction"))
        ),
        hr(),
        h4("保障率与备车数"),
        sliderInput(
          ns("service_level"), "保障率",
          min = 0.50, max = 0.99, value = 0.90, step = 0.01
        ),
        tableOutput(ns("service_level")),
        hr(),
        h4("区域配比"),
        p("按注册 / 临时用户的预测需求占比推断"),
        tableOutput(ns("allocation"))
      ),
      tabPanel(
        "系数解读",
        h4("回归系数与弹性"),
        selectInput(
          ns("coef_view"), "显示",
          choices = c("关键变量" = "key", "全部主效应" = "main", "全部（含交互项）" = "all"),
          selected = "key", width = "200px"
        ),
        tableOutput(ns("coefficients"))
      )
    )
  )
}

mod_capacity_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    clean_path <- file.path(capacity_dir, "data", "processed", "hour_clean.rds")
    model_paths <- c(
      registered = file.path(capacity_dir, "models", "regress_registered.rds"),
      casual = file.path(capacity_dir, "models", "regress_casual.rds")
    )

    clean_data <- reactive({
      capacity_need_file(clean_path, "请先运行 Rscript code/scripts/02_clean.R。")
      d <- readRDS(clean_path)
      assert_hour_clean(d)
      d
    })

    split_data <- reactive({
      d <- clean_data()
      sp <- make_split(d$dteday, method = SPLIT_METHOD, seed = SPLIT_SEED)
      d$split <- match_split(d, sp)
      d
    })

    train_data <- reactive({
      d <- split_data()
      d[d$split == "train", ]
    })

    test_data <- reactive({
      d <- split_data()
      d[d$split == "test", ]
    })

    stored_models <- reactive({
      missing <- model_paths[!file.exists(model_paths)]
      validate(need(
        length(missing) == 0,
        paste0(
          "缺少模型文件：", paste(missing, collapse = "、"),
          "。请先运行 Rscript code/scripts/17_fit_registered.R 与 ",
          "Rscript code/scripts/18_fit_casual.R 生成模型。"
        )
      ))
      lapply(model_paths, load_model)
    })

    test_prediction <- reactive({
      models <- stored_models()
      test <- test_data()
      data.frame(
        hr = as.integer(test$hr),
        registered = predict_demand(models$registered, test)$pred,
        casual = predict_demand(models$casual, test)$pred,
        stringsAsFactors = FALSE
      )
    })

    output$hourly_prediction <- renderTable({
      pred <- test_prediction()
      agg <- stats::aggregate(
        cbind(registered, casual) ~ hr, data = pred, FUN = mean
      )
      agg <- agg[order(agg$hr), , drop = FALSE]
      data.frame(
        小时 = sprintf("%02d:00", agg$hr),
        注册用户 = agg$registered,
        临时用户 = agg$casual,
        总需求 = agg$registered + agg$casual,
        check.names = FALSE
      )
    }, striped = TRUE, hover = TRUE, spacing = "s", digits = 2)

    total_test_prediction <- reactive({
      pred <- test_prediction()
      total_prediction(pred$registered, pred$casual)
    })

    train_residuals <- reactive({
      models <- stored_models()
      train <- train_data()
      demand_residuals(
        train$registered, train$casual,
        predict_demand(models$registered, train)$pred,
        predict_demand(models$casual, train)$pred
      )
    })

    service_level_result <- reactive({
      req(input$service_level)
      service_level_row(
        total_test_prediction(), train_residuals(), input$service_level
      )
    })

    output$service_level <- renderTable({
      row <- service_level_result()
      data.frame(
        指标 = c(
          "保障率", "平均备车数（辆/小时）",
          "期望短缺（辆/小时）", "期望冗余（辆/小时）"
        ),
        数值 = c(
          sprintf("%.0f%%", 100 * row$service_level),
          sprintf("%.2f", row$bikes),
          sprintf("%.2f", row$mean_shortage),
          sprintf("%.2f", row$mean_surplus)
        ),
        check.names = FALSE
      )
    }, striped = TRUE, hover = TRUE, spacing = "s")

    output$service_level_note <- renderText({
      row <- service_level_result()
      sprintf(
        "测试集 %d 小时，训练残差 %d 条；保障率 %.0f%% 下平均备车数 %.2f 辆/小时。",
        length(total_test_prediction()), length(train_residuals()),
        100 * row$service_level, row$bikes
      )
    })

    allocation_data <- reactive({
      pred <- test_prediction()
      allocation_share(pred$registered, pred$casual)
    })

    output$allocation <- renderTable({
      shares <- allocation_data()
      data.frame(
        人群 = c("注册用户", "临时用户"),
        平均占比 = c(
          sprintf("%.1f%%", 100 * mean(shares$registered_share)),
          sprintf("%.1f%%", 100 * mean(shares$casual_share))
        ),
        口径 = rep(shares$method[1], 2),
        check.names = FALSE
      )
    }, striped = TRUE, hover = TRUE, spacing = "s")

    output$allocation_note <- renderText({
      shares <- allocation_data()
      paste0(
        "方法：", shares$method[1], "。",
        paste(unique(shares$note), collapse = "；"), "。",
        "占比按逐小时预测计算后取平均，两个比例之和恒为 1。"
      )
    })

    # 入库模型经 save_model() 剥掉了 residuals，summary() 无法再算标准误。
    # 与 code/scripts/24_coef_regress.R 一致：在同一训练集上重拟合，
    # 并核对系数与入库模型一致，保证系数表对应的就是 models/ 下的产物。
    fitted_models <- reactive({
      stored <- stored_models()
      train <- train_data()
      models <- lapply(DEMAND_TARGETS, function(target) {
        fitted <- fit_demand_model(train, target)
        if (!isTRUE(all.equal(
          stats::coef(fitted), stats::coef(stored[[target]]), tolerance = 1e-8
        ))) {
          stop(
            "重拟合模型与 models/ 下的入库模型系数不一致，请重跑拟合脚本。",
            call. = FALSE
          )
        }
        fitted
      })
      names(models) <- DEMAND_TARGETS
      models
    })

    coef_table <- reactive({
      models <- fitted_models()
      at_temp <- mean(train_data()$temp_c)
      rows <- lapply(DEMAND_TARGETS, function(name) {
        coef_elasticity_table(models[[name]], name, at_temp)
      })
      do.call(rbind, rows)
    })

    output$coefficients <- renderTable({
      tab <- coef_table()
      at_temp <- mean(train_data()$temp_c)
      coefficient <- sub("^[^:]+:", "", tab$term)
      model <- sub(":.*$", "", tab$term)
      view <- if (is.null(input$coef_view)) "key" else input$coef_view
      if (identical(view, "key")) {
        keep <- coefficient %in% c(
          "yr", "temp_c", "hum_pct", "windspeed", "weathersit2", "weathersit3",
          "date_type部分放假日", "date_type全民节假日", "date_type周末"
        )
      } else if (identical(view, "main")) {
        keep <- !grepl(":", coefficient, fixed = TRUE)
      } else {
        keep <- rep(TRUE, nrow(tab))
      }
      tab <- tab[keep, , drop = FALSE]
      coefficient <- coefficient[keep]
      model <- model[keep]
      data.frame(
        模型 = capacity_model_label(model),
        项 = coefficient,
        系数 = formatC(tab$estimate, format = "g", digits = 4),
        标准误 = formatC(tab$std_error, format = "g", digits = 4),
        弹性 = capacity_format_pct(tab$elasticity),
        `p 值` = capacity_format_p(tab$p_value),
        解释 = vapply(seq_len(nrow(tab)), function(i) {
          capacity_explain(coefficient[i], model[i], tab$elasticity[i], at_temp)
        }, character(1)),
        check.names = FALSE
      )
    }, striped = TRUE, hover = TRUE, spacing = "s")

    output$coef_note <- renderText({
      at_temp <- mean(train_data()$temp_c)
      sprintf(
        "气温弹性按训练集平均气温 %.2f°C 代入；因子水平为相对基准的乘性变化。完整口径见 docs/elasticity.md。",
        at_temp
      )
    })
  })
}

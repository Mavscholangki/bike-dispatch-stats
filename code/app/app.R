# 五页导航骨架：P0 决策台 + P1 数据画像 + P2 预警分析 + P3 运力分析 + P4 策略评估。
# 启动：shiny::runApp("code/app")
#
# app.R 只做拼装：加载模块、组装 UI、把共享上下文传给各模块。
# 业务逻辑一律放在各模块文件里，不要写在这里。

# 模块文件按页加载；后续各线只改自己的模块文件，不碰本文件。
source("R/mod_decision.R", local = TRUE, encoding = "UTF-8")
source("R/mod_profile.R", local = TRUE, encoding = "UTF-8")
source("R/mod_alert.R", local = TRUE, encoding = "UTF-8")
source("R/mod_capacity.R", local = TRUE, encoding = "UTF-8")
source("R/mod_eval.R", local = TRUE, encoding = "UTF-8")

# 共享上下文：各模块从这里取数据与模型产物（如仓库根目录、split、models/）。
# 当前是空壳占位，等数据契约与模型产物落地后再填充。
ctx <- reactiveValues()

ui <- navbarPage(
  title = "共享单车调度决策系统",
  id = "main_nav",
  theme = bslib::bs_theme(version = 5, bootswatch = "flatly"),
  header = tags$link(rel = "stylesheet", type = "text/css", href = "app.css"),
  tabPanel("决策台", mod_decision_ui("decision")),
  tabPanel("数据画像", mod_profile_ui("profile")),
  tabPanel("预警分析", mod_alert_ui("alert")),
  tabPanel("运力分析", mod_capacity_ui("capacity")),
  tabPanel("策略评估", mod_eval_ui("eval"))
)

server <- function(input, output, session) {
  mod_decision_server("decision", ctx)
  mod_profile_server("profile", ctx)
  mod_alert_server("alert", ctx)
  mod_capacity_server("capacity", ctx)
  mod_eval_server("eval", ctx)
}

shinyApp(ui, server)

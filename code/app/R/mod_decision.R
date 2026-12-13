# P0 决策台（首页）：情景输入 -> 预警、备车数、区域配比三个答案（F18）。
# 落位：P0 系统侧。当前为占位实现，后续接入 F8 / F12 / F13 的模型产物。

mod_decision_ui <- function(id) {
  ns <- NS(id)
  tagList(
    h3("决策台"),
    p("占位：这里将提供情景输入（日期类型、小时、天气、温度、保障率），
      并返回三个答案——是否启动高峰调度预警、应准备多少辆车、通勤区与休闲区如何分配。")
  )
}

mod_decision_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    # 占位：待 F18 填充。ctx 提供共享的数据与模型产物。
  })
}

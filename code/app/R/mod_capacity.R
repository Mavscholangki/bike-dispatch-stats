# P3 运力分析页：双响应回归（F10）、泊松对照（F11）、保障率 -> 备车数（F12）、
# 区域配比（F13）、回归系数与弹性解读（F21）。
# 落位：C-8。当前为占位实现，后续由回归线填充。

mod_capacity_ui <- function(id) {
  ns <- NS(id)
  tagList(
    h3("运力分析"),
    p("占位：这里将展示注册用户与临时用户的回归预测、泊松回归对照、
      保障率滑块与备车数换算、区域配比，以及回归系数与弹性解读。")
  )
}

mod_capacity_server <- function(id, ctx) {
  moduleServer(id, function(input, output, session) {
    # 占位：待 C-8 填充。ctx 提供共享的数据与模型产物。
  })
}

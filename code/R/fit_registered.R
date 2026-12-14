# 注册用户需求回归。
# 特征、划分与预测口径与临时用户模型共用 code/R/fit_demand.R。

fit_registered <- function(d) {
  fit_demand_model(d, "registered")
}

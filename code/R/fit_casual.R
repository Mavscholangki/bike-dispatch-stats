# 临时用户需求回归。
# 特征、划分与预测口径与注册用户模型共用 code/R/fit_demand.R。

fit_casual <- function(d) {
  fit_demand_model(d, "casual")
}

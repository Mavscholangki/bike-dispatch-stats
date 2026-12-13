# 模型产物

存放剥壳后的模型文件（`.rds`），提交进仓库，clone 后即可离线演示。

- 命名：`classify_<模型>.rds`（分类线）与 `regress_<目标>.rds`（回归线）
- 存盘必须走 `code/R/outputs.R` 的 `save_model()`：剥掉 `data`、模型框、`fitted.values`、`residuals` 等重字段，只留 `predict()` 需要的部件
- 读取走 `load_model()`

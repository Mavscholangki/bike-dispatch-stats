# 模型产物

存放剥壳后的模型文件（`.rds`），提交进仓库，clone 后即可离线演示。

- 命名：`classify_<模型>.rds`（分类线）与 `regress_<目标>.rds`（回归线）
- 存盘必须走 `code/R/outputs.R` 的 `save_model()`：剥掉 `data`、模型框、`fitted.values`、`residuals` 等重字段，只留 `predict()` 需要的部件；`lm`/`glm` 的 `qr` 只保留上三角矩阵，避免模型文件随样本量膨胀
- 剥壳后的模型用于点预测；预测区间需在拟合后、存盘前算好
- 读取走 `load_model()`

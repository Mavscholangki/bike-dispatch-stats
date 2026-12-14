# 模型产物

存放剥壳后的模型文件（`.rds`），提交进仓库，clone 后即可离线演示。

- 命名：`classify_<模型>.rds`（分类线）与 `regress_<目标>.rds`（回归线）
- 存盘必须走 `code/R/outputs.R` 的 `save_model()`：剥掉 `data`、模型框、`fitted.values`、`residuals` 等重字段，只留 `predict()` 需要的部件；`lm`/`glm` 的 `qr` 只保留上三角矩阵，避免模型文件随样本量膨胀
- 剥壳后的模型用于点预测；预测区间需在拟合后、存盘前算好
- 读取走 `load_model()`

## 未入库的对照模型

- 泊松对照模型（`code/R/fit_poisson.R`）不写入本目录，避免与生产用的两个对数线性模型混淆；`code/scripts/22_poisson.R` 每次运行时在内存中重拟合。
- 剥壳后的模型缺少 `residuals` 等字段，`summary()` 无法再计算标准误。`code/scripts/24_coef_regress.R` 会在同一训练集上重拟合，核对系数与入库模型一致后再输出系数与弹性表。

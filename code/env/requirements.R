# 依赖清单：唯一真值源。
# 新增或升级依赖只改这里，然后执行 Rscript code/env/setup.R。

R_MIN_VERSION <- "4.4.0"

# 包名 -> 最低版本。空字符串表示不限制版本。
REQUIRED_PACKAGES <- c(
  # 应用
  "shiny"     = "1.8.0",
  # 建模
  "MASS"      = "7.3-60",
  "pROC"      = "1.18.0",
  "e1071"     = "1.7-0",
  "bnlearn"   = "4.9",
  # 数据整理与绘图
  "dplyr"     = "1.1.0",
  "tidyr"     = "1.3.0",
  "ggplot2"   = "3.5.0",
  # 报告
  "rmarkdown" = "2.25",
  "knitr"     = "1.45",
  "jsonlite"  = "1.8.0",
  # 测试
  "testthat"  = "3.2.0"
)

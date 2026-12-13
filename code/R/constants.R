# 共享的口径常量。
#
# 阈值、行数、样本量这类会随数据和划分变化的值，
# 一律由脚本算出后写成产物，不写在这里。改动本文件视为契约变更。

# ---- 高负荷标签 ----
# 阈值 = 训练集 cnt 的该分位。具体数值由 make_label() 算出并写入产物。
HIGH_LOAD_QUANTILE <- 0.75

# ---- 训练与测试划分 ----
# day_random：每月内按天随机抽取 SPLIT_TEST_FRACTION 进测试集
# dom24：每月前 SPLIT_TRAIN_DAYS 天训练，其余测试，作为对照
SPLIT_METHODS <- c("day_random", "dom24")
SPLIT_METHOD <- "day_random"
SPLIT_SEED <- 42L
SPLIT_TEST_FRACTION <- 0.20
SPLIT_TRAIN_DAYS <- 24L
SPLIT_STRATIFY_BY <- "month"

# ---- 天气 ----
# 最高等级的样本极少，并入次一级，避免回归系数不稳。
WEATHER_MERGE <- c("4" = 3L)

# ---- 气象量纲 ----
# 原始字段归一化到 [0, 1]，反解公式为 value * (max - min) + min。
TEMP_RANGE <- c(min = -8, max = 39)
ATEMP_RANGE <- c(min = -16, max = 50)
HUM_PCT_MAX <- 100
WINDSPEED_MAX <- 67

# ---- 日期类型 ----
# 因子水平，顺序即展示顺序。
DATE_TYPES <- c("普通工作日", "部分放假日", "全民节假日", "周末")

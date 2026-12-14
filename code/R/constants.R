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

# 早高峰消失的日期：联邦假日中私营部门普遍遵守的，加上平安夜与黑色星期五。
# 假日遇周末按 observed date 取工作日；落在周末的日期由周末规则覆盖，不在此列。
FULL_HOLIDAYS <- as.Date(c(
  "2011-01-17", "2011-02-21", "2011-05-30", "2011-07-04", "2011-09-05",
  "2011-11-24", "2011-12-26", "2011-11-25",
  "2012-01-02", "2012-01-16", "2012-02-20", "2012-05-28", "2012-07-04",
  "2012-09-03", "2012-11-22", "2012-12-25", "2012-11-23", "2012-12-24"
))

# 早高峰照常的假日：私营部门普遍不放的联邦假日，以及 DC 的解放日。
PARTIAL_HOLIDAYS <- as.Date(c(
  "2011-04-15", "2011-10-10", "2011-11-11",
  "2012-04-16", "2012-10-08", "2012-11-12"
))

# ---- 异常值检测 ----
# 按小时分层，上界 = Q3 + multiplier × IQR；3 为 Tukey 极端异常阈值。
OUTLIER_IQR_MULTIPLIER <- 3
# 白天时段（含端点），该时段租借量为 0 视为异常。
OUTLIER_DAYTIME_HOURS <- 8:20
# 连续同值达到该小时数视为异常。
OUTLIER_FLAT_HOURS <- 24L

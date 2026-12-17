#!/usr/bin/env Rscript
# 从两个需求回归模型计算弹性，写 docs/elasticity.md。
# 运行：Rscript code/scripts/21_elasticity.R

source("code/R/constants.R")
source("code/R/contract.R")
source("code/R/make_split.R")
source("code/R/outputs.R")
source("code/R/fit_demand.R")
source("code/R/elasticity.R")

path <- file.path("data", "processed", "hour_clean.rds")
if (!file.exists(path)) {
  stop("缺少 ", path, "，请先运行 Rscript code/scripts/02_clean.R", call. = FALSE)
}

model_paths <- c(
  registered = file.path("models", "regress_registered.rds"),
  casual = file.path("models", "regress_casual.rds")
)
missing_models <- model_paths[!file.exists(model_paths)]
if (length(missing_models) > 0) {
  stop(
    "缺少模型：", paste(missing_models, collapse = ", "),
    "，请先运行 17_fit_registered.R 与 18_fit_casual.R",
    call. = FALSE
  )
}

d <- readRDS(path)
assert_hour_clean(d)

sp <- make_split(d$dteday, method = SPLIT_METHOD, seed = SPLIT_SEED)
assert_split(sp, unique(d$dteday))
d$split <- match_split(d, sp)
train <- d[d$split == "train", ]

model_registered <- load_model(model_paths[["registered"]])
model_casual <- load_model(model_paths[["casual"]])

pct <- function(x) {
  if (length(x) != 1 || is.na(x)) return("—")
  sprintf("%+.2f%%", 100 * x)
}

coef_fmt <- function(x) {
  out <- formatC(as.numeric(x), format = "g", digits = 4)
  out[is.na(x)] <- "—"
  out
}

typical_temp <- mean(train$temp_c)

elasticity <- function(model, variable, at = NULL) {
  continuous_elasticity(model, variable, at = at)
}

temp_reg <- elasticity(model_registered, "temp_c", at = typical_temp)
temp_cas <- elasticity(model_casual, "temp_c", at = typical_temp)
hum_reg <- elasticity(model_registered, "hum_pct")
hum_cas <- elasticity(model_casual, "hum_pct")
wind_reg <- elasticity(model_registered, "windspeed")
wind_cas <- elasticity(model_casual, "windspeed")

weather_labels <- c("1" = "晴或少云", "2" = "雾或阴", "3" = "小雨或小雪")
weather_baseline <- 1L

elasticity_rows <- c(
  sprintf(
    "| 气温（°C，典型 %.1f°C） | %s | %s | 气温每升高 1°C，注册用户需求约变化 %s，临时用户约变化 %s（半弹性，近似）。 |",
    typical_temp, pct(temp_reg), pct(temp_cas), pct(temp_reg), pct(temp_cas)
  ),
  sprintf(
    "| 湿度（百分点） | %s | %s | 湿度每升高 1 个百分点，注册用户需求约变化 %s，临时用户约变化 %s（半弹性，近似）。 |",
    pct(hum_reg), pct(hum_cas), pct(hum_reg), pct(hum_cas)
  ),
  sprintf(
    "| 风速（km/h） | %s | %s | 风速每升高 1 km/h，注册用户需求约变化 %s，临时用户约变化 %s（半弹性，近似）。 |",
    pct(wind_reg), pct(wind_cas), pct(wind_reg), pct(wind_cas)
  )
)

for (level in setdiff(WEATHER_LEVELS, weather_baseline)) {
  reg <- factor_relative_change(
    model_registered, "weathersit", level, baseline = weather_baseline
  )
  cas <- factor_relative_change(
    model_casual, "weathersit", level, baseline = weather_baseline
  )
  elasticity_rows <- c(elasticity_rows, sprintf(
    "| 天气等级 %d（%s） | %s | %s | 相对天气等级 %d（%s），需求约变化 %s（注册）/ %s（临时）。 |",
    level, weather_labels[[as.character(level)]],
    pct(reg), pct(cas),
    weather_baseline, weather_labels[[as.character(weather_baseline)]],
    pct(reg), pct(cas)
  ))
}

date_baseline <- DATE_TYPES[1]
for (level in setdiff(DATE_TYPES, date_baseline)) {
  reg <- factor_relative_change(
    model_registered, "date_type", level, baseline = date_baseline
  )
  cas <- factor_relative_change(
    model_casual, "date_type", level, baseline = date_baseline
  )
  elasticity_rows <- c(elasticity_rows, sprintf(
    "| 日期类型：%s | %s | %s | 相对%s，需求约变化 %s（注册）/ %s（临时）。 |",
    level, pct(reg), pct(cas), date_baseline, pct(reg), pct(cas)
  ))
}

coef_reg <- stats::coef(model_registered)
coef_cas <- stats::coef(model_casual)
terms <- names(coef_reg)
coef_rows <- sprintf(
  "| `%s` | %s | %s |",
  terms, coef_fmt(coef_reg), coef_fmt(coef_cas[match(terms, names(coef_cas))])
)

lines <- c(
  "# 需求弹性",
  "",
  "由 `Rscript code/scripts/21_elasticity.R` 生成，请勿手工修改。",
  "",
  "## 口径",
  "",
  "- 模型设定：`log1p(y) ~ yr + mnth + temp_c + temp_c_sq + hum_pct + windspeed + hr + date_type + weathersit + date_type:hr`。",
  "- 连续变量的半弹性 = `d log1p(y) / dx`。`y` 较大时 `log1p(y) ≈ log(y)`，可读作 `x` 每增加 1 单位需求变化的百分比；`y` 较小时只是近似。",
  sprintf(
    "- 气温保留二次项：`d log1p(y) / d temp = b_temp_c + 2 × b_temp_c_sq × temp`，按训练集平均气温 %.2f°C 代入。",
    typical_temp
  ),
  "- 因子变量给相对基准水平的乘性变化 `exp(beta) - 1`。基准为 `weathersit = 1`（晴或少云）与 `date_type = 普通工作日`。`y` 较大时近似为需求的百分比变化。",
  "- 表中连续变量为「每 +1 单位的变化（%）」，因子变量为「相对基准的变化（%）」。",
  "",
  "## 弹性表",
  "",
  "| 变量 | 注册用户（%） | 临时用户（%） | 解释 |",
  "| --- | ---: | ---: | --- |",
  elasticity_rows,
  "",
  "## 模型系数（复算用）",
  "",
  "| 项 | 注册用户 | 临时用户 |",
  "| --- | ---: | ---: |",
  coef_rows,
  "",
  "## 复算",
  "",
  "把上表系数代入以下公式即可复算弹性：",
  "",
  "```text",
  sprintf("气温（典型 %.2f°C）：100 × (b_temp_c + 2 × b_temp_c_sq × %.2f)", typical_temp, typical_temp),
  "湿度：100 × b_hum_pct",
  "风速：100 × b_windspeed",
  "天气等级 k：100 × (exp(b_weathersitk) - 1)",
  "日期类型 k：100 × (exp(b_date_typek) - 1)",
  "```",
  "",
  "## 局限",
  "",
  "- 弹性是模型系数在典型气温下的局部近似，不等于因果效应。",
  "- 因子变量的百分比变化在 `log1p` 尺度上是精确的乘性关系；换算成原始需求百分比时，`y` 较小时会有偏差。",
  "- 模型含 `date_type:hr` 交互项：日期类型与时段的主效应弹性是另一因子取基准水平（`date_type = 普通工作日`、`hr = 0`）时的相对变化；交互项本身不单独换算弹性。"
)

dir.create("docs", showWarnings = FALSE)
writeLines(lines, file.path("docs", "elasticity.md"))

cat(sprintf(
  "弹性计算完成：典型气温 %.2f°C，已写入 docs/elasticity.md\n",
  typical_temp
))

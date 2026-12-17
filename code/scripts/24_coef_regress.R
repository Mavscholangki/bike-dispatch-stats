#!/usr/bin/env Rscript
# 从两个需求回归模型提取系数与弹性，生成 outputs/coef_regress.csv 与
# docs/coef-regress.md。
# 运行：Rscript code/scripts/24_coef_regress.R

source("code/R/constants.R")
source("code/R/contract.R")
source("code/R/make_split.R")
source("code/R/outputs.R")
source("code/R/fit_demand.R")
source("code/R/elasticity.R")
source("code/R/coef_regress.R")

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

# 入库的模型经 save_model() 剥掉了 residuals 等字段，summary() 无法再算标准误。
# 因此在同一训练集上重拟合，并核对系数与入库模型一致；这样既复现了模型，
# 也保证系数表对应的就是 models/ 下的产物。
models <- lapply(DEMAND_TARGETS, function(target) {
  fitted <- fit_demand_model(train, target)
  stored <- load_model(model_paths[[target]])
  if (!isTRUE(all.equal(stats::coef(fitted), stats::coef(stored), tolerance = 1e-8))) {
    stop("重拟合模型与 ", model_paths[[target]], " 的系数不一致", call. = FALSE)
  }
  fitted
})
names(models) <- DEMAND_TARGETS

typical_temp <- mean(train$temp_c)
coefficients_table <- coef_regress_table(models, at_temp = typical_temp)
assert_coef_regress(coefficients_table)

dir.create("outputs", showWarnings = FALSE)
utils::write.csv(
  coefficients_table, file.path("outputs", "coef_regress.csv"), row.names = FALSE
)

fmt_num <- function(x, digits = 4) {
  out <- formatC(as.numeric(x), format = "g", digits = digits)
  out[is.na(x)] <- "—"
  out
}

fmt_p <- function(p) {
  ifelse(
    is.na(p), "—",
    ifelse(p < 0.001, "<0.001", formatC(as.numeric(p), format = "f", digits = 4))
  )
}

fmt_pct <- function(x) {
  ifelse(is.na(x), "—", sprintf("%+.2f%%", 100 * as.numeric(x)))
}

target_labels <- c(registered = "注册用户", casual = "临时用户")

model_section <- function(name) {
  sub <- coefficients_table[
    startsWith(coefficients_table$term, paste0(name, ":")), , drop = FALSE
  ]
  sub$coefficient <- sub("^[^:]+:", "", sub$term)

  key <- sub[
    sub$coefficient %in% c("temp_c", "hum_pct", "windspeed", "yr") |
      startsWith(sub$coefficient, "weathersit") |
      startsWith(sub$coefficient, "date_type"),
    , drop = FALSE
  ]
  key_rows <- sprintf(
    "| `%s` | %s | %s | %s | %s |",
    key$coefficient,
    fmt_num(key$estimate),
    fmt_num(key$std_error),
    fmt_pct(key$elasticity),
    fmt_p(key$p_value)
  )
  all_rows <- sprintf(
    "| `%s` | %s | %s | %s | %s |",
    sub$coefficient,
    fmt_num(sub$estimate),
    fmt_num(sub$std_error),
    fmt_num(sub$elasticity),
    fmt_p(sub$p_value)
  )

  c(
    sprintf("### %s", target_labels[[name]]),
    "",
    "关键弹性（因子水平为相对基准的百分比变化）：",
    "",
    "| 项 | 估计 | 标准误 | 弹性 | p 值 |",
    "| --- | ---: | ---: | ---: | ---: |",
    key_rows,
    "",
    "完整系数表：",
    "",
    "| 项 | 估计 | 标准误 | 弹性（原始比例） | p 值 |",
    "| --- | ---: | ---: | ---: | ---: |",
    all_rows,
    ""
  )
}

sections <- unlist(lapply(DEMAND_TARGETS, model_section), use.names = FALSE)

lines <- c(
  "# 回归系数与弹性表",
  "",
  "由 `Rscript code/scripts/24_coef_regress.R` 生成，请勿手工修改。",
  "",
  "## 口径",
  "",
  "- 模型：`log1p(target) ~ yr + mnth + temp_c + temp_c_sq + hum_pct + windspeed + hr + date_type + weathersit + date_type:hr`，`target` 为 `registered` 或 `casual`。",
  "- 系数、标准误与 p 值取自 `summary(model)$coefficients`，p 值为双侧 t 检验。",
  "- `term` 列格式为 `<模型名>:<系数名>`，模型名取 `registered` 或 `casual`，例如 `registered:temp_c`；这样一张五列表可以同时容纳两个模型。",
  "- **连续变量**（`hum_pct`、`windspeed`、`yr`）：弹性 = 半弹性 `d log1p(y) / dx = beta`。`y` 较大时可读作每增加 1 单位需求变化的百分比，`y` 较小时只是近似。`yr` 是 0/1 指示，按每跨一年处理。",
  sprintf(
    "- **气温**：一次项与二次项合并，在训练集平均气温 %.2f°C 处取 `beta_temp_c + 2 × beta_temp_c_sq × temp`。`temp_c_sq` 行本身的弹性留空（NA），因为它已并入 `temp_c` 行，单独解释会重复计算。",
    typical_temp
  ),
  "- **因子水平**（`mnth`、`hr`、`weathersit`、`date_type`）：弹性 = `exp(beta) - 1`，即相对基准水平的乘性变化；基准水平不单独成行。模型含 `date_type:hr` 交互项，`date_type` 与 `hr` 的主效应是另一因子取基准水平时的相对变化。",
  "- **交互项**（含 `:` 的项）：表示日期类型与时段组合相对基准组合的额外变化，弹性留空（NA），不单独换算。",
  "- **截距**：没有对照基准，弹性留空（NA）。",
  "- 入库模型经 `save_model()` 剥壳，`summary()` 无法再计算标准误；本脚本在同一训练集上重拟合，并核对系数与入库模型一致后再取系数矩阵。",
  "",
  "## 系数与弹性",
  "",
  sections,
  "## 复算",
  "",
  "```text",
  "连续变量：elasticity = beta",
  sprintf("气温（典型 %.2f°C）：elasticity = b_temp_c + 2 × b_temp_c_sq × %.2f", typical_temp, typical_temp),
  "因子水平 k：elasticity = exp(beta_k) - 1",
  "```",
  "",
  "把 `outputs/coef_regress.csv` 的 `estimate` 代回即可复算 `elasticity`；p 值与标准误来自重拟合模型的 `summary()`。",
  "",
  "## 局限",
  "",
  "- 弹性是 `log1p` 尺度上的局部近似，不等于因果效应；`y` 较小时百分比解读偏差更大。",
  "- 模型含 `date_type:hr` 交互项，日期类型与时段的主效应弹性是另一因子取基准水平时的相对变化；交互项本身的弹性留空。",
  "- p 值基于正态误差与固定模型设定的经典假设，未做多重比较或模型选择后的修正。",
  "- 因子水平的弹性是相对基准的乘性变化，基准水平本身不出现在表中。"
)

dir.create("docs", showWarnings = FALSE)
writeLines(lines, file.path("docs", "coef-regress.md"))

cat(sprintf(
  "系数与弹性表完成：%d 行，典型气温 %.2f°C，已写入 outputs/coef_regress.csv 与 docs/coef-regress.md\n",
  nrow(coefficients_table), typical_temp
))

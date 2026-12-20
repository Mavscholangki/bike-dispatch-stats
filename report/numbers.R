# numbers.R —— 报告的数字助手（report/ 内版本）
#
# 位置：report/numbers.R；report.Rmd 的 setup 块 source 它。
# 数据源：仓库的 outputs/ 与 data/（相对 report/ 的上一级）。
#
# 用法（在 report.Rmd 里）：
#   数字：  `r num("auc_lr")`     → 0.9602
#   弹性：  `r el("registered:yr")` → +49.16%
#   优势比：`r orv("time_slot晚高峰")` → 164.30
#   新数字：在下面 N 列表里加一项（值可以是 sprintf(...) 的结果），
#           或直接在 Rmd 里写 `r f2(...)`、`r num("...")`。
#
# 下面这些对象在 source() 之后都能在 Rmd 里直接用：
#   raw, clean（原始/清洗数据）
#   cm（classify_metrics）, met（metrics）, lbl（label_threshold）,
#   sp（split_diagnostic）, seed（seed_robustness）, ms（model_selection）,
#   pois（poisson）, sl（service_level）, tr（tradeoff_recommended）,
#   strat（strategy）, rs（residual_summary）, cr（coef_regress）,
#   al（allocation）, co（coef_classify）, outl（outliers）

repo_dir <- normalizePath("..", winslash = "/", mustWork = TRUE)

read_out <- function(name) {
  utils::read.csv(file.path(repo_dir, "outputs", name), stringsAsFactors = FALSE, check.names = FALSE)
}

raw <- utils::read.csv(file.path(repo_dir, "data", "raw", "hour.csv"), stringsAsFactors = FALSE)
clean <- readRDS(file.path(repo_dir, "data", "processed", "hour_clean.rds"))

cm <- read_out("classify_metrics.csv")
met <- read_out("metrics.csv")
lbl <- read_out("label_threshold.csv")
sp <- read_out("split_diagnostic.csv")
seed <- read_out("seed_robustness.csv")
ms <- read_out("model_selection.csv")
pois <- read_out("poisson.csv")
sl <- read_out("service_level.csv")
tr <- read_out("tradeoff_recommended.csv")
strat <- read_out("strategy.csv")
rs <- read_out("residual_summary.csv")
cr <- read_out("coef_regress.csv")
al <- read_out("allocation.csv")
co <- read_out("coef_classify.csv")
outl <- read_out("outliers.csv")

f1 <- function(x) formatC(x, format = "f", digits = 1)
f2 <- function(x) formatC(x, format = "f", digits = 2)
f4 <- function(x) formatC(x, format = "f", digits = 4)
pc <- function(x, d = 1) paste0(formatC(100 * x, format = "f", digits = d), "%")

cval <- function(model, col) cm[[col]][cm$model == model]

day_dt <- tapply(as.character(clean$date_type), clean$dteday, function(x) x[1])
dtab <- table(day_dt)

days_seq <- seq(as.Date(min(raw$dteday)), as.Date(max(raw$dteday)), by = "day")
n_expected <- length(days_seq) * 24L
n_missing <- n_expected - nrow(raw)

coll <- readLines(file.path(repo_dir, "docs", "collinearity.md"), encoding = "UTF-8")
vif_line <- function(lbl_txt) {
  hit <- grep(paste0("^\\| ", lbl_txt, " \\| *[0-9.]+ *\\| *$"), coll, value = TRUE)
  sub("^\\| [^|]+ \\| *([0-9.]+) *\\|.*$", "\\1", hit[1])
}

sdf <- function(method, split, col) sp[[col]][sp$method == method & sp$split == split]
msv <- function(target, cand, col) ms[[col]][ms$target == target & ms$candidate == cand]
poisv <- function(target, model, col) pois[[col]][pois$target == target & pois$model == model]
rsv <- function(model, col) rs[[col]][rs$model == model]
sv <- function(strategy, col) strat[[col]][strat$strategy == strategy]
slv <- function(level, col) sl[[col]][sl$service_level == level]

N <- list(
  # ---- 数据 ----
  n_rows = format(nrow(raw), big.mark = ","),
  n_days = as.character(length(days_seq)),
  n_expected = format(n_expected, big.mark = ","),
  n_missing = as.character(n_missing),
  missing_pct = sprintf("%.2f%%", 100 * n_missing / n_expected),
  mean11 = f1(mean(raw$cnt[raw$yr == 0])),
  mean12 = f1(mean(raw$cnt[raw$yr == 1])),
  yoy = sprintf("%.1f%%", 100 * (mean(raw$cnt[raw$yr == 1]) / mean(raw$cnt[raw$yr == 0]) - 1)),
  cnt_mean = f1(mean(raw$cnt)),
  cnt_med = as.character(median(raw$cnt)),
  d_workday = as.character(dtab[["普通工作日"]]),
  d_partial = as.character(dtab[["部分放假日"]]),
  d_holiday = as.character(dtab[["全民节假日"]]),
  d_weekend = as.character(dtab[["周末"]]),
  vif_temp = vif_line("温度"),
  vif_atemp = vif_line("体感温度"),
  n_outliers = as.character(nrow(outl)),
  weather4 = as.character(sum(raw$weathersit == 4)),

  # ---- 划分 ----
  train_days = as.character(sdf("day_random", "train", "days")),
  test_days = as.character(sdf("day_random", "test", "days")),
  train_hours = format(sdf("day_random", "train", "observed_hours"), big.mark = ","),
  test_hours = format(sdf("day_random", "test", "observed_hours"), big.mark = ","),
  dom24_train = format(sdf("dom24", "train", "observed_hours"), big.mark = ","),
  dom24_test = format(sdf("dom24", "test", "observed_hours"), big.mark = ","),
  dom24_train_miss = sprintf("%.2f%%", 100 * sdf("dom24", "train", "missing_rate")),
  dom24_test_miss = sprintf("%.2f%%", 100 * sdf("dom24", "test", "missing_rate")),
  dr_train_miss = sprintf("%.2f%%", 100 * sdf("day_random", "train", "missing_rate")),
  dr_test_miss = sprintf("%.2f%%", 100 * sdf("day_random", "test", "missing_rate")),

  # ---- 标签 ----
  threshold = as.character(lbl$threshold),
  pos_rate = pc(lbl$positive_rate),

  # ---- 分类 ----
  auc_lr = f4(cval("classify_lr", "auc")),
  auc_bn = f4(cval("classify_bn", "auc")),
  auc_nb = f4(cval("classify_nb", "auc")),
  acc_lr = f4(cval("classify_lr", "accuracy")),
  acc_bn = f4(cval("classify_bn", "accuracy")),
  acc_nb = f4(cval("classify_nb", "accuracy")),
  brier_lr = f4(cval("classify_lr", "brier")),
  brier_bn = f4(cval("classify_bn", "brier")),
  brier_nb = f4(cval("classify_nb", "brier")),

  # ---- 回归 ----
  rmse_reg = f2(met$rmse[met$model == "registered"]),
  mae_reg = f2(met$mae[met$model == "registered"]),
  rmse_cas = f2(met$rmse[met$model == "casual"]),
  mae_cas = f2(met$mae[met$model == "casual"]),

  # ---- 20 种子 ----
  seed_reg_lo = f2(min(seed$rmse[seed$model == "registered"])),
  seed_reg_hi = f2(max(seed$rmse[seed$model == "registered"])),
  seed_reg_med = f2(median(seed$rmse[seed$model == "registered"])),
  seed_cas_lo = f2(min(seed$rmse[seed$model == "casual"])),
  seed_cas_hi = f2(max(seed$rmse[seed$model == "casual"])),
  seed_cas_med = f2(median(seed$rmse[seed$model == "casual"])),

  # ---- 模型选择 ----
  ms_base_reg = f2(msv("registered", "baseline", "test_rmse")),
  ms_sq_reg = f2(msv("registered", "temp_sq", "test_rmse")),
  ms_int_reg = f2(msv("registered", "temp_sq_date_hr", "test_rmse")),
  ms_base_cas = f2(msv("casual", "baseline", "test_rmse")),
  ms_sq_cas = f2(msv("casual", "temp_sq", "test_rmse")),
  ms_int_cas = f2(msv("casual", "temp_sq_date_hr", "test_rmse")),
  ms_drop_reg = sprintf("%.2f%%", 100 * (1 - msv("registered", "temp_sq_date_hr", "test_rmse") /
    msv("registered", "temp_sq", "test_rmse"))),
  ms_drop_cas = sprintf("%.2f%%", 100 * (1 - msv("casual", "temp_sq_date_hr", "test_rmse") /
    msv("casual", "temp_sq", "test_rmse"))),

  # ---- 泊松 ----
  pois_rmse_reg = f2(poisv("registered", "poisson", "rmse")),
  pois_mae_reg = f2(poisv("registered", "poisson", "mae")),
  pois_rmse_cas = f2(poisv("casual", "poisson", "rmse")),
  pois_mae_cas = f2(poisv("casual", "poisson", "mae")),
  disp_reg = f2(poisv("registered", "poisson", "dispersion")),
  disp_cas = f2(poisv("casual", "poisson", "dispersion")),

  # ---- 残差 ----
  rho_reg = sprintf("%.3f", rsv("registered", "spearman_rho")),
  rho_cas = sprintf("%.3f", rsv("casual", "spearman_rho")),
  flag_reg = as.character(rsv("registered", "n_flagged")),
  flag_cas = as.character(rsv("casual", "n_flagged")),
  flag_reg_pct = sprintf("%.1f%%", 100 * rsv("registered", "n_flagged") / rsv("registered", "n")),
  flag_cas_pct = sprintf("%.1f%%", 100 * rsv("casual", "n_flagged") / rsv("casual", "n")),

  # ---- 保障率 ----
  sl50_bikes = f2(slv(0.5, "bikes")),
  sl75_bikes = f2(slv(0.75, "bikes")),
  sl90_bikes = f2(slv(0.9, "bikes")),
  sl90_short = f2(slv(0.9, "mean_shortage")),
  sl90_surp = f2(slv(0.9, "mean_surplus")),
  sl95_bikes = f2(slv(0.95, "bikes")),
  sl99_bikes = f2(slv(0.99, "bikes")),
  sl99_short = f2(slv(0.99, "mean_shortage")),
  sl99_surp = f2(slv(0.99, "mean_surplus")),
  rec_level = sprintf("%.0f%%", 100 * tr$level),
  rec_bikes = f2(tr$bikes),
  rec_short = f2(tr$mean_shortage),
  rec_surp = f2(tr$mean_surplus),

  # ---- 策略 ----
  st_fixed_alloc = f2(sv("fixed", "mean_allocated")),
  st_fixed_ful = sprintf("%.1f%%", 100 * sv("fixed", "fulfill_rate")),
  st_fixed_short = f2(sv("fixed", "mean_shortage")),
  st_fixed_surp = f2(sv("fixed", "mean_surplus")),
  st_hourly_alloc = f2(sv("hourly", "mean_allocated")),
  st_hourly_ful = sprintf("%.1f%%", 100 * sv("hourly", "fulfill_rate")),
  st_hourly_short = f2(sv("hourly", "mean_shortage")),
  st_hourly_surp = f2(sv("hourly", "mean_surplus")),
  st_dyn_alloc = f2(sv("dynamic", "mean_allocated")),
  st_dyn_ful = sprintf("%.1f%%", 100 * sv("dynamic", "fulfill_rate")),
  st_dyn_short = f2(sv("dynamic", "mean_shortage")),
  st_dyn_surp = f2(sv("dynamic", "mean_surplus")),

  # ---- 区域配比 ----
  alloc_reg = sprintf("%.1f%%", 100 * mean(al$registered_share)),
  alloc_reg_min = sprintf("%.1f%%", 100 * min(al$registered_share)),

  # ---- 决策台默认情景（普通工作日 08:00、晴、15.5°C、90% 保障率）----
  dec_alert = "89.7%",
  dec_bikes = "826.4",
  dec_commute = "95.8%",

  # ---- 规模 ----
  n_tests = "692",
  n_scripts = "112",
  n_issues = "64",
  n_prs = "55",
  n_commits = "73"
)

num <- function(key) {
  if (!key %in% names(N)) stop("未定义的数字：", key)
  N[[key]]
}

# 弹性（半弹性）：来自 outputs/coef_regress.csv 的 elasticity 列
el <- function(term) {
  v <- cr$elasticity[cr$term == term]
  if (length(v) == 0 || is.na(v)) return("—")
  sprintf("%+.2f%%", 100 * v)
}

# 优势比：来自 outputs/coef_classify.csv 的 odds_ratio 列
# 小于 0.01 的值保留 4 位小数，避免像 0.0044 被两位小数显示成 0.00
orv <- function(term) {
  v <- co$odds_ratio[co$term == term]
  if (length(v) == 0) return("—")
  if (v < 0.01) return(formatC(v, format = "f", digits = 4))
  formatC(v, format = "f", digits = 2)
}

# 图与截图：都在 report/ 下
fig <- function(name) file.path(repo_dir, "report", "figs", name)
shot <- function(name) file.path(repo_dir, "report", "figs", "screenshots", name)

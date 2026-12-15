#!/usr/bin/env Rscript
# 需求回归模型的残差诊断（F16 / D-4）。
# 产出：report/figs/residual_registered.png、report/figs/residual_casual.png、
#       outputs/residual_diagnostic.csv、outputs/residual_summary.csv、
#       docs/residual-diagnostic.md
# 运行：Rscript code/scripts/26_residual_diagnostics.R
#
# 入库模型经 save_model() 剥掉了 residuals，因此这里在与 24_coef_regress.R
# 相同的训练集上重拟合，并核对系数与入库模型一致（允许 1e-8 容差），
# 保证诊断的对象就是 models/ 下的生产模型。

source("code/R/constants.R")
source("code/R/contract.R")
source("code/R/make_split.R")
source("code/R/outputs.R")
source("code/R/fit_demand.R")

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

# 判定阈值（口径固定，写在脚本里而不是按结果回头调）：
# 学生化残差 |rstudent| > 3；杠杆 h > 2p/n；Cook 距离 > 4/n。
RSTUDENT_FLAG <- 3
COOKS_FACTOR <- 4

# 一个模型（log1p 尺度）的诊断汇总，fitted 必须与入库模型核对过系数一致。
# 结构性偏差用三类指标：
# - |残差| 与拟合值的 Spearman 相关（对数尺度下残差近似相对误差，判断异方差方向）；
# - 按年-月的平均残差最大偏差（hr / mnth / date_type 都是模型内的因子水平，
#   按它们的平均残差恒为 0，没有信息量，不检查）；
# - 按温度十分位的平均残差最大偏差（检验气温二次项是否抓住了非线性）。
diagnose_model <- function(target, train, fitted) {
  res <- stats::residuals(fitted)          # log1p 尺度原始残差
  fit <- stats::fitted(fitted)             # log1p 尺度拟合值
  rstud <- as.numeric(stats::rstudent(fitted))
  hat <- as.numeric(stats::hatvalues(fitted))
  cooks <- as.numeric(stats::cooks.distance(fitted))
  n <- nrow(train)
  p <- length(stats::coef(fitted))

  flag_rstud <- abs(rstud) > RSTUDENT_FLAG
  flag_hat <- hat > 2 * p / n
  flag_cooks <- cooks > COOKS_FACTOR / n
  flag <- flag_rstud | flag_hat | flag_cooks

  rho_test <- suppressWarnings(stats::cor.test(abs(res), fit, method = "spearman"))

  month_mean <- tapply(res, format(as.Date(train$dteday), "%Y-%m"), mean)
  worst_month <- names(month_mean)[which.max(abs(month_mean))]

  dec_breaks <- stats::quantile(train$temp_c, probs = seq(0, 1, length.out = 11))
  dec <- cut(train$temp_c, breaks = dec_breaks, include.lowest = TRUE)
  dec_mean <- tapply(res, dec, mean)
  worst_dec <- names(dec_mean)[which.max(abs(dec_mean))]

  data.frame(
    model = target, n = n, p = p,
    n_flagged = sum(flag),
    n_rstudent = sum(flag_rstud),
    n_hat = sum(flag_hat),
    n_cooks = sum(flag_cooks),
    n_flag_days = length(unique(as.Date(train$dteday[flag]))),
    spearman_rho = as.numeric(rho_test$estimate),
    spearman_p = as.numeric(rho_test$p.value),
    worst_month = worst_month,
    worst_month_mean_resid = as.numeric(month_mean[[worst_month]]),
    worst_temp_decile = worst_dec,
    worst_temp_decile_mean_resid = as.numeric(dec_mean[[worst_dec]]),
    stringsAsFactors = FALSE
  )
}

# 画一个模型的 2×2 诊断图（log1p 尺度）。
plot_diagnostics <- function(target, train, fitted, path) {
  res <- stats::residuals(fitted)
  fit <- stats::fitted(fitted)
  rstud <- as.numeric(stats::rstudent(fitted))
  hat <- as.numeric(stats::hatvalues(fitted))
  n <- nrow(train)
  p <- length(stats::coef(fitted))

  # 必须用 Windows 的 GDI 设备画中文：GDI 会按字体链接自动补上中文字形；
  # cairo 设备没有字体链接，默认字体会把中文画成方框（豆腐块）。
  grDevices::png(
    path, width = 1600, height = 1300, pointsize = 16, type = "windows"
  )
  graphics::par(mfrow = c(2, 2), mar = c(4, 4, 2.5, 1), cex.lab = 1.2, cex.axis = 1.1)

  # 1) 残差 vs 拟合值
  graphics::plot(
    fit, res, pch = 16, cex = 0.4, col = grDevices::adjustcolor("steelblue", 0.35),
    xlab = "拟合值（log1p 尺度）", ylab = "残差",
    main = sprintf("%s：残差 vs 拟合值", target)
  )
  graphics::abline(h = 0, col = "grey50", lty = 2)
  graphics::lines(stats::lowess(fit, res), col = "firebrick", lwd = 2)

  # 2) 学生化残差 QQ 图
  stats::qqnorm(rstud, pch = 16, cex = 0.4,
    col = grDevices::adjustcolor("steelblue", 0.35),
    main = sprintf("%s：学生化残差 QQ 图", target))
  stats::qqline(rstud, col = "firebrick", lwd = 2)

  # 3) 尺度-位置图
  graphics::plot(
    fit, sqrt(abs(rstud)), pch = 16, cex = 0.4,
    col = grDevices::adjustcolor("steelblue", 0.35),
    xlab = "拟合值（log1p 尺度）", ylab = expression(sqrt("|学生化残差|")),
    main = sprintf("%s：尺度-位置图", target)
  )
  graphics::lines(stats::lowess(fit, sqrt(abs(rstud))), col = "firebrick", lwd = 2)

  # 4) 学生化残差 vs 杠杆
  graphics::plot(
    hat, rstud, pch = 16, cex = 0.4,
    col = grDevices::adjustcolor("steelblue", 0.35),
    xlab = "杠杆值", ylab = "学生化残差",
    main = sprintf("%s：学生化残差 vs 杠杆", target)
  )
  graphics::abline(h = c(-RSTUDENT_FLAG, RSTUDENT_FLAG), col = "firebrick", lty = 2)
  graphics::abline(v = 2 * p / n, col = "darkgreen", lty = 2)

  grDevices::dev.off()
  invisible(path)
}

stored <- lapply(model_paths, load_model)

summaries <- list()
flag_rows <- list()
for (target in DEMAND_TARGETS) {
  fitted <- fit_demand_model(train, target)
  if (!isTRUE(all.equal(
    stats::coef(fitted), stats::coef(stored[[target]]), tolerance = 1e-8
  ))) {
    stop(
      "重拟合的 ", target, " 模型与 models/ 下入库模型系数不一致，请重跑拟合脚本。",
      call. = FALSE
    )
  }
  summaries[[target]] <- diagnose_model(target, train, fitted)

  res <- stats::residuals(fitted)
  fit <- stats::fitted(fitted)
  rstud <- as.numeric(stats::rstudent(fitted))
  hat <- as.numeric(stats::hatvalues(fitted))
  cooks <- as.numeric(stats::cooks.distance(fitted))
  n <- nrow(train)
  p <- length(stats::coef(fitted))

  flag_rstud <- abs(rstud) > RSTUDENT_FLAG
  flag_hat <- hat > 2 * p / n
  flag_cooks <- cooks > COOKS_FACTOR / n
  flag <- flag_rstud | flag_hat | flag_cooks
  reason <- ifelse(flag_rstud, "rstudent", "")
  reason <- ifelse(flag_hat, paste(reason, "hat", sep = ifelse(reason == "", "", ";")), reason)
  reason <- ifelse(flag_cooks, paste(reason, "cooks", sep = ifelse(reason == "", "", ";")), reason)

  if (any(flag)) {
    flag_rows[[target]] <- data.frame(
      model = target,
      dteday = as.Date(train$dteday[flag]),
      hr = as.integer(train$hr[flag]),
      cnt = as.numeric(train$cnt[flag]),
      fitted_log1p = fit[flag],
      residual = res[flag],
      rstudent = rstud[flag],
      hat = hat[flag],
      cooks_d = cooks[flag],
      flag = reason[flag],
      stringsAsFactors = FALSE
    )
  } else {
    flag_rows[[target]] <- data.frame(
      model = character(0), dteday = as.Date(character(0)), hr = integer(0),
      cnt = numeric(0), fitted_log1p = numeric(0), residual = numeric(0),
      rstudent = numeric(0), hat = numeric(0), cooks_d = numeric(0),
      flag = character(0), stringsAsFactors = FALSE
    )
  }

  plot_diagnostics(
    target, train, fitted,
    file.path("report", "figs", sprintf("residual_%s.png", target))
  )
}

summary_tab <- do.call(rbind, summaries)
flag_tab <- do.call(rbind, flag_rows)

dir.create("outputs", showWarnings = FALSE)
dir.create(file.path("report", "figs"), recursive = TRUE, showWarnings = FALSE)
utils::write.csv(
  flag_tab, file.path("outputs", "residual_diagnostic.csv"), row.names = FALSE
)
utils::write.csv(
  summary_tab, file.path("outputs", "residual_summary.csv"), row.names = FALSE
)

# ---- 生成 docs/residual-diagnostic.md ----

model_label <- function(name) {
  ifelse(name == "registered", "注册用户", "临时用户")
}

fmt_num <- function(x, digits = 3) formatC(x, format = "f", digits = digits)
fmt_p <- function(p) {
  ifelse(p < 0.001, "<0.001", fmt_num(p, 4))
}

summary_rows <- vapply(DEMAND_TARGETS, function(target) {
  s <- summary_tab[summary_tab$model == target, ]
  sprintf(
    "| %s | %d | %d | %d | %d | %d | %d | %.3f（p %s） | %s（%.3f） | %s（%.3f） |",
    model_label(target), s$n, s$p, s$n_flagged, s$n_rstudent, s$n_hat,
    s$n_cooks, s$spearman_rho, fmt_p(s$spearman_p), s$worst_month,
    s$worst_month_mean_resid, s$worst_temp_decile, s$worst_temp_decile_mean_resid
  )
}, character(1))

top_points <- vapply(DEMAND_TARGETS, function(target) {
  ft <- flag_tab[flag_tab$model == target, , drop = FALSE]
  if (nrow(ft) == 0) {
    return(sprintf("- %s：无被标记的极端点。", model_label(target)))
  }
  ft <- ft[order(-abs(ft$rstudent)), , drop = FALSE]
  top <- ft[seq_len(min(3, nrow(ft))), , drop = FALSE]
  rows <- vapply(seq_len(nrow(top)), function(i) {
    sprintf(
      "- %s %02d 时：cnt = %s，学生化残差 %s，杠杆 %.4f，Cook %.4f（%s）。",
      as.character(top$dteday[i]), top$hr[i], fmt_num(top$cnt[i]),
      fmt_num(top$rstudent[i]), top$hat[i], top$cooks_d[i], top$flag[i]
    )
  }, character(1))
  paste(rows, collapse = "\n")
}, character(1))

# 结构性偏差的解读句由指标自动生成，不写死结论。
struct_sentences <- vapply(DEMAND_TARGETS, function(target) {
  s <- summary_tab[summary_tab$model == target, ]
  rho <- s$spearman_rho
  if (rho > 0) {
    rho_s <- sprintf(
      "对数尺度下残差随需求水平增大（Spearman ρ = %.3f），即绝对误差随需求膨胀；",
      rho
    )
  } else {
    rho_s <- sprintf(
      "对数尺度下残差随需求水平减小（Spearman ρ = %.3f），即低需求时段（凌晨低谷）的相对误差更大；",
      rho
    )
  }
  sprintf(
    "- %s：%s 偏差最大的年-月是 %s（平均残差 %.3f），温度十分位里偏差最大的是 %s（平均残差 %.3f）。",
    model_label(target), rho_s, s$worst_month, s$worst_month_mean_resid,
    s$worst_temp_decile, s$worst_temp_decile_mean_resid
  )
}, character(1))

# 标记占比与分布由结果生成。
flag_sentences <- vapply(DEMAND_TARGETS, function(target) {
  s <- summary_tab[summary_tab$model == target, ]
  share <- 100 * s$n_flagged / s$n
  driver <- names(which.max(c(
    rstudent = s$n_rstudent, hat = s$n_hat, cooks = s$n_cooks
  )))
  sprintf(
    "- %s：标记 %d 行（占比 %.1f%%），分散在 %d 天，主要由 %s 触发（阈值 4/n 在 n = %d 时对轻度影响点较敏感）。",
    model_label(target), s$n_flagged, share, s$n_flag_days, driver, s$n
  )
}, character(1))

lines <- c(
  "# 需求回归残差诊断",
  "",
  "由 `Rscript code/scripts/26_residual_diagnostics.R` 生成，请勿手工修改。",
  "",
  "## 口径",
  "",
  "- 诊断对象是 `models/regress_registered.rds` 与 `models/regress_casual.rds` 对应的生产模型；",
  "  入库模型已剥壳，本脚本在同一训练集上重拟合并核对系数一致（容差 1e-8）。",
  "- 诊断在模型的建模尺度 `log1p(cnt)` 上做：残差、拟合值、学生化残差、杠杆与 Cook 距离都来自该尺度的 `lm()`。",
  "- 标记阈值：学生化残差 |rstudent| > 3；杠杆 h > 2p/n；Cook 距离 > 4/n。阈值先定后看，不按结果调整。",
  "- 结构检查不用 `hr` / `mnth` / `date_type` 的分组均值——这些变量本身就是模型内的因子水平，",
  "  组内平均残差恒为 0；改用年-月与温度十分位的平均残差。",
  "- 图表：每个模型一张 2×2 图（残差 vs 拟合值、学生化残差 QQ 图、尺度-位置图、学生化残差 vs 杠杆）。",
  "",
  "## 标记汇总",
  "",
  "| 模型 | 训练样本 | 参数 p | 标记行 | rstudent | hat | cooks | |残差|-拟合 Spearman | 偏差最大的年-月 | 偏差最大的温度十分位 |",
  "| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |",
  summary_rows,
  "",
  flag_sentences,
  "",
  "## 极端点（按 |学生化残差| 前 3）",
  "",
  top_points,
  "",
  "## 结构性偏差",
  "",
  struct_sentences,
  "",
  "两个结论（对数尺度残差近似相对误差，原尺度绝对误差随之反转）共同说明：",
  "误差结构随需求水平变化，同方差的预测区间假设不严格成立——",
  "改进方向是残差按预测水平分层取分位，或改用相对残差（见系统设计文档 §11-6）。",
  "",
  "## 结论对建模的影响",
  "",
  "- 标记点分散在大量日期上，不是成片的脏数据；异常检测的正式结论与保留/剔除决定见 docs/outlier-check.md，本诊断不剔除任何行。",
  "- 异方差与季节、温度的非线性残余是「预测上界」方法的前提瑕疵，报告中按已知局限如实说明。"
)

writeLines(lines, "docs/residual-diagnostic.md", useBytes = TRUE)

cat(sprintf(
  "残差诊断完成：%s 标记 %d 行（%d 天），%s 标记 %d 行（%d 天），图与文档已写入。\n",
  model_label("registered"),
  summary_tab$n_flagged[summary_tab$model == "registered"],
  summary_tab$n_flag_days[summary_tab$model == "registered"],
  model_label("casual"),
  summary_tab$n_flagged[summary_tab$model == "casual"],
  summary_tab$n_flag_days[summary_tab$model == "casual"]
))

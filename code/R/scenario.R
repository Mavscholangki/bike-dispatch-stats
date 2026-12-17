# 决策台情景预测：把一组情景输入转成三个答案。
# 依赖 constants.R、features_classify.R、fit_lr.R、fit_demand.R、
#      upper_to_service.R、allocation.R。

# 默认情景：主输入取常见值，高级设定取训练集典型值。
# 温度、湿度、风速的默认值取自 hour_clean 的中位数（15.5°C、63%、13 km/h）。
SCENARIO_DEFAULTS <- list(
  date_type = "普通工作日",
  hr = 8L,
  weathersit = 1L,
  temp_c = 15.5,
  service_level = 0.9,
  mnth = 6L,
  season = 3L,
  hum_pct = 63,
  windspeed = 13,
  yr = 1L
)

fill_scenario <- function(scenario) {
  if (!is.list(scenario)) stop("scenario 必须是 list", call. = FALSE)
  unknown <- setdiff(names(scenario), names(SCENARIO_DEFAULTS))
  if (length(unknown) > 0) {
    stop("未知的情景字段：", paste(unknown, collapse = ", "), call. = FALSE)
  }
  out <- SCENARIO_DEFAULTS
  for (nm in names(scenario)) out[[nm]] <- scenario[[nm]]
  out
}

validate_scenario <- function(s) {
  if (!is.character(s$date_type) || length(s$date_type) != 1L ||
      !s$date_type %in% DATE_TYPES) {
    stop("date_type 必须是 DATE_TYPES 中的一项", call. = FALSE)
  }
  if (!is.numeric(s$hr) || length(s$hr) != 1L || s$hr != floor(s$hr) ||
      s$hr < 0 || s$hr > 23) {
    stop("hr 必须是 0 到 23 的整数", call. = FALSE)
  }
  if (!is.numeric(s$weathersit) || length(s$weathersit) != 1L ||
      !s$weathersit %in% 1:3) {
    stop("weathersit 只能取 1 到 3", call. = FALSE)
  }
  if (!is.numeric(s$mnth) || length(s$mnth) != 1L || s$mnth != floor(s$mnth) ||
      s$mnth < 1 || s$mnth > 12) {
    stop("mnth 必须在 1 到 12 之间", call. = FALSE)
  }
  if (!is.numeric(s$season) || length(s$season) != 1L || !s$season %in% 1:4) {
    stop("season 只能取 1 到 4", call. = FALSE)
  }
  if (!is.numeric(s$yr) || length(s$yr) != 1L || !s$yr %in% c(0, 1)) {
    stop("yr 只能取 0 或 1", call. = FALSE)
  }
  if (!is.numeric(s$temp_c) || length(s$temp_c) != 1L || !is.finite(s$temp_c)) {
    stop("temp_c 必须是有限数值", call. = FALSE)
  }
  if (!is.numeric(s$hum_pct) || length(s$hum_pct) != 1L ||
      !is.finite(s$hum_pct) || s$hum_pct < 0 || s$hum_pct > 100) {
    stop("hum_pct 必须在 0 到 100 之间", call. = FALSE)
  }
  if (!is.numeric(s$windspeed) || length(s$windspeed) != 1L ||
      !is.finite(s$windspeed) || s$windspeed < 0) {
    stop("windspeed 不能为负", call. = FALSE)
  }
  if (!is.numeric(s$service_level) || length(s$service_level) != 1L ||
      !is.finite(s$service_level) || s$service_level <= 0 || s$service_level >= 1) {
    stop("service_level 必须在 0 到 1 之间", call. = FALSE)
  }
  invisible(TRUE)
}

scenario_row <- function(s) {
  data.frame(
    yr = as.numeric(s$yr),
    mnth = as.integer(s$mnth),
    hr = as.integer(s$hr),
    date_type = s$date_type,
    season = as.integer(s$season),
    weathersit = as.integer(s$weathersit),
    temp_c = as.numeric(s$temp_c),
    hum_pct = as.numeric(s$hum_pct),
    windspeed = as.numeric(s$windspeed),
    stringsAsFactors = FALSE
  )
}

# 给定情景与已加载的模型，返回预警概率、备车数、短缺、冗余与区域配比。
# models 为 list(lr, registered, casual)；residuals 为训练集总需求残差。
predict_scenario <- function(scenario = list(), models, residuals) {
  s <- fill_scenario(scenario)
  validate_scenario(s)

  needed <- c("lr", "registered", "casual")
  missing <- setdiff(needed, names(models))
  if (length(missing) > 0) {
    stop("缺少模型：", paste(missing, collapse = ", "), call. = FALSE)
  }

  row <- scenario_row(s)
  prob <- predict_lr(models$lr, row)
  reg <- predict_demand(models$registered, row)$pred
  cas <- predict_demand(models$casual, row)$pred
  total <- total_prediction(reg, cas)
  sl <- service_level_row(total, residuals, s$service_level)
  alloc <- allocation_share(reg, cas)

  list(
    scenario = s,
    alert_prob = prob,
    bikes = sl$bikes,
    mean_shortage = sl$mean_shortage,
    mean_surplus = sl$mean_surplus,
    registered_share = alloc$registered_share,
    casual_share = alloc$casual_share,
    registered_pred = reg,
    casual_pred = cas,
    total_pred = total
  )
}

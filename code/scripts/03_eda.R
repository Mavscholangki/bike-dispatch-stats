# 生成报告用的探索性图表。
# 运行：Rscript code/scripts/03_eda.R

library(ggplot2)

path <- file.path("data", "processed", "hour_clean.rds")
if (!file.exists(path)) {
  stop("缺少 ", path, "，请先运行 Rscript code/scripts/02_clean.R", call. = FALSE)
}

d <- readRDS(path)

# Windows 中文字体；其他平台换成可用的中文字体。
eda_font <- "Microsoft YaHei"
theme_eda <- theme_minimal(base_family = eda_font, base_size = 11) +
  theme(
    plot.title = element_text(face = "bold"),
    panel.grid.minor = element_blank()
  )

weather_labels <- c("1" = "晴或少云", "2" = "雾或阴", "3" = "小雨或小雪")
d$weather_label <- factor(
  weather_labels[as.character(d$weathersit)],
  levels = weather_labels
)

# 小时与日期类型的热力图
hour_type <- aggregate(cnt ~ hr + date_type, data = d, FUN = mean)
p1 <- ggplot(hour_type, aes(hr, date_type, fill = cnt)) +
  geom_tile() +
  scale_fill_viridis_c() +
  scale_x_continuous(breaks = seq(0, 23, 3)) +
  labs(
    title = "小时与日期类型的平均租借量",
    x = "小时", y = "日期类型", fill = "平均租借量（辆）"
  ) +
  theme_eda

# 月度趋势：先按日汇总，再按月求日均
daily <- aggregate(cnt ~ dteday, data = d, FUN = sum)
daily$mnth <- as.integer(format(daily$dteday, "%m"))
daily$year <- format(daily$dteday, "%Y")
monthly <- aggregate(cnt ~ year + mnth, data = daily, FUN = mean)
p2 <- ggplot(monthly, aes(mnth, cnt, color = year)) +
  geom_line(linewidth = 0.8) +
  geom_point(size = 1.5) +
  scale_x_continuous(breaks = 1:12) +
  labs(
    title = "月度租借量趋势",
    x = "月份", y = "日均租借量（辆）", color = "年份"
  ) +
  theme_eda

# 天气与租借量
p3 <- ggplot(d, aes(weather_label, cnt)) +
  geom_boxplot(fill = "grey85", outlier.size = 0.6) +
  scale_y_log10() +
  labs(
    title = "天气状况与小时租借量",
    x = "天气状况", y = "小时租借量（辆，对数刻度）"
  ) +
  theme_eda

# 数值变量相关系数矩阵
vars <- c("hr", "temp_c", "atemp_c", "hum_pct", "windspeed",
          "casual", "registered", "cnt")
var_labels <- c(
  hr = "小时", temp_c = "温度", atemp_c = "体感温度", hum_pct = "湿度",
  windspeed = "风速", casual = "临时用户", registered = "注册用户", cnt = "总租借量"
)
cm <- cor(d[, vars])
grid <- expand.grid(x = vars, y = vars, stringsAsFactors = FALSE)
grid$r <- as.vector(cm)
grid$x <- factor(grid$x, levels = vars)
grid$y <- factor(grid$y, levels = rev(vars))
p4 <- ggplot(grid, aes(x, y, fill = r)) +
  geom_tile() +
  geom_text(aes(label = sprintf("%.2f", r)), size = 2.6) +
  scale_fill_gradient2(
    low = "#2166ac", mid = "white", high = "#b2182b",
    midpoint = 0, limits = c(-1, 1)
  ) +
  scale_x_discrete(labels = var_labels) +
  scale_y_discrete(labels = var_labels) +
  labs(title = "数值变量相关系数矩阵", x = NULL, y = NULL, fill = "相关系数") +
  theme_eda +
  theme(axis.text.x = element_text(angle = 45, hjust = 1))

# 两类用户对比
profile <- aggregate(cbind(casual, registered) ~ hr, data = d, FUN = mean)
users <- rbind(
  data.frame(hr = profile$hr, user = "临时用户", value = profile$casual),
  data.frame(hr = profile$hr, user = "注册用户", value = profile$registered)
)
p5 <- ggplot(users, aes(hr, value, color = user)) +
  geom_line(linewidth = 0.8) +
  scale_x_continuous(breaks = seq(0, 23, 3)) +
  labs(
    title = "两类用户的小时租借曲线",
    x = "小时", y = "平均租借量（辆）", color = "用户类型"
  ) +
  theme_eda

# 日期类型的小时曲线，用于观察节假日效应
type_profile <- aggregate(cnt ~ hr + date_type, data = d, FUN = mean)
p6 <- ggplot(type_profile, aes(hr, cnt, color = date_type)) +
  geom_line(linewidth = 0.8) +
  scale_x_continuous(breaks = seq(0, 23, 3)) +
  labs(
    title = "不同日期类型的小时租借曲线",
    x = "小时", y = "平均租借量（辆）", color = "日期类型"
  ) +
  theme_eda

dir.create(file.path("report", "figs"), recursive = TRUE, showWarnings = FALSE)
save_fig <- function(plot, name, width = 7, height = 4.5) {
  ggsave(file.path("report", "figs", name), plot, width = width, height = height, dpi = 150)
}

save_fig(p1, "hour-date-type-heatmap.png")
save_fig(p2, "monthly-trend.png")
save_fig(p3, "weather-boxplot.png")
save_fig(p4, "correlation-matrix.png", width = 7.5, height = 6)
save_fig(p5, "user-types.png")
save_fig(p6, "holiday-effect.png")

cat("已写入 report/figs/ 下 6 张图\n")

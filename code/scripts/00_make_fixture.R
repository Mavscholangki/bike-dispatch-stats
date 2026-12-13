#!/usr/bin/env Rscript
# 从原始数据生成 200 行开发用样本数据，符合 hour_clean 契约。
# 用法：Rscript code/scripts/00_make_fixture.R

source("code/R/constants.R")
source("code/R/contract.R")
source("code/R/restore_units.R")
source("code/R/merge_weather.R")
source("code/R/classify_date.R")

FIXTURE_N <- 200L
FIXTURE_PATH <- file.path("code", "tests", "fixtures", "hour_fixture.csv")

raw <- read.csv(file.path("data", "raw", "hour.csv"), stringsAsFactors = FALSE)

clean <- merge_weather(raw)
clean <- restore_units(clean)
clean$dteday <- as.Date(clean$dteday)
clean$date_type <- classify_date(clean$dteday)
clean <- clean[, HOUR_CLEAN_COLS]
assert_hour_clean(clean)

set.seed(SPLIT_SEED)

# 每月各取 1 个前 24 天日期与 1 个 25 日后日期（各抽 4 小时），共 192 行；
# 保证两种划分方法在每个月都有训练与测试样本。
month <- format(clean$dteday, "%Y-%m")
dom <- as.integer(format(clean$dteday, "%d"))
picked_idx <- integer()

for (m in sort(unique(month))) {
  in_m <- which(month == m)
  for (is_early in c(TRUE, FALSE)) {
    sub_idx <- in_m[(dom[in_m] <= SPLIT_TRAIN_DAYS) == is_early]
    day_counts <- table(clean$dteday[sub_idx])
    eligible_days <- as.Date(names(day_counts)[day_counts >= 4L])
    chosen_day <- sample(eligible_days, 1L)
    day_rows <- sub_idx[clean$dteday[sub_idx] == chosen_day]
    picked_idx <- c(picked_idx, sample(day_rows, 4L))
  }
}

# 补齐到 200 行：优先覆盖所有日期类型与天气等级，其余随机补足。
remaining <- setdiff(seq_len(nrow(clean)), picked_idx)

for (dt in DATE_TYPES) {
  if (!any(clean$date_type[picked_idx] == dt) && length(picked_idx) < FIXTURE_N) {
    cand <- remaining[clean$date_type[remaining] == dt]
    if (length(cand) > 0L) {
      add_one <- sample(cand, 1L)
      picked_idx <- c(picked_idx, add_one)
      remaining <- setdiff(remaining, add_one)
    }
  }
}

for (w in sort(unique(clean$weathersit))) {
  if (!any(clean$weathersit[picked_idx] == w) && length(picked_idx) < FIXTURE_N) {
    cand <- remaining[clean$weathersit[remaining] == w]
    if (length(cand) > 0L) {
      add_one <- sample(cand, 1L)
      picked_idx <- c(picked_idx, add_one)
      remaining <- setdiff(remaining, add_one)
    }
  }
}

need <- FIXTURE_N - length(picked_idx)
if (need > 0L) {
  picked_idx <- c(picked_idx, sample(remaining, need))
}

fixture <- clean[picked_idx, , drop = FALSE]
fixture <- fixture[order(fixture$dteday, fixture$hr), , drop = FALSE]
rownames(fixture) <- NULL

stopifnot(nrow(fixture) == FIXTURE_N)
assert_hour_clean(fixture)

dir.create(dirname(FIXTURE_PATH), recursive = TRUE, showWarnings = FALSE)
out_df <- fixture
out_df$dteday <- format(out_df$dteday, "%Y-%m-%d")
out_df$date_type <- as.character(out_df$date_type)
tmp_con <- textConnection("csv_lines", open = "w", local = TRUE)
write.table(
  out_df,
  file = tmp_con,
  sep = ",",
  row.names = FALSE,
  col.names = TRUE,
  qmethod = "double"
)
close(tmp_con)
out_bytes <- charToRaw(enc2utf8(paste0(paste(csv_lines, collapse = "\n"), "\n")))
bin_con <- file(FIXTURE_PATH, open = "wb")
writeBin(out_bytes, bin_con)
close(bin_con)

# 读回校验，确保落盘文件可通过契约断言。
check_df <- read.csv(FIXTURE_PATH, stringsAsFactors = FALSE, encoding = "UTF-8")
check_df$dteday <- as.Date(check_df$dteday)
check_df$date_type <- factor(check_df$date_type, levels = DATE_TYPES)
stopifnot(nrow(check_df) == FIXTURE_N)
assert_hour_clean(check_df)

cat(sprintf("已生成 %d 行样本数据至 %s，并通过 assert_hour_clean() 校验。\n",
            nrow(check_df), FIXTURE_PATH))

#!/usr/bin/env Rscript
# 生成清洗后的建模数据。
# 用法：Rscript code/scripts/02_clean.R

source("code/R/constants.R")
source("code/R/contract.R")
source("code/R/restore_units.R")
source("code/R/merge_weather.R")
source("code/R/classify_date.R")
source("code/R/clean.R")

d <- read.csv(file.path("data", "raw", "hour.csv"), stringsAsFactors = FALSE)
clean <- clean_hour(d)

out_dir <- file.path("data", "processed")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
out_path <- file.path(out_dir, "hour_clean.rds")
saveRDS(clean, out_path)

cat(sprintf("清洗完成：%d 行 × %d 列，已写入 %s\n", nrow(clean), ncol(clean), out_path))

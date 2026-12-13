#!/usr/bin/env Rscript
# 计算高负荷标签阈值并写入 outputs/label_threshold.csv。
# 用法：Rscript code/scripts/13_make_label.R

source("code/R/constants.R")
source("code/R/contract.R")
source("code/R/make_split.R")
source("code/R/make_label.R")

d <- read.csv(file.path("data", "raw", "hour.csv"), stringsAsFactors = FALSE)
d$dteday <- as.Date(d$dteday)

sp <- make_split(d$dteday, method = SPLIT_METHOD, seed = SPLIT_SEED)
assert_split(sp, unique(d$dteday))

idx <- match(d$dteday, sp$dteday)
row_split <- sp$split[idx]

res <- make_label(d$cnt, row_split, quantile = HIGH_LOAD_QUANTILE)

out_dir <- "outputs"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
out_path <- file.path(out_dir, "label_threshold.csv")

out_df <- data.frame(
  threshold = res$threshold,
  positive_rate = res$positive_rate
)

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
bin_con <- file(out_path, open = "wb")
writeBin(out_bytes, bin_con)
close(bin_con)

cat(sprintf(
  "方法 %s，分位 %.2f，高负荷阈值 %.2f，正例占比 %.4f，已写入 %s\n",
  SPLIT_METHOD, HIGH_LOAD_QUANTILE, res$threshold, res$positive_rate, out_path
))

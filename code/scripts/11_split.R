# 生成训练与测试划分产物。
# 运行：Rscript code/scripts/11_split.R

source("code/R/constants.R")
source("code/R/contract.R")
source("code/R/make_split.R")

d <- read.csv("data/raw/hour.csv", stringsAsFactors = FALSE)
split <- make_split(d$dteday)
assert_split(split, unique(as.Date(d$dteday)))

dir.create("data/processed", showWarnings = FALSE)
saveRDS(split, "data/processed/split.rds")

cat(sprintf(
  "方法 %s，训练 %d 天，测试 %d 天，已写入 data/processed/split.rds\n",
  SPLIT_METHOD, sum(split$split == "train"), sum(split$split == "test")
))

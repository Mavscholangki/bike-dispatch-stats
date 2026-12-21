# Run in video/.work/analysis, a copy of code, data, docs, models and report.
# The Shiny capture reads the outputs generated here.
stopifnot(basename(normalizePath(".")) == "analysis",
          file.exists("../../../docs/strategy-test.md"))
source("code/scripts/02_clean.R")
source("code/scripts/13_make_label.R")
source("code/scripts/25_strategy_compare.R")
stopifnot(identical(readLines("docs/strategy-test.md"), readLines("../../../docs/strategy-test.md")))
source("code/R/scenario.R")
source("code/R/allocation.R")
source("code/R/features_classify.R")
source("code/R/fit_lr.R")
source("code/R/roc_compare.R")

models <- list(lr = load_model("models/classify_lr.rds"),
               registered = model_registered, casual = model_casual)
scenario <- function(type) {
  x <- predict_scenario(list(date_type = type), models, residuals)
  x[-1]
}
profile <- function(type) {
  tab <- aggregate(cnt ~ hr, subset(d, date_type == type), mean)
  tab$cnt
}
by_user <- aggregate(cbind(registered, casual) ~ hr, data = d, mean)
monthly <- tapply(d$cnt, list(format(d$dteday, "%Y-%m"), d$hr), mean)
headroom <- unname(quantile(residuals, STRATEGY_LEVEL, type = 7))
levels <- seq(TRADEOFF_LEVEL_RANGE[1], TRADEOFF_LEVEL_RANGE[2], by = .01)
sweep <- service_level_table(total_pred, residuals, levels)
# First ordinary workday in June 2012 in the held-out sample.
day <- min(test$dteday[format(test$dteday,"%Y-%m") == "2012-06" & test$date_type == "普通工作日"])
pick <- test$dteday == day
stopifnot(all(test$hr[pick] == 0:23))
test_day <- data.frame(hr=test$hr[pick], actual=actual[pick], fixed=allocations$fixed[pick],
                       hourly=allocations$hourly[pick], dynamic=allocations$dynamic[pick])
stopifnot(all.equal(mean(test_day$fixed), cmp$mean_allocated[1]),
          all.equal(sweep$bikes[levels == STRATEGY_LEVEL], cmp$mean_allocated[3]))

# Use the same predictive probabilities and ROC routine as 04_roc.R.
cutoff <- read.csv("outputs/label_threshold.csv")$threshold
scores <- data.frame(model = "classify_lr", prob = predict_lr(models$lr, test),
                     label = as.integer(actual >= cutoff))
roc <- compute_roc_df(scores)
stopifnot(round(roc$auc[1], 4) == .9602, nrow(d) == 17379, nrow(test) == 3412)
# Keep every corner of the empirical ROC staircase.
direction <- diff(roc$fpr) > 0
keep <- c(TRUE, diff(as.integer(direction)) != 0, TRUE)
freq <- function(x, step) {
  breaks <- seq(floor(min(x) / step) * step, (floor(max(x) / step)+1) * step, by = step)
  counts <- hist(x, breaks = breaks, right = FALSE, plot = FALSE)
  stopifnot(sum(counts$counts) == length(x))
  list(from = breaks[1], step = step, n = counts$counts)
}
film <- list(
  total = nrow(d), train = nrow(train), test = nrow(test),
  monthHour = monthly, work = profile("普通工作日"), weekend = profile("周末"),
  registered = by_user$registered, casual = by_user$casual,
  cutoff = cutoff, quantiles = unname(quantile(train$cnt, seq(0, 1, by = 0.01))), errors = freq(residuals, 10),
  roc = as.matrix(roc[keep, c("fpr", "tpr")]),
  fpr = mean(scores$prob[scores$label == 0] >= .5),
  recall = mean(scores$prob[scores$label == 1] >= .5),
  morning = scenario("普通工作日"), saturday = scenario("周末"),
  buffer = headroom, service = sweep, comparison = cmp,
  exampleDate = format(day, "%Y 年 %m 月 %d 日"), hourly = as.list(test_day), reductions = 100 * (1 - unname(unlist(cmp[3, c(4,6,7)])) /
                                                unname(unlist(cmp[1, c(4,6,7)]))))
stopifnot(identical(round(film$reductions, 1), c(44.7, 67.8, 75.3)))
jsonlite::write_json(film, "../../src/data.json", digits = 7, auto_unbox = TRUE)

# 按天划分训练集与测试集。
# 依赖 code/R/constants.R 中的划分参数。

make_split <- function(dteday, method = SPLIT_METHOD, seed = SPLIT_SEED) {
  dates <- sort(unique(as.Date(dteday)))
  if (length(dates) == 0) stop("没有可用日期", call. = FALSE)
  if (anyNA(dates)) stop("dteday 存在缺失", call. = FALSE)
  if (!method %in% SPLIT_METHODS) {
    stop("未知划分方法：", method, call. = FALSE)
  }

  if (identical(method, "dom24")) {
    split <- ifelse(as.integer(format(dates, "%d")) <= SPLIT_TRAIN_DAYS, "train", "test")
  } else {
    old_seed <- if (exists(".Random.seed", envir = .GlobalEnv)) {
      get(".Random.seed", envir = .GlobalEnv)
    } else {
      NULL
    }
    on.exit({
      if (is.null(old_seed)) {
        if (exists(".Random.seed", envir = .GlobalEnv)) rm(".Random.seed", envir = .GlobalEnv)
      } else {
        assign(".Random.seed", old_seed, envir = .GlobalEnv)
      }
    }, add = TRUE)

    set.seed(seed)
    month <- format(dates, "%Y-%m")
    split <- character(length(dates))
    for (m in unique(month)) {
      idx <- which(month == m)
      n_test <- max(1L, round(length(idx) * SPLIT_TEST_FRACTION))
      split[idx] <- "train"
      split[sample(idx, n_test)] <- "test"
    }
  }

  data.frame(dteday = dates, split = split, stringsAsFactors = FALSE)
}

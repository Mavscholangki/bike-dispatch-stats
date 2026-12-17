# features_classify 的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "constants.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "contract.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "features_classify.R"), local = FALSE)

read_fixture <- function() {
  path <- file.path(testthat::test_path(), "fixtures", "hour_fixture.csv")
  d <- read.csv(path, stringsAsFactors = FALSE, encoding = "UTF-8")
  d$dteday <- as.Date(d$dteday)
  d$date_type <- factor(d$date_type, levels = DATE_TYPES)
  d
}

test_that("make_time_slot 按业务时段正确映射且以日间为参照水平", {
  hrs <- 0:23
  slots <- make_time_slot(hrs)

  expect_true(is.factor(slots))
  expect_identical(levels(slots), TIME_SLOTS)
  expect_equal(as.character(slots[hrs %in% c(23, 0:6)]), rep("深夜", 8L))
  expect_equal(as.character(slots[hrs %in% 7:9]), rep("早高峰", 3L))
  expect_equal(as.character(slots[hrs %in% 10:15]), rep("日间", 6L))
  expect_equal(as.character(slots[hrs %in% 16:19]), rep("晚高峰", 4L))
  expect_equal(as.character(slots[hrs %in% 20:22]), rep("晚间", 3L))
})

test_that("features_classify 在样本数据上行一一对应、无缺失且通过契约", {
  d <- read_fixture()
  feat <- features_classify(d)

  expect_equal(nrow(feat), nrow(d))
  expect_identical(names(feat), CLASSIFY_FEATURE_COLS)
  expect_false(anyNA(feat))
  expect_invisible(assert_classify_features(feat))
})

test_that("非工作日峰值交互项仅在周末与全民节假日的对应时段取 1", {
  d <- data.frame(
    yr = c(0L, 0L, 1L, 1L, 1L),
    hr = c(8L, 8L, 8L, 12L, 17L),
    date_type = c("普通工作日", "部分放假日", "周末", "全民节假日", "周末"),
    season = c(1L, 2L, 3L, 4L, 3L),
    weathersit = c(1L, 1L, 2L, 1L, 3L),
    temp_c = c(10, 15, 20, 22, 18),
    hum_pct = c(50, 55, 60, 65, 70),
    windspeed = c(5, 8, 10, 12, 15),
    stringsAsFactors = FALSE
  )

  feat <- features_classify(d)
  expect_equal(feat$nonwork_morning, c(0L, 0L, 1L, 0L, 0L))
  expect_equal(feat$nonwork_daytime, c(0L, 0L, 0L, 1L, 0L))
  expect_equal(feat$nonwork_evening, c(0L, 0L, 0L, 0L, 1L))
})

test_that("类别变量的参照水平与常量一致", {
  d <- read_fixture()
  feat <- features_classify(d)

  expect_equal(levels(feat$time_slot)[1L], "日间")
  expect_equal(levels(feat$date_type)[1L], "普通工作日")
  expect_equal(levels(feat$weather_f)[1L], "晴")
  expect_equal(levels(feat$season_f)[1L], "冬")
  expect_equal(levels(feat$yr_f)[1L], "2011")
})

test_that("非法输入在构造特征时直接报错", {
  d <- read_fixture()

  bad_hr <- d
  bad_hr$hr[1] <- 24L
  expect_error(features_classify(bad_hr), "0 到 23")

  bad_w <- d
  bad_w$weathersit[1] <- 4L
  expect_error(features_classify(bad_w), "1 到 3")

  bad_dt <- d
  bad_dt$date_type <- as.character(bad_dt$date_type)
  bad_dt$date_type[1] <- "未知假日"
  expect_error(features_classify(bad_dt), "date_type")

  miss_col <- d
  miss_col$temp_c <- NULL
  expect_error(features_classify(miss_col), "缺列")
})

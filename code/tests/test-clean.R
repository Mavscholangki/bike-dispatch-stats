# clean_hour 的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "constants.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "contract.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "restore_units.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "merge_weather.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "classify_date.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "clean.R"), local = FALSE)

raw <- read.csv(
  file.path(testthat::test_path(), "..", "..", "data", "raw", "hour.csv"),
  stringsAsFactors = FALSE
)
clean <- clean_hour(raw)

test_that("行数与原始数据一致", {
  expect_equal(nrow(clean), nrow(raw))
})

test_that("列名与契约完全一致", {
  expect_equal(names(clean), HOUR_CLEAN_COLS)
})

test_that("结果通过契约断言", {
  expect_invisible(assert_hour_clean(clean))
})

test_that("天气等级已合并到 1 到 3", {
  expect_false(any(clean$weathersit == 4))
  expect_true(all(clean$weathersit %in% 1:3))
})

test_that("日期类型为因子且水平与常量一致", {
  expect_true(is.factor(clean$date_type))
  expect_equal(levels(clean$date_type), DATE_TYPES)
})

test_that("气象量纲已还原", {
  expect_true(all(clean$temp_c >= -8 & clean$temp_c <= 39))
  expect_true(all(clean$hum_pct >= 0 & clean$hum_pct <= 100))
  expect_true(all(clean$windspeed >= 0))
})

test_that("重复运行结果一致", {
  expect_equal(clean_hour(raw), clean)
})

test_that("不修改调用方的数据", {
  before <- names(raw)
  invisible(clean_hour(raw))
  expect_equal(names(raw), before)
})

test_that("原始数据缺列时报错并点名", {
  broken <- raw
  broken$casual <- NULL
  expect_error(clean_hour(broken), "原始数据缺列：casual")
})

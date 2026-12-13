# 开发用样本数据 hour_fixture.csv 的单元测试。
# 运行：Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'

source(file.path(testthat::test_path(), "..", "R", "constants.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "contract.R"), local = FALSE)
source(file.path(testthat::test_path(), "..", "R", "make_split.R"), local = FALSE)

fixture_path <- file.path(testthat::test_path(), "fixtures", "hour_fixture.csv")

read_fixture <- function() {
  d <- read.csv(fixture_path, stringsAsFactors = FALSE, encoding = "UTF-8")
  d$dteday <- as.Date(d$dteday)
  d$date_type <- factor(d$date_type, levels = DATE_TYPES)
  d
}

test_that("样本数据存在且为 200 行、列名与契约一致", {
  expect_true(file.exists(fixture_path))
  d <- read_fixture()
  expect_equal(nrow(d), 200L)
  expect_identical(names(d), HOUR_CLEAN_COLS)
})

test_that("样本数据通过 hour_clean 契约断言", {
  d <- read_fixture()
  expect_invisible(assert_hour_clean(d))
})

test_that("样本数据覆盖全部日期类型、年份与合并后天气等级", {
  d <- read_fixture()
  expect_true(all(DATE_TYPES %in% as.character(d$date_type)))
  expect_true(all(c(0L, 1L) %in% d$yr))
  expect_true(all(1:3 %in% d$weathersit))
})

test_that("样本数据支持两种训练测试划分并通过 split 契约", {
  d <- read_fixture()
  for (m in SPLIT_METHODS) {
    s <- make_split(d$dteday, method = m, seed = SPLIT_SEED)
    expect_invisible(assert_split(s, unique(d$dteday)))
  }
})

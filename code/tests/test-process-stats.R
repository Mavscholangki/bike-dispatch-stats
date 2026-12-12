# 过程数据汇总纯函数的单元测试。
#
# 运行：
#   Rscript -e 'testthat::test_dir("code/tests")'

source(file.path(testthat::test_path(), "..", "R", "process_stats.R"), local = FALSE)

# 构造与主脚本一致的事件表（含 month 列）。
make_events <- function(account, date, metric) {
  events <- event_frame(account, date, metric)
  events$month <- format(events$date, "%Y-%m", tz = "UTC")
  events
}

test_that("parse_utc 解析带 Z 后缀的 UTC 时间", {
  parsed <- parse_utc("2026-12-12T13:18:59Z")

  expect_s3_class(parsed, "POSIXct")
  expect_equal(format(parsed, "%Y-%m-%d %H:%M:%S", tz = "UTC"), "2026-12-12 13:18:59")
  expect_equal(attr(parsed, "tzone"), "UTC")
})

test_that("parse_utc 对无 Z 后缀与向量输入保持 UTC 语义", {
  parsed <- parse_utc(c("2026-01-01T00:00:00Z", "2026-02-01T00:00:00"))

  expect_equal(format(parsed, "%Y-%m", tz = "UTC"), c("2026-01", "2026-02"))
})

test_that("parse_utc 对缺失输入返回 NA 或空向量", {
  expect_true(is.na(parse_utc(NA_character_)))
  expect_length(parse_utc(character(0)), 0L)
})

test_that("parse_utc 对非标准格式保持当前报错行为", {
  # 当前实现会把无法按 ISO 格式解析、又无法被 as.POSIXct 回退解析的字符串
  # 交给 as.POSIXct 处理，因此会报错而不是返回 NA。本 PR 只做抽取，不改变该行为。
  expect_error(parse_utc("not-a-time"), "standard unambiguous format")
  expect_error(parse_utc(""), "standard unambiguous format")
})

test_that("md_table 转义竖线并把 NA 渲染为空串", {
  df <- data.frame(
    name = c("a|b", NA),
    value = c(1, 2),
    stringsAsFactors = FALSE
  )

  out <- md_table(df)

  expect_equal(out[1], "| name | value |")
  expect_equal(out[2], "| --- | --- |")
  expect_equal(out[3], "| a\\|b | 1 |")
  expect_equal(out[4], "|  | 2 |")
})

test_that("event_frame 把缺失账号归入未知账号桶", {
  events <- event_frame(
    c("alice", NA, ""),
    c("2026-01-01T00:00:00Z", "2026-01-02T00:00:00Z", "2026-01-03T00:00:00Z"),
    "issue"
  )

  expect_equal(events$account, c("alice", UNKNOWN_ACCOUNT, UNKNOWN_ACCOUNT))
  expect_equal(events$metric, rep("issue", 3))
  expect_false(any(is.na(events$date)))
})

test_that("build_account_summary 按总数降序、未知账号置底", {
  events <- rbind(
    make_events("alice", "2026-01-02T00:00:00Z", "issue"),
    make_events("bob", c("2026-02-03T00:00:00Z", "2026-02-04T00:00:00Z"), "PR"),
    make_events(UNKNOWN_ACCOUNT, c(
      "2026-03-01T00:00:00Z", "2026-03-02T00:00:00Z", "2026-03-03T00:00:00Z"
    ), "commit")
  )

  summary_df <- build_account_summary(events)

  expect_equal(summary_df$account, c("bob", "alice", UNKNOWN_ACCOUNT))
  expect_equal(summary_df$total, c(2L, 1L, 3L))
  expect_equal(summary_df$PR, c(2L, 0L, 0L))
  expect_equal(summary_df$first, c("2026-02-03", "2026-01-02", "2026-03-01"))
  expect_equal(summary_df$last, c("2026-02-04", "2026-01-02", "2026-03-03"))
})

test_that("add_total_row 追加合计行并汇总各项", {
  events <- rbind(
    make_events("alice", "2026-01-02T00:00:00Z", "issue"),
    make_events("bob", c("2026-02-03T00:00:00Z", "2026-02-04T00:00:00Z"), "PR")
  )
  summary_df <- build_account_summary(events)

  with_total <- add_total_row(summary_df)

  expect_equal(nrow(with_total), nrow(summary_df) + 1L)
  expect_equal(with_total$account[nrow(with_total)], "合计")
  expect_equal(with_total$total[nrow(with_total)], sum(summary_df$total))
  expect_equal(with_total$issue[nrow(with_total)], sum(summary_df$issue))
  expect_equal(with_total$PR[nrow(with_total)], sum(summary_df$PR))
  expect_equal(with_total$first[nrow(with_total)], "2026-01-02")
  expect_equal(with_total$last[nrow(with_total)], "2026-02-04")
})

test_that("build_account_summary 对空事件返回空表", {
  events <- make_events(character(0), character(0), "issue")

  summary_df <- build_account_summary(events)

  expect_equal(nrow(summary_df), 0L)
  expect_equal(names(summary_df), c("account", METRICS, "total", "first", "last"))
  expect_equal(add_total_row(summary_df), summary_df)
})

test_that("build_month_summary 补齐中间缺失月份", {
  events <- rbind(
    make_events("alice", "2026-01-15T00:00:00Z", "issue"),
    make_events("bob", "2026-03-01T00:00:00Z", "PR")
  )

  month_df <- build_month_summary(events)

  expect_equal(month_df$month, c("2026-01", "2026-02", "2026-03"))
  expect_equal(month_df$issue, c(1L, 0L, 0L))
  expect_equal(month_df$PR, c(0L, 0L, 1L))
  expect_equal(month_df$total, c(1L, 0L, 1L))
})

test_that("build_month_summary 忽略无法解析时间的记录", {
  invalid <- data.frame(
    account = "bob",
    date = as.POSIXct(NA, tz = "UTC"),
    metric = "PR",
    month = NA_character_,
    stringsAsFactors = FALSE
  )
  events <- rbind(
    make_events("alice", "2026-01-15T00:00:00Z", "issue"),
    invalid
  )

  month_df <- build_month_summary(events)

  expect_equal(month_df$month, "2026-01")
  expect_equal(month_df$total, 1L)
})

test_that("build_account_month 只保留有活动的账号-月份组合", {
  events <- rbind(
    make_events("alice", c("2026-01-10T00:00:00Z", "2026-03-10T00:00:00Z"), "PR"),
    make_events("bob", "2026-02-10T00:00:00Z", "issue")
  )

  account_month <- build_account_month(events, c("alice", "bob"))

  expect_equal(account_month$account, c("alice", "alice", "bob"))
  expect_equal(account_month$month, c("2026-01", "2026-03", "2026-02"))
  expect_equal(account_month$PR, c(1L, 1L, 0L))
  expect_equal(account_month$issue, c(0L, 0L, 1L))
  expect_equal(account_month$total, c(1L, 1L, 1L))
})

test_that("build_account_month 按传入的账号顺序排序", {
  events <- rbind(
    make_events("bob", "2026-01-10T00:00:00Z", "issue"),
    make_events("alice", "2026-02-10T00:00:00Z", "PR")
  )

  account_month <- build_account_month(events, c("bob", "alice"))

  expect_equal(account_month$account, c("bob", "alice"))
})

test_that("build_account_month 对空事件返回空表", {
  events <- make_events(character(0), character(0), "issue")

  account_month <- build_account_month(events, character(0))

  expect_equal(nrow(account_month), 0L)
  expect_equal(names(account_month), c("account", "month", METRICS, "total"))
})

test_that("parse_args 接受默认值与 --key=value 形式", {
  defaults <- parse_args(character(0))
  expect_equal(defaults$repo, DEFAULT_REPO)
  expect_equal(defaults$out, DEFAULT_OUT)
  expect_false(defaults$cache_dir_explicit)
  expect_false(defaults$from_cache)
  expect_equal(defaults$per_page, 100L)

  opts <- parse_args(c("--repo=owner/name", "--per-page=50", "--from-cache"))
  expect_equal(opts$repo, "owner/name")
  expect_equal(opts$per_page, 50L)
  expect_true(opts$from_cache)
})

test_that("parse_args 对非法参数报错", {
  expect_error(parse_args("--nope"), "未知参数")
  expect_error(parse_args("--repo"), "参数缺少值")
  expect_error(parse_args(c("--repo", "bad")), "owner/name")
  expect_error(parse_args(c("--per-page", "0")), "1-100")
  expect_error(parse_args(c("--per-page", "101")), "1-100")
  expect_error(suppressWarnings(parse_args(c("--per-page", "abc"))), "1-100")
})

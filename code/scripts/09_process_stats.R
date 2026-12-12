#!/usr/bin/env Rscript
# 过程数据汇总：从 GitHub API 拉取 issue、PR、review、commit 记录，
# 按贡献者账号汇总数量与月度分布，生成 docs/process/contributions.md。
#
# 依赖：
#   - R >= 4.4.0
#   - R 包 jsonlite >= 1.8.0（见 code/env/requirements.R）
#   - GitHub 认证二选一：
#       1) gh CLI 已安装并登录（gh auth status 通过）
#       2) 环境变量 GITHUB_TOKEN（需要仓库读权限；回退使用 curl）
#
# 用法：
#   Rscript code/scripts/09_process_stats.R
#   Rscript code/scripts/09_process_stats.R --repo owner/name
#   Rscript code/scripts/09_process_stats.R --cache-dir /tmp/process-stats
#   Rscript code/scripts/09_process_stats.R --cache-dir /tmp/process-stats --from-cache
#
# 说明：
#   - 原始 JSON 默认缓存在 tempdir() 下，属于构建产物，不写入仓库。
#   - 重跑会重新拉取；保留 --cache-dir 并加 --from-cache 可按同一快照复算。
#   - 账号一律使用 GitHub login；无法关联账号的记录归入“(未关联账号)”。

options(stringsAsFactors = FALSE)

DEFAULT_REPO <- "Mavscholangki/bike-dispatch-stats"
DEFAULT_OUT <- file.path("docs", "process", "contributions.md")
DEFAULT_CACHE_DIR <- file.path(tempdir(), "bike-dispatch-stats-process-stats")
UNKNOWN_ACCOUNT <- "(未关联账号)"
METRICS <- c("issue", "PR", "review", "commit")

usage <- function() {
  cat(
    "用法：Rscript code/scripts/09_process_stats.R [选项]\n\n",
    "选项：\n",
    "  --repo owner/name   仓库，默认 ", DEFAULT_REPO, "\n",
    "  --out path          输出文档，默认 ", DEFAULT_OUT, "\n",
    "  --cache-dir path    原始 JSON 缓存目录，默认 tempdir()/bike-dispatch-stats-process-stats\n",
    "  --from-cache        不访问网络，直接用缓存复算（需要缓存目录中已有 metadata.json）\n",
    "  --per-page n        每页条数，1-100，默认 100\n",
    "  -h, --help          显示本帮助\n",
    sep = ""
  )
}

parse_args <- function(args) {
  opts <- list(
    repo = DEFAULT_REPO,
    out = DEFAULT_OUT,
    cache_dir = DEFAULT_CACHE_DIR,
    cache_dir_explicit = FALSE,
    from_cache = FALSE,
    per_page = 100L,
    help = FALSE
  )

  i <- 1L
  while (i <= length(args)) {
    arg <- args[[i]]

    if (arg %in% c("-h", "--help")) {
      opts$help <- TRUE
      i <- i + 1L
      next
    }
    if (arg == "--from-cache") {
      opts$from_cache <- TRUE
      i <- i + 1L
      next
    }

    key <- sub("=.*$", "", arg)
    value <- if (grepl("=", arg, fixed = TRUE)) sub("^[^=]*=", "", arg) else NULL

    if (key %in% c("--repo", "--out", "--cache-dir", "--per-page")) {
      if (is.null(value)) {
        if (i == length(args)) stop("参数缺少值：", arg, call. = FALSE)
        value <- args[[i + 1L]]
        i <- i + 2L
      } else {
        i <- i + 1L
      }
      if (key == "--repo") opts$repo <- value
      if (key == "--out") opts$out <- value
      if (key == "--cache-dir") {
        opts$cache_dir <- value
        opts$cache_dir_explicit <- TRUE
      }
      if (key == "--per-page") opts$per_page <- as.integer(value)
      next
    }

    stop("未知参数：", arg, "（用 --help 查看用法）", call. = FALSE)
  }

  if (!grepl("^[^/]+/[^/]+$", opts$repo)) {
    stop("--repo 格式应为 owner/name", call. = FALSE)
  }
  if (is.na(opts$per_page) || opts$per_page < 1L || opts$per_page > 100L) {
    stop("--per-page 必须是 1-100 的整数", call. = FALSE)
  }
  opts
}

# 将 GitHub 时间戳解析为 UTC POSIXct；无法解析时返回 NA。
parse_utc <- function(x) {
  x <- as.character(x)
  if (length(x) == 0) return(as.POSIXct(character(0), tz = "UTC"))
  x2 <- sub("Z$", "", x)
  out <- as.POSIXct(x2, format = "%Y-%m-%dT%H:%M:%OS", tz = "UTC")
  bad <- is.na(out) & !is.na(x)
  if (any(bad)) out[bad] <- as.POSIXct(x2[bad], tz = "UTC")
  out
}

login_of <- function(x) {
  if (is.null(x) || is.null(x$login)) return(NA_character_)
  as.character(x$login)
}

chr_of <- function(x) {
  if (is.null(x) || length(x) == 0) return(NA_character_)
  as.character(x[[1L]])
}

event_frame <- function(accounts, dates, metric) {
  accounts <- as.character(accounts)
  accounts[is.na(accounts) | !nzchar(accounts)] <- UNKNOWN_ACCOUNT
  data.frame(
    account = accounts,
    date = parse_utc(dates),
    metric = rep(metric, length(accounts)),
    stringsAsFactors = FALSE
  )
}

md_table <- function(df) {
  esc <- function(x) {
    x <- as.character(x)
    x[is.na(x)] <- ""
    gsub("|", "\\|", x, fixed = TRUE)
  }
  header <- paste0("| ", paste(esc(names(df)), collapse = " | "), " |")
  rule <- paste0("| ", paste(rep("---", ncol(df)), collapse = " | "), " |")
  body <- vapply(seq_len(nrow(df)), function(i) {
    paste0("| ", paste(esc(unlist(df[i, , drop = FALSE], use.names = FALSE)), collapse = " | "), " |")
  }, character(1))
  c(header, rule, body)
}

api_path <- function(repo, suffix) paste0("repos/", repo, "/", suffix)

with_page <- function(path, per_page, page) {
  sep <- if (grepl("?", path, fixed = TRUE)) "&" else "?"
  paste0(path, sep, "per_page=", per_page, "&page=", page)
}

setup_backend <- function() {
  gh <- Sys.which("gh")
  if (nzchar(gh)) {
    status <- suppressWarnings(system2(gh, shQuote(c("auth", "status")), stdout = FALSE, stderr = FALSE))
    if (identical(as.integer(status), 0L)) {
      return(list(kind = "gh", gh = gh, curl = NA_character_, token = NA_character_))
    }
  }

  token <- Sys.getenv("GITHUB_TOKEN")
  if (!nzchar(token)) token <- Sys.getenv("GH_TOKEN")
  if (!nzchar(token)) {
    stop(
      "未找到可用的 GitHub 认证：gh CLI 未安装或未登录，且未设置 GITHUB_TOKEN。\n",
      "请先运行 gh auth login，或 export GITHUB_TOKEN=<token>（需要仓库读权限）。",
      call. = FALSE
    )
  }

  curl <- Sys.which("curl")
  if (!nzchar(curl)) {
    stop("gh CLI 不可用，且找不到 curl，无法使用 GITHUB_TOKEN 回退。", call. = FALSE)
  }

  list(kind = "curl", gh = NA_character_, curl = curl, token = token)
}

fetch_page <- function(path, dest, page, backend, per_page) {
  tmp <- paste0(dest, ".part")
  err <- paste0(dest, ".err")
  on.exit(unlink(c(tmp, err)), add = TRUE)

  endpoint <- with_page(path, per_page, page)
  if (backend$kind == "gh") {
    status <- system2(
      backend$gh,
      shQuote(c("api", "--method", "GET", endpoint)),
      stdout = tmp, stderr = err
    )
  } else {
    status <- system2(
      backend$curl,
      shQuote(c(
        "-fsSL",
        "-H", "Accept: application/vnd.github+json",
        "-H", paste0("Authorization: Bearer ", backend$token),
        "-H", "X-GitHub-Api-Version: 2022-11-28",
        paste0("https://api.github.com/", endpoint)
      )),
      stdout = tmp, stderr = err
    )
  }

  if (!identical(as.integer(status), 0L)) {
    detail <- if (file.exists(err)) paste(readLines(err, warn = FALSE), collapse = "\n") else ""
    stop(
      "GitHub API 请求失败：", path, "（第 ", page, " 页）",
      if (nzchar(detail)) paste0("\n", detail) else "",
      call. = FALSE
    )
  }

  if (!file.copy(tmp, dest, overwrite = TRUE)) {
    stop("无法写入缓存文件：", dest, call. = FALSE)
  }
  invisible(dest)
}

fetch_pages <- function(path, prefix, backend, per_page, cache_dir, from_cache) {
  pages <- list()
  page <- 1L

  repeat {
    cache_file <- file.path(cache_dir, sprintf("%s_page_%03d.json", prefix, page))
    if (!from_cache || !file.exists(cache_file)) {
      if (from_cache) {
        stop("--from-cache 缺少缓存文件：", cache_file, call. = FALSE)
      }
      fetch_page(path, cache_file, page, backend, per_page)
    }

    items <- tryCatch(
      jsonlite::fromJSON(cache_file, simplifyVector = FALSE),
      error = function(e) {
        stop("缓存 JSON 解析失败：", cache_file, "：", conditionMessage(e), call. = FALSE)
      }
    )
    if (!is.list(items)) {
      stop("GitHub API 返回格式异常：", cache_file, call. = FALSE)
    }
    if (length(items) == 0) break

    pages[[length(pages) + 1L]] <- items
    if (length(items) < per_page) break

    page <- page + 1L
    if (page > 1000L) stop("分页超过 1000 页，已中止。", call. = FALSE)
  }

  if (length(pages) == 0) return(list())
  unlist(pages, recursive = FALSE)
}

read_metadata <- function(cache_dir) {
  path <- file.path(cache_dir, "metadata.json")
  if (!file.exists(path)) {
    stop(
      "--from-cache 需要缓存元数据：", path,
      "（请先不带 --from-cache 运行一次）",
      call. = FALSE
    )
  }
  jsonlite::fromJSON(path, simplifyVector = TRUE)
}

write_metadata <- function(cache_dir, repo, fetched_at, per_page, method) {
  jsonlite::write_json(
    list(repo = repo, fetched_at = fetched_at, per_page = per_page, method = method),
    file.path(cache_dir, "metadata.json"),
    auto_unbox = TRUE, pretty = TRUE
  )
}

build_account_summary <- function(events) {
  if (nrow(events) == 0) {
    return(data.frame(
      account = character(0),
      issue = integer(0), PR = integer(0), review = integer(0), commit = integer(0),
      total = integer(0), first = character(0), last = character(0),
      stringsAsFactors = FALSE
    ))
  }

  accounts <- sort(unique(events$account), method = "radix")
  out <- data.frame(account = accounts, stringsAsFactors = FALSE)
  for (m in METRICS) {
    out[[m]] <- vapply(accounts, function(a) {
      sum(events$account == a & events$metric == m)
    }, integer(1))
  }
  out$total <- as.integer(rowSums(out[METRICS]))

  out$first <- vapply(accounts, function(a) {
    d <- events$date[events$account == a]
    d <- d[!is.na(d)]
    if (length(d) == 0) NA_character_ else format(min(d), "%Y-%m-%d", tz = "UTC")
  }, character(1))
  out$last <- vapply(accounts, function(a) {
    d <- events$date[events$account == a]
    d <- d[!is.na(d)]
    if (length(d) == 0) NA_character_ else format(max(d), "%Y-%m-%d", tz = "UTC")
  }, character(1))

  unknown_last <- out$account == UNKNOWN_ACCOUNT
  out <- out[order(unknown_last, -out$total, out$account, method = "radix"), , drop = FALSE]
  rownames(out) <- NULL
  out
}

add_total_row <- function(summary_df) {
  if (nrow(summary_df) == 0) return(summary_df)
  first <- summary_df$first[!is.na(summary_df$first)]
  last <- summary_df$last[!is.na(summary_df$last)]
  total <- data.frame(
    account = "合计",
    issue = sum(summary_df$issue),
    PR = sum(summary_df$PR),
    review = sum(summary_df$review),
    commit = sum(summary_df$commit),
    total = sum(summary_df$total),
    first = if (length(first)) min(first) else NA_character_,
    last = if (length(last)) max(last) else NA_character_,
    stringsAsFactors = FALSE
  )
  rbind(summary_df, total)
}

build_month_summary <- function(events) {
  valid <- events[!is.na(events$date), , drop = FALSE]
  if (nrow(valid) == 0) {
    return(data.frame(
      month = character(0),
      issue = integer(0), PR = integer(0), review = integer(0), commit = integer(0),
      total = integer(0), stringsAsFactors = FALSE
    ))
  }

  first <- as.Date(format(min(valid$date), "%Y-%m-01", tz = "UTC"))
  last <- as.Date(format(max(valid$date), "%Y-%m-01", tz = "UTC"))
  months <- format(seq(first, last, by = "month"), "%Y-%m")

  out <- data.frame(month = months, stringsAsFactors = FALSE)
  for (m in METRICS) {
    out[[m]] <- vapply(months, function(mo) {
      sum(valid$month == mo & valid$metric == m)
    }, integer(1))
  }
  out$total <- as.integer(rowSums(out[METRICS]))
  out
}

build_account_month <- function(events, account_levels) {
  valid <- events[!is.na(events$date), , drop = FALSE]
  if (nrow(valid) == 0) {
    return(data.frame(
      account = character(0), month = character(0),
      issue = integer(0), PR = integer(0), review = integer(0), commit = integer(0),
      total = integer(0), stringsAsFactors = FALSE
    ))
  }

  pairs <- unique(valid[, c("account", "month"), drop = FALSE])
  if (nrow(pairs) == 0) {
    return(data.frame(
      account = character(0), month = character(0),
      issue = integer(0), PR = integer(0), review = integer(0), commit = integer(0),
      total = integer(0), stringsAsFactors = FALSE
    ))
  }

  pairs <- pairs[order(match(pairs$account, account_levels), pairs$month, method = "radix"), , drop = FALSE]
  for (m in METRICS) {
    pairs[[m]] <- mapply(function(a, mo) {
      sum(valid$account == a & valid$month == mo & valid$metric == m)
    }, pairs$account, pairs$month, USE.NAMES = FALSE)
  }
  pairs$total <- as.integer(rowSums(pairs[METRICS]))
  pairs <- pairs[pairs$total > 0, , drop = FALSE]
  rownames(pairs) <- NULL
  pairs
}

build_review_states <- function(review_items) {
  if (length(review_items) == 0) {
    return(data.frame(state = character(0), n = integer(0), stringsAsFactors = FALSE))
  }
  states <- vapply(review_items, function(x) {
    s <- chr_of(x$state)
    if (is.na(s)) "UNKNOWN" else s
  }, character(1))
  tab <- table(states)
  data.frame(state = names(tab), n = as.integer(tab), stringsAsFactors = FALSE)
}

command_string <- function(opts) {
  parts <- c("Rscript", "code/scripts/09_process_stats.R")
  if (!identical(opts$repo, DEFAULT_REPO)) {
    parts <- c(parts, "--repo", shQuote(opts$repo))
  }
  if (!identical(opts$out, DEFAULT_OUT)) {
    parts <- c(parts, "--out", shQuote(opts$out))
  }
  if (isTRUE(opts$cache_dir_explicit) || isTRUE(opts$from_cache)) {
    parts <- c(parts, "--cache-dir", shQuote(opts$cache_dir))
  }
  if (isTRUE(opts$from_cache)) parts <- c(parts, "--from-cache")
  paste(parts, collapse = " ")
}

generate_doc <- function(opts, fetched_at, method, events, summary_df,
                         month_df, account_month, review_states, cache_dir) {
  dt <- parse_utc(fetched_at)
  cutoff <- if (is.na(dt)) {
    as.character(fetched_at)
  } else {
    paste0(format(dt, "%Y-%m-%d %H:%M:%S", tz = "UTC"), " UTC")
  }

  metric_totals <- vapply(METRICS, function(m) sum(events$metric == m), integer(1))
  unknown_total <- sum(events$account == UNKNOWN_ACCOUNT)
  known_accounts <- sort(unique(events$account[events$account != UNKNOWN_ACCOUNT]), method = "radix")
  no_date_total <- sum(is.na(events$date))

  lines <- character()
  add <- function(...) lines <<- c(lines, ...)

  add("# 过程数据汇总", "")
  add("> 本文件由 `code/scripts/09_process_stats.R` 自动生成，请勿手工编辑。", "")
  add("## 数据来源与截止时间", "")
  add(paste0("- 仓库：`", opts$repo, "`"))
  add(paste0("- 数据截止时间：", cutoff, "（GitHub API 拉取开始时间）"))
  add(paste0("- 生成命令：`", command_string(opts), "`"))
  add(paste0("- 数据获取方式：", method))
  cache_label <- if (isTRUE(opts$cache_dir_explicit) || isTRUE(opts$from_cache)) {
    cache_dir
  } else {
    "tempdir()/bike-dispatch-stats-process-stats"
  }
  add(paste0("- 原始 JSON 缓存：`", cache_label, "`（构建产物，不入库；需要复算时用 `--cache-dir` 指定持久目录）"))
  add("")

  add("## 统计口径", "")
  add("- **issue**：`GET /repos/{owner}/{repo}/issues?state=all` 中不含 `pull_request` 字段的记录，按创建者账号与 `created_at` 统计。")
  add("- **PR**：同一接口中含 `pull_request` 字段的记录，按创建者账号与 `created_at` 统计。")
  add("- **review**：对每个 PR 调用 `GET /repos/{owner}/{repo}/pulls/{number}/reviews`，按提交者账号与 `submitted_at` 统计；同一账号对同一 PR 的多次 review 分别计数。")
  add("- **commit**：`GET /repos/{owner}/{repo}/commits` 返回的默认分支提交，按 GitHub 关联作者账号（`author.login`）与 `commit.author.date` 统计。")
  add("- **时间分布**：按 UTC 月份汇总。")
  add(paste0("- **账号**：一律使用 GitHub login；无法关联到账号的记录归入 `", UNKNOWN_ACCOUNT, "`，不按真实姓名猜测。"))
  add("")

  add("## 总览", "")
  overview <- data.frame(
    指标 = c("issue", "PR", "review", "commit", "已关联账号", "未关联账号记录"),
    数量 = as.integer(c(metric_totals, length(known_accounts), unknown_total)),
    stringsAsFactors = FALSE
  )
  add(md_table(overview))
  add("")

  add("## 按账号汇总", "")
  if (nrow(summary_df) == 0) {
    add("暂无记录。")
  } else {
    account_md <- summary_df
    names(account_md) <- c("账号", "issue", "PR", "review", "commit", "合计", "首次活动", "最近活动")
    add(md_table(account_md))
  }
  add("")

  add("## 按月份分布", "")
  if (nrow(month_df) == 0) {
    add("暂无带时间戳的记录。")
  } else {
    month_md <- month_df
    names(month_md) <- c("月份", "issue", "PR", "review", "commit", "合计")
    add(md_table(month_md))
  }
  add("")

  add("## 按账号与月份", "")
  if (nrow(account_month) == 0) {
    add("暂无带时间戳的记录。")
  } else {
    account_month_md <- account_month
    names(account_month_md) <- c("账号", "月份", "issue", "PR", "review", "commit", "合计")
    add(md_table(account_month_md))
  }
  add("")

  if (nrow(review_states) > 0) {
    add("## review 状态分布", "")
    review_md <- review_states
    names(review_md) <- c("状态", "次数")
    add(md_table(review_md))
    add("")
  }

  add("## 备注", "")
  add("- 数据来自 GitHub REST API 的当前状态；重新运行会按新的拉取时间重新统计。")
  add("- 保留原始 JSON 缓存并加 `--from-cache`，可按同一快照复算，避免仓库数据变化导致数字变化。")
  add("- commit 统计的是默认分支可达的提交；squash 合并后，PR 分支上的原始提交不会单独出现。")
  add("- review 次数按 API 返回的 review 记录计数，包含 `COMMENTED`、`DISMISSED` 等状态。")
  add(paste0("- `", UNKNOWN_ACCOUNT, "` 是无法关联到 GitHub 账号的记录的汇总桶，不按真实姓名猜测。"))
  if (no_date_total > 0) {
    add(paste0("- 有 ", no_date_total, " 条记录缺少可解析的时间戳，已计入数量，但未计入月份分布。"))
  }
  add("")

  lines
}

write_utf8 <- function(lines, path) {
  con <- file(path, open = "w", encoding = "UTF-8")
  on.exit(close(con), add = TRUE)
  writeLines(enc2utf8(lines), con = con, useBytes = TRUE)
}

main <- function() {
  opts <- parse_args(commandArgs(trailingOnly = TRUE))
  if (opts$help) {
    usage()
    return(invisible(NULL))
  }

  if (!requireNamespace("jsonlite", quietly = TRUE)) {
    stop("缺少 R 包 jsonlite。请先运行 Rscript code/env/setup.R 安装依赖。", call. = FALSE)
  }

  if (opts$from_cache) {
    if (!dir.exists(opts$cache_dir)) {
      stop("--from-cache 缓存目录不存在：", opts$cache_dir, call. = FALSE)
    }
    meta <- read_metadata(opts$cache_dir)
    if (!identical(as.character(meta$repo), opts$repo)) {
      stop("缓存仓库与 --repo 不一致：", meta$repo, call. = FALSE)
    }
    per_page <- as.integer(meta$per_page)
    if (opts$per_page != per_page) {
      message("注意：--from-cache 使用缓存中的 per_page=", per_page, "，忽略 --per-page。")
    }
    fetched_at <- as.character(meta$fetched_at)
    method <- paste0(as.character(meta$method), "（--from-cache 复算）")
    backend <- NULL
  } else {
    dir.create(opts$cache_dir, recursive = TRUE, showWarnings = FALSE)
    if (!dir.exists(opts$cache_dir)) {
      stop("无法创建缓存目录：", opts$cache_dir, call. = FALSE)
    }
    # 先移除旧元数据，避免拉取中途失败后 --from-cache 误用混合快照。
    unlink(file.path(opts$cache_dir, "metadata.json"))
    backend <- setup_backend()
    per_page <- opts$per_page
    fetched_at <- format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
    method <- if (backend$kind == "gh") "gh CLI（已登录）" else "GITHUB_TOKEN/GH_TOKEN + curl"
  }

  issue_items <- fetch_pages(
    api_path(opts$repo, "issues?state=all"), "issues",
    backend, per_page, opts$cache_dir, opts$from_cache
  )

  is_pr <- vapply(issue_items, function(x) !is.null(x$pull_request), logical(1))
  pr_items <- issue_items[is_pr]
  issue_only <- issue_items[!is_pr]

  pr_numbers <- vapply(pr_items, function(x) {
    if (is.null(x$number)) NA_integer_ else as.integer(x$number)
  }, integer(1))
  pr_numbers <- sort(unique(pr_numbers[!is.na(pr_numbers)]), method = "radix")

  review_items <- list()
  for (n in pr_numbers) {
    items <- fetch_pages(
      api_path(opts$repo, sprintf("pulls/%d/reviews", n)),
      sprintf("reviews_%d", n),
      backend, per_page, opts$cache_dir, opts$from_cache
    )
    if (length(items) > 0) review_items <- c(review_items, items)
  }

  commit_items <- fetch_pages(
    api_path(opts$repo, "commits"), "commits",
    backend, per_page, opts$cache_dir, opts$from_cache
  )

  if (!opts$from_cache) {
    write_metadata(opts$cache_dir, opts$repo, fetched_at, per_page, method)
  }

  issue_events <- event_frame(
    vapply(issue_only, function(x) login_of(x$user), character(1)),
    vapply(issue_only, function(x) chr_of(x$created_at), character(1)),
    "issue"
  )
  pr_events <- event_frame(
    vapply(pr_items, function(x) login_of(x$user), character(1)),
    vapply(pr_items, function(x) chr_of(x$created_at), character(1)),
    "PR"
  )
  review_events <- event_frame(
    vapply(review_items, function(x) login_of(x$user), character(1)),
    vapply(review_items, function(x) chr_of(x$submitted_at), character(1)),
    "review"
  )
  commit_events <- event_frame(
    vapply(commit_items, function(x) login_of(x$author), character(1)),
    vapply(commit_items, function(x) chr_of(x$commit$author$date), character(1)),
    "commit"
  )

  events <- rbind(issue_events, pr_events, review_events, commit_events)
  events$month <- format(events$date, "%Y-%m", tz = "UTC")

  summary_df <- build_account_summary(events)
  account_levels <- summary_df$account[summary_df$account != "合计"]
  month_df <- build_month_summary(events)
  account_month <- build_account_month(events, account_levels)
  review_states <- build_review_states(review_items)

  summary_with_total <- add_total_row(summary_df)

  lines <- generate_doc(
    opts, fetched_at, method, events, summary_with_total,
    month_df, account_month, review_states, opts$cache_dir
  )

  dir.create(dirname(opts$out), recursive = TRUE, showWarnings = FALSE)
  write_utf8(lines, opts$out)

  metric_totals <- vapply(METRICS, function(m) sum(events$metric == m), integer(1))
  cat("仓库：", opts$repo, "\n", sep = "")
  cat("数据截止时间：", fetched_at, "（UTC）\n", sep = "")
  cat(
    "记录数：issue ", metric_totals[["issue"]],
    "，PR ", metric_totals[["PR"]],
    "，review ", metric_totals[["review"]],
    "，commit ", metric_totals[["commit"]], "\n",
    sep = ""
  )
  cat("已生成：", opts$out, "\n", sep = "")
  cat("原始 JSON 缓存：", opts$cache_dir, "\n", sep = "")
  if (opts$from_cache) cat("模式：--from-cache（未访问网络）\n", sep = "")

  invisible(NULL)
}

main()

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

# 纯函数与口径常量统一放在 code/R/process_stats.R，便于单元测试复用。
script_file <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
script_dir <- if (length(script_file) == 1L) {
  dirname(normalizePath(sub("^--file=", "", script_file)))
} else {
  getwd()
}
source(file.path(script_dir, "..", "R", "process_stats.R"))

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

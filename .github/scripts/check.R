#!/usr/bin/env Rscript
# 仓库结构与数据契约检查。CI 与本地共用：Rscript .github/scripts/check.R

fail <- function(...) {
  message("FAIL  ", ...)
  quit(save = "no", status = 1)
}

ok <- function(...) message("OK    ", ...)

skip <- function(...) message("SKIP  ", ...)

# ---- 1. 必需文件与目录 ----
required_files <- c("README.md", "CONTRIBUTING.md", ".gitignore", ".gitattributes")
required_dirs <- c("data", "code", ".github")

missing <- c(
  required_files[!file.exists(required_files)],
  required_dirs[!dir.exists(required_dirs)]
)
if (length(missing) > 0) {
  fail("缺少必需的文件或目录：", paste(missing, collapse = ", "))
}
ok("必需文件与目录齐全")

# ---- 2. 不应入库的内容 ----
forbidden <- c("初步计划.md", "课件", "数据出处论文.pdf")
hit <- forbidden[file.exists(forbidden)]
if (length(hit) > 0) {
  fail("仓库内出现不应提交的内容：", paste(hit, collapse = ", "))
}
ok("未发现禁止入库的内容")

# ---- 3. 派生数据不应入库 ----
git <- Sys.which("git")
if (!nzchar(git)) {
  skip("未找到 git，跳过派生数据入库检查")
} else {
  tracked <- suppressWarnings(system2(
    git,
    shQuote(c("ls-files", "--", "data/processed")),
    stdout = TRUE,
    stderr = FALSE
  ))
  status <- attr(tracked, "status")
  if (!is.null(status) && status != 0L) {
    skip("git ls-files 执行失败，跳过派生数据入库检查")
  } else if (length(tracked) > 0) {
    fail(
      "data/processed/ 下存在被 git 跟踪的文件：",
      paste(tracked, collapse = ", "),
      "。派生中间数据不应入库，请从索引移除并确认 .gitignore 规则。"
    )
  } else {
    ok("data/processed/ 未被 git 跟踪")
  }
}

# ---- 4. 单文件体积 ----
all_files <- list.files(".", recursive = TRUE, full.names = TRUE)
all_files <- all_files[!dir.exists(all_files)]
sizes <- file.size(all_files)
names(sizes) <- all_files
big <- sizes[sizes > 5 * 1024^2]
big <- big[!grepl("^(\\./)?data/", names(big))]
if (length(big) > 0) {
  fail("以下文件超过 5 MB 且不在 data/ 下：", paste(names(big), collapse = ", "))
}
ok("未发现异常体积文件")

# ---- 5. R 脚本语法 ----
r_files <- list.files("code", pattern = "\\.[Rr]$", recursive = TRUE, full.names = TRUE)
if (length(r_files) > 0) {
  for (f in r_files) {
    err <- tryCatch(
      {
        parse(f)
        NULL
      },
      error = function(e) conditionMessage(e)
    )
    if (!is.null(err)) fail("语法错误 ", f, "：", err)
  }
  ok(sprintf("%d 个 R 脚本语法通过", length(r_files)))
} else {
  skip("code/ 下暂无 R 脚本")
}

# ---- 6. 数据契约 ----
data_file <- file.path("data", "raw", "hour.csv")
if (!file.exists(data_file)) {
  skip("原始数据尚未入库，跳过数据契约检查")
  quit(save = "no", status = 0)
}

d <- utils::read.csv(data_file, stringsAsFactors = FALSE)
expected_cols <- c(
  "instant", "dteday", "season", "yr", "mnth", "hr", "holiday", "weekday",
  "workingday", "weathersit", "temp", "atemp", "hum", "windspeed",
  "casual", "registered", "cnt"
)
if (!identical(names(d), expected_cols)) {
  fail("列名与约定不一致：", paste(names(d), collapse = ", "))
}
if (nrow(d) != 17379) fail("行数应为 17379，实际为 ", nrow(d))
if (anyNA(d$cnt)) fail("cnt 存在缺失值")
if (any(d$cnt != d$casual + d$registered)) fail("存在 cnt != casual + registered 的记录")
if (any(d$hr < 0 | d$hr > 23)) fail("hr 存在越界值")

ok(sprintf("数据契约通过：%d 行 × %d 列", nrow(d), ncol(d)))

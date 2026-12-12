# 过程数据汇总

> 本文件由 `code/scripts/09_process_stats.R` 自动生成，请勿手工编辑。

## 数据来源与截止时间

- 仓库：`Mavscholangki/bike-dispatch-stats`
- 数据截止时间：2026-12-12 12:50:29 UTC（GitHub API 拉取开始时间）
- 生成命令：`Rscript code/scripts/09_process_stats.R`
- 数据获取方式：gh CLI（已登录）
- 原始 JSON 缓存：`tempdir()/bike-dispatch-stats-process-stats`（构建产物，不入库；需要复算时用 `--cache-dir` 指定持久目录）

## 统计口径

- **issue**：`GET /repos/{owner}/{repo}/issues?state=all` 中不含 `pull_request` 字段的记录，按创建者账号与 `created_at` 统计。
- **PR**：同一接口中含 `pull_request` 字段的记录，按创建者账号与 `created_at` 统计。
- **review**：对每个 PR 调用 `GET /repos/{owner}/{repo}/pulls/{number}/reviews`，按提交者账号与 `submitted_at` 统计；同一账号对同一 PR 的多次 review 分别计数。
- **commit**：`GET /repos/{owner}/{repo}/commits` 返回的默认分支提交，按 GitHub 关联作者账号（`author.login`）与 `commit.author.date` 统计。
- **时间分布**：按 UTC 月份汇总。
- **账号**：一律使用 GitHub login；无法关联到账号的记录归入 `(未关联账号)`，不按真实姓名猜测。

## 总览

| 指标 | 数量 |
| --- | --- |
| issue | 51 |
| PR | 4 |
| review | 1 |
| commit | 6 |
| 已关联账号 | 2 |
| 未关联账号记录 | 0 |

## 按账号汇总

| 账号 | issue | PR | review | commit | 合计 | 首次活动 | 最近活动 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Mavscholangki | 51 | 4 | 0 | 6 | 61 | 2026-12-10 | 2026-12-12 |
| wendaining | 0 | 0 | 1 | 0 | 1 | 2026-12-11 | 2026-12-11 |
| 合计 | 51 | 4 | 1 | 6 | 62 | 2026-12-10 | 2026-12-12 |

## 按月份分布

| 月份 | issue | PR | review | commit | 合计 |
| --- | --- | --- | --- | --- | --- |
| 2026-12 | 51 | 4 | 1 | 6 | 62 |

## 按账号与月份

| 账号 | 月份 | issue | PR | review | commit | 合计 |
| --- | --- | --- | --- | --- | --- | --- |
| Mavscholangki | 2026-12 | 51 | 4 | 0 | 6 | 61 |
| wendaining | 2026-12 | 0 | 0 | 1 | 0 | 1 |

## review 状态分布

| 状态 | 次数 |
| --- | --- |
| APPROVED | 1 |

## 备注

- 数据来自 GitHub REST API 的当前状态；重新运行会按新的拉取时间重新统计。
- 保留原始 JSON 缓存并加 `--from-cache`，可按同一快照复算，避免仓库数据变化导致数字变化。
- commit 统计的是默认分支可达的提交；squash 合并后，PR 分支上的原始提交不会单独出现。
- review 次数按 API 返回的 review 记录计数，包含 `COMMENTED`、`DISMISSED` 等状态。
- `(未关联账号)` 是无法关联到 GitHub 账号的记录的汇总桶，不按真实姓名猜测。


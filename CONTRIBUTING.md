# 参与贡献

## 工作方式

每个任务先建 Issue，再开分支，最后提 Pull Request。`main` 分支受保护，只能通过 PR 合入。

1. 在 Issue 中写清目标、范围与验收条件；领取后把 `status:` 标签改为 `status:in-progress`。
2. 从最新 `main` 切出分支，命名 `feat/<issue>-<slug>`、`fix/<issue>-<slug>`、`data/<slug>` 或 `docs/<slug>`。
3. 提交信息使用 Conventional Commits，例如 `feat(preprocess): 还原温度量纲`。
4. PR 关联 Issue（`Closes #12`），填写验证结果与 AI 参与情况
5. CI 变绿后合并，squash 或 merge 均可，分支自动删除。审查自愿，不作为合并条件。

## 本地环境

需要 R 4.4 及以上版本。首次克隆后：

```sh
Rscript code/env/check.R   # 只读自检，列出缺失或版本过低的依赖
Rscript code/env/setup.R   # 安装缺失依赖；加 --dry-run 只报告不安装
```

依赖清单在 `code/env/requirements.R`，新增依赖只改这一处。

## 约定

- 一个 PR 只做一件可独立验收的事；范围变大就拆 Issue。
- 提交前在本地跑一遍 CI 会做的检查：`Rscript .github/scripts/check.R`。
- 提交前跑单元测试：`Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'`。
- 测试文件放在 `code/tests/`，命名为 `test-<模块>.R`。
- 改动 `code/R/constants.R` 前先 rebase 到最新 `main`，该文件被多条线共用。
- 修改生成脚本后必须重跑脚本并提交生成的文档，保证文档与脚本输出一致。
- 脚本不写绝对路径，随机过程固定种子。

## 不要提交

- 课程课件、作业题目、参考资料 PDF
- 个人草稿与未定稿文档
- 派生的中间数据（`data/processed/`）
- 含学号、联系方式等个人信息的文件

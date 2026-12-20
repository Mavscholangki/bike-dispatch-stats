# 报告（E-1 / #49）

- `report.Rmd`：正文源文件
- `numbers.R`：数字助手，读 `../outputs/` 与 `../data/`
- `report.docx` / `report.pdf`：渲染结果
- `figs/`：报告用图（已裁掉顶部标题，覆盖了脚本生成的版本；重跑 `33_run_all.R` 会还原成带标题的图）
- `figs/screenshots/`：手工截图（放 `decision.png` 即自动引用）

## 渲染

需要 pandoc（已装：`C:\Users\Xiaoj\AppData\Local\Pandoc`，3.14）。

```powershell
cd D:\Projects\stat_project\bike-dispatch-stats\report
$env:RSTUDIO_PANDOC = "C:\Users\Xiaoj\AppData\Local\Pandoc"
Rscript -e "rmarkdown::render('report.Rmd', output_format = 'word_document')"
```

输出 `report.docx`（同目录）。在 Word 里调格式后「另存为」PDF → `report/report.pdf`。
Word 打开后右键目录 → 更新域，目录才会有条目（LibreOffice 预览里是空的）。

> 在 Word 里手动改过之后不要再 render，会覆盖那些改动。流程：文字在 Rmd 里改到定稿 → 最后 render → 只在 Word 里做排版。

## 章节与数据来源

| 节 | 主要数据来源 |
| --- | --- |
| 摘要 | 全篇 |
| 1 系统概览 | `README.md`；系统截图（`figs/screenshots/`） |
| 2 问题背景 | `data/raw/hour.csv`；Fanaee-T & Gama (2014) |
| 3.1 变量 | `data/raw/hour.csv` |
| 3.2 数据质量 | `docs/missing-hours.md`、`outputs/outliers.csv` |
| 3.3 预处理 | `docs/date-types.md`、`docs/collinearity.md` |
| 3.4 训练与测试划分 | `outputs/split_diagnostic.csv` |
| 3.5 探索性分析 | `figs/hour-date-type-heatmap.png`、`monthly-trend.png`、`weather-boxplot.png`、`correlation-matrix.png`、`user-types.png`、`holiday-effect.png` |
| 3.6 方差分析 | `docs/anova.md` |
| 4.1 高负荷预警：三种分类模型 | `outputs/classify_metrics.csv`、`figs/roc.png`、`figs/bn_structure.png` |
| 4.2 需求回归：双响应对数线性模型 | `outputs/model_selection.csv`、`metrics.csv`、`poisson.csv`、`seed_robustness.csv`、`residual_summary.csv`、`figs/residual_registered.png`、`figs/residual_casual.png` |
| 4.3 投放策略评估 | `outputs/strategy.csv`、`strategy_test.csv`、`tradeoff_recommended.csv`、`figs/tradeoff.png` |
| 5.1 预警模型 | `outputs/coef_classify.csv` |
| 5.2 需求回归 | `outputs/coef_regress.csv`、`docs/elasticity.md` |
| 5.3 保障率到备车数的转换 | `outputs/service_level.csv` |
| 5.4 区域配比 | `outputs/allocation.csv` |
| 5.5 决策台设计 | `code/R/scenario.R`；系统截图 |
| 6 团队合作及过程管理 | `docs/process/contributions.md`（截至 2026-12-12，定稿前需重跑 `09_process_stats.R`） |
| 7 项目总结 | 全篇 |
| 8 项目中 AI 工具使用情况 | PR 的「AI 参与情况」栏 |
| 附录 A 复现 | `README.md` |
| 附录 B 关键数字速查 | `outputs/` 各文件 |

## 数字怎么用（inline R）

`numbers.R` 在 setup 块里已经 `source`。正文里直接写反引号 + r：

| 写法 | 结果 |
| --- | --- |
| `` `r num("auc_lr")` `` | 0.9602 |
| `` `r num("rmse_reg")` `` | 45.94 |
| `` `r el("registered:yr")` `` | +49.16% |
| `` `r orv("time_slot晚高峰")` `` | 164.30 |
| `` `r num("sl90_bikes")` `` | 250.40 |
| `` `r num("st_dyn_ful")` `` | 90.2% |

- 键名清单在 `numbers.R` 的 `N <- list(...)` 里（约 90 个）。
- 要加新数字：在 `N` 里加一行，或在 Rmd 里直接写 `` `r f2(mean(raw$cnt))` ``。
- `raw`、`clean`、`cm`、`met`、`ms`、`strat`、`sl`、`tr`、`cr`、`co` 等对象都可用。
- 数字是**字符串**（已格式化），不要再用 `sprintf("%.2f", ...)` 套它。
- 键名写错会让渲染报错（`未定义的数字：...`）。
- 重跑模型后重新 render，数字会一起更新；**定性结论要人确认**（比如「LR 最好」）。
- 表格里的数字用代码块里 `data.frame(...)` + `knitr::kable()` 拼，可在列里用 `num(...)` / `el(...)`。

## 图的写法

````markdown
```{r fig-1, fig.cap="图 1　四类日期的小时租借量（颜色为平均租借量，辆/小时）", out.width="92%"}
knitr::include_graphics(fig("hour-date-type-heatmap.png"))
```
````

- 题注编号是**手写**的（`图 1`、`表 1`），正文引用也写「图 1」「表 5」；调整顺序要手动改号。
- 图内现在有 ggplot 的标题 → 与题注会双重。建议裁掉顶部标题带（`roc`、`bn_structure` 是标题+副标题两行）。
  **不要覆盖 `figs/` 里脚本生成的图**：裁好的图另存到 `report/figs-clean/`（新建），
  然后 `knitr::include_graphics("figs-clean/roc.png")`（chunk 的 wd 是 report/）。
  残差图是 2×2 组图，子图小标题（「残差 vs 拟合值」等）保留。
- 截图：把 `decision.png` 放进 `figs/screenshots/`，用下面这段（文件不在就跳过）：

````markdown
```{r fig-shot, eval=file.exists(shot("decision.png")), fig.cap="图 12　决策台页面：输入情景后给出三个答案", out.width="100%"}
knitr::include_graphics(shot("decision.png"))
```
````

## 表

````markdown
```{r tbl-1}
knitr::kable(
  data.frame(页面 = c("决策台", "数据画像"), 主要内容 = c("……", "……")),
  caption = "表 1　系统的五个页面"
)
```
````

## 其他格式注意

- 标题层级：`#` 一级（章）、`##` 二级（节）；目录只到二级（`toc_depth: 2`）。
- 段落之间空一行；一段写在一行里（不要在句子中间硬换行）。
- 中文标点用全角；数字与单位之间可加空格（如 `45.94 辆/小时`）。
- 文档头里的 `toc-title: "目录"` 不要删，否则目录标题变英文。
- 不要用 LaTeX 公式（docx 里简单写法更稳），公式直接写 `text` 代码块。
- 文件名保持 `report.Rmd`，渲染产物 `report.docx`、`report.pdf` 放同目录。

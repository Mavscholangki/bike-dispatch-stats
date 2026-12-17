# 代码说明

| 目录 | 用途 |
| --- | --- |
| `env/` | 环境自检与依赖安装 |
| `R/` | 可复用函数：数据清洗、特征构造、模型拟合、指标计算 |
| `scripts/` | 可执行脚本，编号唯一，不保证执行顺序 |
| `app/` | R Shiny 原型系统 |
| `tests/` | 单元测试，文件名为 `test-<模块>.R` |

## 脚本

| 脚本 | 产出 |
| --- | --- |
| `00_make_fixture.R` | `code/tests/fixtures/hour_fixture.csv` |
| `01_missing_hours.R` | `docs/missing-hours.md` |
| `02_clean.R` | `data/processed/hour_clean.rds` |
| `03_eda.R` | `report/figs/` 下的探索性图表 |
| `04_roc.R` | `report/figs/roc.png`、`outputs/scores.csv`、`outputs/classify_metrics.csv`、`docs/classify-roc.md` |
| `09_process_stats.R` | `docs/process/contributions.md` |
| `10_date_types.R` | `docs/date-types.md` |
| `11_split.R` | `data/processed/split.rds` |
| `12_collinearity.R` | `docs/collinearity.md` |
| `13_make_label.R` | `outputs/label_threshold.csv` |
| `14_anova.R` | `outputs/anova.csv`、`docs/anova.md` |
| `15_split_diagnostic.R` | `outputs/split_diagnostic.csv`、`docs/split-diagnostic.md` |
| `16_outliers.R` | `outputs/outliers.csv`、`docs/outlier-check.md` |
| `17_fit_registered.R` | `models/regress_registered.rds`、`outputs/predictions.csv` 的 `registered` 行、`outputs/metrics.csv` |
| `18_fit_casual.R` | `models/regress_casual.rds`、`outputs/predictions.csv` 的 `casual` 行、`outputs/metrics.csv` |
| `19_service_level.R` | `outputs/service_level.csv`、`docs/service-level.md` |
| `20_allocation.R` | `outputs/allocation.csv` |
| `21_elasticity.R` | `docs/elasticity.md` |
| `22_poisson.R` | `outputs/poisson.csv`、`docs/poisson.md` |
| `23_model_selection.R` | `outputs/model_selection.csv`、`docs/model-selection.md` |
| `24_coef_regress.R` | `outputs/coef_regress.csv`、`docs/coef-regress.md` |
| `25_strategy_compare.R` | `outputs/strategy.csv`、`outputs/strategy_test.csv`、`docs/strategy-test.md` |
| `26_residual_diagnostics.R` | `report/figs/residual_registered.png`、`report/figs/residual_casual.png`、`outputs/residual_diagnostic.csv`、`outputs/residual_summary.csv`、`docs/residual-diagnostic.md` |
| `27_tradeoff.R` | `outputs/tradeoff.csv`、`outputs/tradeoff_recommended.csv`、`report/figs/tradeoff.png`、`docs/tradeoff.md` |
| `28_seed_robustness.R` | `outputs/seed_robustness.csv`、`docs/seed-robustness.md` |
| `29_fit_lr.R` | `models/classify_lr.rds`、`outputs/scores.csv`（`classify_lr`）、`outputs/classify_metrics.csv` |
| `30_fit_nb.R` | `models/classify_nb.rds`、`outputs/scores.csv`（`classify_nb`）、`outputs/classify_metrics.csv` |
| `31_fit_bn.R` | `models/classify_bn.rds`、`report/figs/bn_structure.png`、`outputs/scores.csv`（`classify_bn`）、`outputs/classify_metrics.csv` |
| `32_coef_classify.R` | `outputs/coef_classify.csv`、`docs/classify-coef.md` |
| `33_run_all.R` | 按依赖顺序重跑上表全部脚本（跳过 `09_process_stats.R`） |

编号只用于区分脚本，不代表执行顺序。`data/processed/` 与 `outputs/` 下的产物不入库，需要时按上表重跑。

## 约定

- 脚本只调用 `R/` 中的函数，不重复实现同一段逻辑。
- 所有路径从仓库根目录解析，不写绝对路径。
- 随机过程固定随机种子。

## 测试

测试放在 `code/tests/`，文件名 `test-<模块>.R`，与被测文件对应，例如 `R/contract.R` 对应 `tests/test-contract.R`。

本地运行：

```sh
Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'
```

CI 执行同一条命令，测试失败会阻断合并。

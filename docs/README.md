# 文档说明

`docs/` 下有两类文档。

## 脚本生成

文件头标注「由脚本生成，请勿手工修改」，重跑对应脚本即可更新。

| 文档 | 生成脚本 |
| --- | --- |
| `missing-hours.md` | `code/scripts/01_missing_hours.R` |
| `date-types.md` | `code/scripts/10_date_types.R` |
| `collinearity.md` | `code/scripts/12_collinearity.R` |
| `anova.md` | `code/scripts/14_anova.R` |
| `split-diagnostic.md` | `code/scripts/15_split_diagnostic.R` |
| `outlier-check.md` | `code/scripts/16_outliers.R` |
| `service-level.md` | `code/scripts/19_service_level.R` |
| `elasticity.md` | `code/scripts/21_elasticity.R` |
| `poisson.md` | `code/scripts/22_poisson.R` |
| `model-selection.md` | `code/scripts/23_model_selection.R` |
| `coef-regress.md` | `code/scripts/24_coef_regress.R` |
| `strategy-test.md` | `code/scripts/25_strategy_compare.R` |
| `residual-diagnostic.md` | `code/scripts/26_residual_diagnostics.R` |
| `tradeoff.md` | `code/scripts/27_tradeoff.R` |
| `seed-robustness.md` | `code/scripts/28_seed_robustness.R` |
| `classify-roc.md` | `code/scripts/04_roc.R` |
| `classify-coef.md` | `code/scripts/32_coef_classify.R` |
| `process/contributions.md` | `code/scripts/09_process_stats.R` |

## 手工维护

其余文档由人维护，例如方法说明、模型选择记录与评估结论。

## 约定

新增生成型文档时，在文件头写一行「由 `Rscript <脚本路径>` 生成，请勿手工修改」，并登记到上表。

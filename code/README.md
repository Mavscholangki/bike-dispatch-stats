# 代码说明

| 目录 | 用途 |
| --- | --- |
| `env/` | 环境自检与依赖安装 |
| `R/` | 可复用函数：数据清洗、特征构造、模型拟合、指标计算 |
| `scripts/` | 按分析顺序编号的脚本，`01_`、`02_` … |
| `app/` | R Shiny 原型系统 |
| `tests/` | 单元测试，文件名为 `test-<模块>.R` |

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

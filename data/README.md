# 数据说明

## 来源

| 项目 | 内容 |
| --- | --- |
| 数据集 | Bike Sharing Dataset |
| 提供方 | UCI Machine Learning Repository，数据集编号 275 |
| 页面 | https://archive.ics.uci.edu/dataset/275/bike+sharing+dataset |
| DOI | 10.24432/C5W894 |
| 覆盖范围 | 2011-01-01 至 2012-12-31，华盛顿特区 Capital Bikeshare |
| 许可 | CC BY 4.0 |

## 引用

Fanaee-T, H., & Gama, J. (2014). Event labeling combining ensemble detectors and background knowledge. *Progress in Artificial Intelligence*, 2, 113–127. https://doi.org/10.1007/s13748-013-0040-3

## 文件

`data/raw/hour.csv`：逐小时租借记录，17379 行 × 17 列。

| 字段 | 含义 |
| --- | --- |
| `instant` | 记录序号 |
| `dteday` | 日期 |
| `season` | 季节（1 冬，2 春，3 夏，4 秋） |
| `yr` | 年份（0 = 2011，1 = 2012） |
| `mnth` | 月份（1–12） |
| `hr` | 小时（0–23） |
| `holiday` | 是否节假日 |
| `weekday` | 星期（0–6） |
| `workingday` | 是否工作日（非周末且非节假日） |
| `weathersit` | 天气状况（1 晴或少云，2 雾或阴，3 小雨或小雪，4 大雨大雪或冰雹） |
| `temp` | 归一化气温 |
| `atemp` | 归一化体感温度 |
| `hum` | 归一化湿度 |
| `windspeed` | 归一化风速 |
| `casual` | 临时用户租借量 |
| `registered` | 注册用户租借量 |
| `cnt` | 总租借量 |

## 获取方式

从上面的 UCI 页面下载 `Bike-Sharing-Dataset.zip`，解压后把 `hour.csv` 放入 `data/raw/`。

已入库文件的校验值：

| 文件 | 大小 | SHA-256 |
| --- | --- | --- |
| `data/raw/hour.csv` | 1,156,736 字节 | `e03de4ee4ef4dc376ac6e04bf829673c6269e8eba5c60fa121640fa2f829504f` |

## 使用约定

- `data/raw/` 只放原始数据，不做任何修改。
- 派生的清洗结果写入 `data/processed/`，该目录不入库，由脚本生成。

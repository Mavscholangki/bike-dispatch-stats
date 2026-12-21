# bike-dispatch-stats

共享单车小时级运力配置方案 —— 统计分析与建模课程期末项目。

[下载演示视频（MP4，4 分 41 秒）](https://github.com/Mavscholangki/bike-dispatch-stats/releases/download/video-v1.0.0/bike-dispatch.mp4) · [查看视频工程与分镜说明](video/README.md)

基于华盛顿特区 Capital Bikeshare 的公开小时级租借数据，用课程讲授的统计方法回答三个连续的运营问题：

1. 未来某一小时是否需要启动高峰调度预警；
2. 在给定的服务保障率下，该时段应当准备多少辆车；
3. 这些车在通勤办公区域与休闲游览区域之间按什么比例分配。

项目最终交付一个 R Shiny 原型系统，用于展示数据预处理、模型结果与策略对比。

## 当前状态

开发阶段。任务与进度见 [Issues](https://github.com/Mavscholangki/bike-dispatch-stats/issues) 与 [Milestones](https://github.com/Mavscholangki/bike-dispatch-stats/milestones)。

## 目录结构

```text
bike-dispatch-stats/
├─ data/      原始数据与数据说明
├─ code/      分析脚本、函数库、环境自检与 Shiny 应用
├─ models/    训练好的模型（剥壳后提交）
├─ outputs/   预测、评分、指标与系数
├─ report/    项目报告与图表
├─ video/     Remotion 视频源码、旁白文案、字幕和制作脚本
└─ docs/      方法说明与过程记录
```

## 快速开始

**Windows 一键启动**：双击根目录的 `start.bat`（等价于 `Rscript code/env/launch.R`）。它依次检查依赖、缺产物时重跑管线、启动系统并打开浏览器。前提是 `Rscript` 在 PATH 中：把 R 的 `bin` 目录（如 `D:\ProgrammeFiles\R\R-4.6.1\bin`）加入 PATH，重开窗口后生效。

也可以手动执行各步：

```sh
Rscript code/env/check.R   # 检查 R 版本与依赖
Rscript code/env/setup.R   # 安装缺失依赖
Rscript code/scripts/33_run_all.R   # 按依赖顺序生成全部派生数据与产物
Rscript -e 'testthat::test_dir("code/tests", stop_on_failure = TRUE)'   # 跑单元测试
Rscript -e 'shiny::runApp("code/app")'   # 启动原型系统
```

派生数据与诊断文档由脚本生成，不入库；`33_run_all.R` 会按依赖顺序重跑全部脚本（`09_process_stats.R` 需要访问 GitHub API，默认跳过）。完整脚本清单见 [code/README.md](code/README.md)。

## 数据

来源、许可与字段说明见 [data/README.md](data/README.md)。

## 参与开发

所有改动通过 Issue 与 Pull Request 进行，`main` 分支受保护。流程见 [CONTRIBUTING.md](CONTRIBUTING.md)。

## 团队

- 温玳宁
- 熊庭楷
- 赵恩泽
- 郑书宏

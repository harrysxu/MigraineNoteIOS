# iPhone 14 真机附件

2026-12-17 iPhone 14（iOS 27.2.1）本地候选包测试截图。所有应用内发作、药物和报告均为虚构测试数据。请按批次分开审阅。

## A14 修复后真机截图

[结论、测试步骤及批次](../A14大字号复测.md) · [修复前首屏](A14-en-US-iPhone14-max-home.png) · [修复后首屏](A14/max-en-home.png)

以下为隔离 QA 包、深色外观、联网状态。英文常规为 Large，最大为 Accessibility XXXL（AX5）。「计时中」来自 `write-9`，其他为最终包。不同字号和批次的测试数据量可不同。

| 场景 | 常规字号 | 最大辅助字号 |
| --- | --- | --- |
| 首页 | [英文](A14/default-en-home.png) | [简中](A14/max-zh-Hans-home.png) · [英文](A14/max-en-home.png) · [繁中](A14/max-zh-Hant-home.png) · [日文](A14/max-ja-home.png) · [计时中](A14/max-en-running.png) · [向下浏览](A14/max-en-overview.png) |
| 低刺激记录 | [强度与部位](A14/default-en-record.png) | [未填](A14/max-en-record.png) · [已选 5 分](A14/max-en-score.png) · [前额可保存](A14/max-en-selected.png) · [丢弃确认](A14/max-en-confirm.png) |
| 历史 | [记录列表](A14/default-en-history.png) | [筛选](A14/max-en-filters.png) · [前额 5 分](A14/max-en-saved.png) |
| 免费示例 | [报告首屏](A14/default-en-sample.png) | [标识](A14/max-en-sample.png) · [期间](A14/max-en-period.png) · [发作天数、次数和平均强度](A14/max-en-intensity.png) · [用药天数](A14/max-en-medicationDays.png) |
| 个人导出 | [免费状态](A14/default-en-export.png) | [查看方案](A14/max-en-export.png) |
| 方案 | [年付默认](A14/default-en-plans.png) | [年付](A14/max-en-yearly.png) · [月付](A14/max-en-monthly.png) · [买断](A14/max-en-lifetime.png) · [重试与恢复](A14/max-en-restore.png) · [条款与隐私链接](A14/max-en-legal.png) |

英文 AX5 横屏抽查包含[首页](A14/landscape-home.png)、[选择强度前](A14/landscape-score.png)、[固定示例标识与平均强度](A14/landscape-metric.png)和[年度方案](A14/landscape-yearly.png)。系统状态栏的投屏指示来自真机取证。价格、权益、是否落库和 VoiceOver 的判断要结合报告中的日志和验证范围。

## 首轮真机截图

| 文件 | 内容 |
| --- | --- |
| `A01-zh-Hans-home.png` | 简体中文首页，简中地区启动参数 |
| `A01-en-home.png` | 英文首页，en-GB 启动参数 |
| `A01-zh-Hant-home.png` | 繁体中文首页，zh-TW 启动参数 |
| `A01-ja-home.png` | 日文首页，ja-JP 启动参数 |
| `A07-zh-Hans-offline.png` | 飞行模式下简中免费示例 |
| `A07-en-offline.png` | 飞行模式下英文免费示例 |
| `A07-zh-Hant-offline.png` | 飞行模式下繁中免费示例 |
| `A07-ja-offline.png` | 飞行模式下日文免费示例 |
| `A07-zh-Hans-en-first.png`、`A07-zh-Hans-en-second.png` | 简中和英文双语离线示例 |
| `A07-zh-Hant-en-first.png`、`A07-zh-Hant-en-second.png` | 繁中和英文双语离线示例 |
| `A11-free-export.png` | 免费用户个人导出入口 |
| `A12-offline-prices.png` | 无网络价格加载失败和禁买状态 |
| `A04-offline-*.png` | 快速计时、未评分记录和详细记录操作 |
| `A14-en-US-iPhone14-max-home.png` | 最大辅助字号下首页实机布局问题 |

四语首页截图和首次 UI 检查来源为 `DerivedData/InternationalizationQA/iphone14-20261217-Yb3Rb5RW/results/first-attachments/`。离线报告截图来源为 `results/offline-v5-attachments/`。原始结果包、升级 JSON 和完整测试日志也保留在同一独立工作目录。报告结论及缺口见[真机测试报告](../真机测试报告.md)。

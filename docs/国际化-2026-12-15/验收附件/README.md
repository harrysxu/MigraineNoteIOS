# 本地验收附件

均为本地模拟器截图或虚构测试资料，不含真实用户的健康信息。对应的运行结果和适用范围见[实施验收](../实施验收.md)。

## A14 模拟器复测

以下为 iOS 27.0 英文最大辅助字号的模拟器图，供对照布局。实际 iPhone 14 取证见[真机附件](../真机附件/README.md)。复跑命令和适用范围见[A14 复测](../A14大字号复测.md)。

| 设备和批次 | 截图 |
| --- | --- |
| iPhone 14 深色 `final-10`、`terms-17` | [首页](A14/phone-home.png) · [结束计时](A14/phone-running.png) · [保存](A14/phone-save.png) · [历史](A14/phone-history.png) · [示例强度](A14/phone-intensity.png) · [条款与隐私](A14/phone-legal.png) |
| iPhone SE 3 浅色 `se-11`、`se-terms-17` | [首页](A14/se-home.png) · [结束计时](A14/se-running.png) · [个人导出](A14/se-export.png) · [年付](A14/se-plans.png) · [条款与隐私](A14/se-legal.png) |

## 前期界面截图

- [iPhone 四语首页、记录、示例与方案](../验收附件/screens/)
- [iPad 四语首页、记录、示例与方案](../验收附件/ipad/)
- 前期 iPhone UI 附件由 report-phone.xcresult 导出至 DerivedData/InternationalizationQA/run-localecatalog-20261217/attachments-phone/。包括四语首页、记录、示例与订阅，双语示例，英文 CSV 选项，英文快速记录和大字号画面。
- 前期 iPad 四语报告循环的 XCUITest 结果为 DerivedData/InternationalizationQA/run-localecatalog-20261217/results/report-pad.xcresult。原始附件可从该结果重新导出。

旧目录截图保留为本地候选设计记录。两轮截图分别来自不同构建，审阅单张图时应以文件路径和对应结果包为准，不把旧图标成当前 Release 商店素材。

## 合成导出文件

| 文件 | 内容 |
| --- | --- |
| [个人报告 PDF](exports/Personal-zh-Hans.pdf) | 简体中文 |
| [个人报告 PDF](exports/Personal-en.pdf) | 英文 |
| [个人报告 PDF](exports/Personal-zh-Hant.pdf) | 繁体中文 |
| [个人报告 PDF](exports/Personal-ja.pdf) | 日文 |
| [个人报告 PDF](exports/Personal-zh-Hans-en.pdf) | 简中与英文 |
| [个人报告 PDF](exports/Personal-zh-Hant-en.pdf) | 繁中与英文 |
| [长字段分页 PDF](exports/LongRows.pdf) | 虚构的长药名、剂量和注释换行 |
| [CSV 样本](exports/CSV-legacy.csv) | 旧版兼容表头 |
| [CSV 样本](exports/CSV-zh-Hans.csv)、[英文](exports/CSV-en.csv)、[繁中](exports/CSV-zh-Hant.csv)、[日文](exports/CSV-ja.csv) | 本地化表头样本 |

这些文件用于验证版式、字段和语言。纸张布局仍待真机或桌面 PDF 预览目检。

## 可重建来源

XCUITest 截图可从结果包导出，不依赖工作区外路径：

```zsh
xcrun xcresulttool export attachments \
  --path DerivedData/InternationalizationQA/run-localecatalog-20261217/results/report-phone.xcresult \
  --output-path DerivedData/InternationalizationQA/run-localecatalog-20261217/attachments-phone \
  --filter '*.png'
```

## 覆盖升级截图

[升级前的简中首页](upgrade/new-before-zh_CN.png)、[英文地区界面](upgrade/new-en-en_GB.png)、[繁中地区界面](upgrade/new-zh-Hant-zh_TW.png)和[日文界面](upgrade/new-ja-ja_JP.png)来自同一轮隔离 New 设备。截图只含脚本生成的虚构记录。九表摘要、偏好和冷启动后的编辑结果见 DerivedData/InternationalizationQA/upgrade-osclzz1n/。

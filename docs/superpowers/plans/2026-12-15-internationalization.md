# 头痛管家国际化 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 让简中、英文、繁中和日文用户都能低刺激记录，能为就诊单独选择报告语言，并在升级、切语言和恢复购买后继续使用原数据与权益。

**Architecture:** 原始值负责存储、选择和统计，词表和 String Catalog 负责显示与检索别名。界面语言、地区偏好、报告语言和 StoreKit 店面分开处理。示例读固定的值类型，个人文件从一次选取的个人数据快照生成。

**Tech Stack:** Swift 5、SwiftUI、SwiftData、CloudKit、StoreKit 2、UserNotifications、String Catalog、UIGraphicsPDFRenderer、PDFKit、XCTest、XCUITest、Python 3 标准库。

**Spec:** [产品与技术约定](../../国际化-2026-12-15/README.md) · [源文与实测](../../国际化-2026-12-15/验证记录.md) · [A01–A16 验收矩阵](../../国际化-2026-12-15/验收与发布.md) · [商店与增长](../../国际化-2026-12-15/商店与增长.md)

## Global Constraints

- 2026-12-16 整理。`2.0` 仅为方案代号。勾选表示已按实际实现完成同一目标，示例接口和文件名可与最终版本不同。未勾选的组合项目含部分完成项。以[实施验收](../../国际化-2026-12-15/实施验收.md)中的实际测试类、命令、证据和限制为准。
- App 目标 iOS 17.6，Bundle ID `com.xxl.migraine-note`。保留 SwiftData 九个模型、CloudKit schema、Entitlements、既有字段、枚举 rawValue 和同步标识。绝不因切语言回写历史。
- 仅规划 zh-Hans、en、zh-Hant、ja。开发语言 zh-Hans。既有 1.9.1（3）归档与审核信息保持不动。商品、价格、默认年付、购买与恢复规则不变。
- 低刺激快速计时不要求评分。详细记录须强度 1–10、有效部位和时间。记录、补录、保存不引入付费或翻译弹窗。
- 示例公历 UTC+08，2026-06-01 至 06-30，4 次、3 天、用药 2 天、平均 5.5/10。免费、无权限、离线、只读、无文件和分享。个人导出保持高级版权益。
- 只用虚构数据与项目独立测试设备。构建并行度 2，测试单设备串行。仅保留本地改动供审阅，不提交或推送 Git，不发布网页、不上传、不操作线上后台。

## 文件地图与执行次序

仓库根为 `/Users/long/ios_workspace/MigraineNoteIOS`。下文 `App/` 表示 `migraine_note/migraine_note/`，`Tests/` 表示 `migraine_note/migraine_noteTests/`，`UI/` 表示 `migraine_note/migraine_noteUITests/`。工程为 `migraine_note/migraine_note.xcodeproj`。项目已有改动须原位保留，开始前记录 `git status --short` 与 `git diff --stat`。

| 顺序 | 可独立检查的交付 | 依赖 | 验收 |
| --- | --- | --- | --- |
| 1–2 | 症状身份和剂量修复，即使暂不增加语言也应成立 | 历史数据与离线复现 | A02、A03、A06 |
| 3–5 | Catalog、英语完整记录路径、日历和提醒 | 原值安全后接显示层 | A01、A03–A06、A14 |
| 6–8 | 示例、单语及可选双语 PDF、两种 CSV 模式 | 共享格式与独立数据源 | A07–A11 |
| 9–10 | 购买、权限、支持页、四语界面和审校 | 四语核心流程稳定 | A01、A11–A15 |
| 11 | 覆盖升级、放行或缩减范围、两个月复盘 | 全部前置证据 | A02、A13–A16 |

### 统一复测方式

先按[测试设备准备](../../国际化-2026-12-15/验收与发布.md#后续执行命令)创建项目独占设备，并在同一 zsh 会话保留 `QA`、`DEVICE`、`common`。先加失败用例，执行各任务末尾的同一命令取得失败，再修复并以新路径运行。新增类型尚未存在时首轮允许明确的缺失符号编译错误。失败若属于设备或测试配置，先处理环境。测试必须实际执行且未跳过。

```zsh
function runMigraineLocaleTests() {
  local resultDir
  resultDir="$(mktemp -d "$QA/tests-XXXXXXXX")" || return 1
  xcodebuild "${common[@]}" test "$@" -resultBundlePath "$resultDir/results.xcresult" || return 1
  xcrun xcresulttool get test-results summary --path "$resultDir/results.xcresult"
}
```

每项复测后检查 `git diff --check` 和本项新文件，向[验证记录](../../国际化-2026-12-15/验证记录.md)追加真实输出与遗留问题。以下 Swift 片段为实现接口或测试断言，放入对应目标，使用现有 `TestHelpers.swift` 或隔离的内存容器。测试类使用 `import XCTest` 与 `@testable import migraine_note`。未完成的语言仅进内部调试候选。

### Task 1 · 修复旧症状显示与回填

**文件**　改 `App/Models/Symptom.swift`、`App/ViewModels/RecordingViewModel.swift`、`App/Services/AnalyticsEngine.swift`。复核 `App/Models/Trigger.swift`、`App/Services/LabelManager.swift`、`App/Models/CustomLabelConfig.swift`。新增 `Tests/LegacyLabelRoundTripTests.swift`。

**接口**　`Symptom.name` 返回持久化原文。增加只读 `knownType: SymptomType?` 供有把握时分类。未知值不进入任何默认症状的统计或描述。已有非可选 `type` 调用点逐一转为可选识别，保留写入已知 rawValue 的路径。

- [x] 先加以下用例。当前第一条会把颈部僵硬显示为恶心。另设原值「恶心」的阳性对照和自定义「虚构项甲」。
```swift
func testUnknownSymptomKeepsStoredName() {
    let item = Symptom(type: .nausea, severity: 4)
    item.typeRawValue = "颈部僵硬"
    XCTAssertEqual(item.name, "颈部僵硬")
    XCTAssertEqual(item.severity, 4)
}
```
- [x] 按下列计算属性改造。`category` 无法判定时显示未分类或省略，不能默认 IHS。核对所有 `symptom.type`、`.name`、`.category` 读取方。原值已经丢失的记录禁止猜测迁移。
```swift
var knownType: SymptomType? { SymptomType(rawValue: typeRawValue) }
var name: String { typeRawValue }
```
- [x] `loadExistingAttack` 与 `saveRecording` 保留 `typeRawValue` 和 `specificType`。编辑无关字段时保留已有关系对象，不无条件删掉全部症状、诱因和用药再重建。对已有集合按原身份求差，仅删除明确移除的对象。同名无法辨别时保留原对象并禁止自动归并。
- [x] 用内存库设强度、备注、日期及关系 ID，改一个非症状字段，保存再查。断言原始记录 ID、症状 ID、严重度、日期、备注、诱因及药物日志关联均相同。确认隐藏和重命名自定义项仍可显示原文。
- [x] 运行 `runMigraineLocaleTests -only-testing:migraine_noteTests/LegacyLabelRoundTripTests -only-testing:migraine_noteTests/RecordingViewModelTests -only-testing:migraine_noteTests/AnalyticsEngineTests`。验收 A02、A03 的模型部分。

### Task 2 · 保留剂量输入、预填和显示精度

**文件**　新增 `App/Localization/DoseText.swift`、`Tests/DoseTextTests.swift`。改 `App/Views/Recording/MedicationPickerSheet.swift`、`App/Views/Recording/SimplifiedRecordingView.swift`、`App/Views/Settings/MedicationReminderView.swift`、`App/Views/HealthEvent/AddHealthEventView.swift`、`App/Services/MedicationReminderManager.swift`。排查 `App/Views/Medication/` 及 `App/Models/MedicationLog.swift` 的显示用途。

**接口**　`DoseText.string(_:locale:) -> String` 与 `DoseText.parse(_:locale:) -> Double?`。保留现有 Double 字段及单位原文。下例适用于非负有限、普通十进制药量。输入拒绝千位分隔、科学计数法、尾随字符与解析歧义，历史异常值原样提示复核，不能静默改值。

- [x] 写回归用例，验证 de_DE 下 1,25 为 1.25，en_US 下该字符串不能被解析成 125。
```swift
func testDoseRoundTrip() {
    for id in ["zh_CN", "en_US", "en_GB", "zh_TW", "zh_HK", "ja_JP", "de_DE"] {
        let locale = Locale(identifier: id)
        for dose in [0.5, 1.25, 0.125] {
            let text = DoseText.string(dose, locale: locale)
            XCTAssertEqual(DoseText.parse(text, locale: locale), dose)
        }
    }
    XCTAssertNil(DoseText.parse("1,25", locale: Locale(identifier: "en_US")))
}
```
- [x] 以严格解析代替直接 `Double(dosage)`，显示不设零位或一位小数上限。用原值往返校验格式化，在无法安全往返时保留原始显示并阻止误保存。
```swift
enum DoseText {
    static func string(_ dose: Double, locale: Locale) -> String {
        let raw = String(dose)
        let value = raw.hasSuffix(".0") ? String(raw.dropLast(2)) : raw
        return value.replacingOccurrences(of: ".", with: locale.decimalSeparator ?? ".")
    }

    static func parse(_ text: String, locale: Locale) -> Double? {
        let separator = locale.decimalSeparator ?? "."
        let parts = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: separator)
        guard (1...2).contains(parts.count),
              parts.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy { (48...57).contains($0) } }),
              let value = Double(parts.joined(separator: ".")), value.isFinite, value > 0
        else { return nil }
        return value
    }
}
```
- [ ] 同时改预填、点击标准剂量、列表、确认、详情和通知正文。保留原有可选空值规则。用 0.5、1.25 和 0.125 逐站核对保存后读回值。禁止改历史剂量或自行换算。
- [x] 运行 `runMigraineLocaleTests -only-testing:migraine_noteTests/DoseTextTests -only-testing:migraine_noteTests/MedicationLogTests -only-testing:migraine_noteTests/MedicationReminderTests`。A06 还需要真机通知取证。

### Task 3 · 创建四语资源和显式语言上下文

**文件**　新增 `App/Localizable.xcstrings`、`App/Localization/AppLanguage.swift`、`App/Localization/Copy.swift`、`Tests/LocalizationResourceTests.swift`。新增 `App/en.lproj/InfoPlist.strings`、`App/zh-Hant.lproj/InfoPlist.strings`、`App/ja.lproj/InfoPlist.strings`。核对 `App/zh-Hans.lproj/InfoPlist.strings`。改 `App/Info.plist`、`App/migraine_noteApp.swift`、`migraine_note/migraine_note.xcodeproj/project.pbxproj`。

**接口**　用户界面交给 iOS 选择语言。单独报告用 `AppLanguage` 指定准确的资源包。地区、时区和日历从调用方注入，不能使用币种决定翻译。

- [ ] 先用 `python3 -uB docs/国际化-2026-12-15/validate.py --refresh` 存档新清单。每个源单元记录文件、语境、键、可见性和译文或豁免原因，排除空键、调试、用户原文和机器标识。以 `rg -n 'Text\(|Label\(|accessibility|String\(format:|\.rawValue|\.displayName|\.title =|\.body =' migraine_note/migraine_note` 补查动态串。
- [x] 先验四个资源包，当前英语、繁中和日语会缺失。用真实 `Bundle.main` 而非预览包。
```swift
func testAllSampleBadgesArePackaged() throws {
    let expected = ["zh-Hans": "示例数据", "en": "Sample data",
                    "zh-Hant": "範例資料", "ja": "サンプルデータ"]
    for (code, title) in expected {
        let url = try XCTUnwrap(Bundle.main.url(forResource: code, withExtension: "lproj"))
        let bundle = try XCTUnwrap(Bundle(url: url))
        XCTAssertEqual(bundle.localizedString(forKey: "sample.badge", value: nil, table: nil), title)
    }
}
```
- [x] 保留开发语言，注册三种新增地区。把 [terms.tsv](../../国际化-2026-12-15/terms.tsv) 的 context 用作注释。Catalog 只收应用文案，`info.` 键剥去前缀后写入各语言的 InfoPlist.strings，并加显示名。保留技术包名。新语言声明、实际资源和放行名单同步，禁止同一表双重打包。
- [x] 去掉根视图强制 `zh_CN`。界面静态串使用 `Text("home.start")` 之类的可提取键。非 SwiftUI 和独立报告使用下列接口。测试逐键断言，不能用运行时回退掩盖漏译。
```swift
enum AppLanguage: String, CaseIterable {
    case simplified = "zh-Hans", english = "en", traditional = "zh-Hant", japanese = "ja"
    static var current: Self {
        Bundle.main.preferredLocalizations.compactMap(Self.init(rawValue:)).first ?? .simplified
    }
}
enum Copy {
    static func text(_ key: String, in language: AppLanguage) -> String {
        let url = Bundle.main.url(forResource: language.rawValue, withExtension: "lproj")
        let bundle = url.flatMap { Bundle(url: $0) } ?? .main
        return bundle.localizedString(forKey: key, value: nil, table: "Localizable")
    }
}
```
- [x] 运行 `runMigraineLocaleTests -only-testing:migraine_noteTests/LocalizationResourceTests`。核对复数 0、1、2、参数类型、语言切换和不匹配时的简中回退。检查最终包每种语言的三项权限、显示名与缺译清单。A01、A15。

### Task 4 · 让记录、历史检索、统计与辅助功能使用同一身份

**文件**　新增 `App/Localization/LabelDisplay.swift`、`Tests/LabelDisplayTests.swift`。改 `App/ViewModels/AttackListViewModel.swift`、`App/Views/MainTabView.swift`、`App/Views/Onboarding/OnboardingView.swift`、`App/Views/Home/TodayView.swift`、`App/Views/Recording/SimplifiedRecordingView.swift`、`App/Views/Recording/RecordingComfortToggle.swift`、`App/Views/AttackList/AttackListView.swift`、`App/Views/AttackList/AttackDetailView.swift`、`App/Views/Analytics/AnalyticsView.swift`、`App/Views/Profile/ProfileView.swift`、`App/Views/Settings/LabelManagement/LabelRow.swift`、`App/DesignSystem/Components/HeadMapView.swift`、`App/DesignSystem/Components/HorizontalPainSlider.swift`、`App/DesignSystem/Components/JournalComponents.swift`。

**接口**　译名由可信标准词条键产生。存储和选中保留原值，列表行用既有稳定 ID。在无足够来源证据时传 nil。检索在内存匹配原文、当前译名和已审定的别名。

- [x] 在 `LabelDisplayTests` 对 `LabelDisplay.name("颈部僵硬", verifiedKey: "symptom.neckStiffness", in: .english)` 断言 `"Neck stiffness"`，同文自定义项使用 nil 键应返回「颈部僵硬」。自定义药名及备注不参与自动翻译。
- [x] 从 `isDefault`、`category`、`subcategory` 和 `labelKey` 建白名单。旧记录只有原文时，要求明确唯一映射且无同名歧义。譬如 `symptom/western/neckStiffness` 映射到 `symptom.neckStiffness`。选择仍写入历史格式。补齐其余默认标签、诱因、先兆、干预、部位全名和短名。
```swift
enum LabelDisplay {
    static func name(_ original: String, verifiedKey: String?, in language: AppLanguage) -> String {
        guard let key = verifiedKey else { return original }
        let title = Copy.text(key, in: language)
        return title == key ? original : title
    }
}
```
- [x] 搜索同时查原文和展示结果，匹配药箱名称及独立药名。索引用 `folding(options: [.caseInsensitive, .widthInsensitive], locale: locale)` 处理大小写和宽度，仅对已审定的日文词条添加假名别名。禁止按译名分组或去重。
- [ ] 逐屏补齐首启、四标签、空态、快速计时、必填校验、补录、头图、时间轴、统计图例、经期、天气、药箱、健康事件、个人资料、设置、错误提示和语音。自填内容使用 `Text(verbatim:)`。长按钮自适应换行，强度保留可调节动作，图上左右以患者视角为准。前往 iOS 设置前先处理未保存草稿。
- [x] 运行 `runMigraineLocaleTests -only-testing:migraine_noteTests/LabelDisplayTests -only-testing:migraine_noteTests/AttackListViewModelTests -only-testing:migraine_noteUITests/QuickRecordUITests -only-testing:migraine_noteUITests/RecordingFlowUITests`。A03、A04、A14 的四语部分由任务 10 复核。

### Task 5 · 地区日期、星期和本地通知

**文件**　改 `App/Extensions/Date+Extensions.swift`、`App/ViewModels/CalendarViewModel.swift`、`App/Views/Calendar/CalendarView.swift`、`App/Services/CloudKitManager.swift`、`App/Services/MedicationReminderManager.swift`、`App/Views/Settings/MedicationReminderView.swift`。新增 `App/Localization/WeekLayout.swift`、`Tests/WeekLayoutTests.swift`，扩展 `Tests/MedicationReminderTests.swift`。

- [x] 断言 `WeekLayout.order(first: 2) == [2,3,4,5,6,7,1]`、`WeekLayout.offset(weekday: 2, first: 1) == 1`，周一起始时偏移为 0。将 [Probe.swift](../../国际化-2026-12-15/Probe.swift) 的两个夏令时边界迁入 `DateExtensionsTests`。
- [x] 日历表头和网格共用一个 Calendar。`first` 取 `calendar.firstWeekday`，按下列顺序索引 `shortStandaloneWeekdaySymbols[weekday - 1]`。提醒继续保存 1 表示周日、空集合为每天。
```swift
enum WeekLayout {
    static func order(first: Int) -> [Int] { (0..<7).map { (first - 1 + $0) % 7 + 1 } }
    static func offset(weekday: Int, first: Int) -> Int { (weekday - first + 7) % 7 }
}
```
- [x] 界面和同步日志展示使用 `Date.FormatStyle(date: .abbreviated, time: .shortened, locale: locale, calendar: calendar, timeZone: calendar.timeZone)`。持久化日期、文件协议及通知去重标识维持原规则。切换报告语言不得改变分日。禁用固定 86400 秒推算下一自然日。
- [ ] 用测试通知中心捕获请求。切语言后再次前台激活，限已授权、已启用且未来有效的提醒，以现有 `reminder.id.uuidString`、时段下标及原 weekday 组成同一请求标识，更新内容，不先异步批量删除。比较触发器、ID 集合、药名与剂量。停用、拒绝和历史提醒不重排。低库存与频次提醒只改新内容。
- [x] 运行 `runMigraineLocaleTests -only-testing:migraine_noteTests/WeekLayoutTests -only-testing:migraine_noteTests/CalendarViewModelTests -only-testing:migraine_noteTests/DateExtensionsTests -only-testing:migraine_noteTests/MedicationReminderTests`。A05、A06、A13。

### Task 6 · 独立报告语言与免费示例

**文件**　新增 `App/Localization/ReportLanguage.swift`、`Tests/ReportLanguageTests.swift`。改 `App/Views/Profile/SampleReportView.swift` 和 `App/Views/Profile/DataExportView.swift`。复用 `App/Models/SampleReport.swift` 和 `App/Models/ReportSummary.swift` 的数值。保留 `App/Views/Profile/PersonalDataExportView.swift` 的权益分流。

- [x] 断言 `ReportLanguage.chineseEnglish(traditional: true).sections(app: .japanese) == [.traditional, .english]`。验证关闭重开恢复跟随 App。四语切换前后用下列断言比较同一份快照。
```swift
let summary = SampleReport.followUp.summary
XCTAssertEqual(summary.attackCount, 4)
XCTAssertEqual(summary.attackDayCount, 3)
XCTAssertEqual(summary.medicationDayCount, 2)
XCTAssertEqual(summary.averagePainIntensity, 5.5)
```
- [x] 界面只用局部状态 `@State private var language = ReportLanguage.followApp`，按以下函数解析段落。双语限简中或繁中在前，英文在后。示例只重新渲染，不能依赖导出器、数据库、订阅、通知或分享组件。
```swift
enum ReportLanguage: Equatable {
    case followApp, single(AppLanguage), chineseEnglish(traditional: Bool)
    func sections(app: AppLanguage) -> [AppLanguage] {
        switch self {
        case .followApp: return [app]
        case .single(let language): return [language]
        case .chineseEnglish(let traditional): return [traditional ? .traditional : .simplified, .english]
        }
    }
}
```
- [x] 语言仅决定文案与格式。示例取 `sample.calendar` 的公历、时区，单独传显示 locale。每段保留示例标记、期间、定义与未评分口径。原 `formattedAveragePainIntensity` 的中文空态由显示层根据 `attackCount`、`ratedCount` 决定。读屏先听到标记。只在个人路径显示原文提示和分享。
- [x] 运行 `runMigraineLocaleTests -only-testing:migraine_noteTests/ReportLanguageTests -only-testing:migraine_noteTests/ReportSummaryTests -only-testing:migraine_noteUITests/ReportFlowUITests`。A07、A08 的离线真机另记。

### Task 7 · 个人 PDF 一次取数并支持长文本分页

**文件**　改 `App/Views/Profile/DataExportView.swift`、`App/Services/MedicalReportGenerator.swift`、`Tests/MedicalReportGeneratorTests.swift`、`Tests/ReportSummaryTests.swift`。新增 `App/Models/ReportSnapshot.swift`、`App/Services/ReportTableLayout.swift`。

- [x] 用全新个人测试库准备 3 种药、跨页长名、原文引号与中日混排、独立用药和仅计时。以 PDFKit 断言第三种药仍出现。图表是图片，需另看实际页面。
```swift
let pdf = try XCTUnwrap(PDFDocument(data: data))
XCTAssertGreaterThan(pdf.pageCount, 0)
let text = try XCTUnwrap(pdf.string)
XCTAssertTrue(text.contains("Fixture-C"))
XCTAssertTrue(text.contains("Days with attacks"))
```
- [x] 从 `PersonalReportSelection` 取一次有序个人记录，冻结原范围、时区、生成时间、`ReportSummary`、原文字段、图表数值、事件和档案。`ReportSnapshot` 只存 let 值类型，禁止持有活动 `@Model` 引用。先核对现有分析引擎按日期再查询的入口，生成期间不得再读库。保留旧 `generateReport(attacks:userProfile:dateRange:healthEvents:)` 入口作为单语适配器，新接口为 `generateReport(snapshot: ReportSnapshot, languages: [AppLanguage]) throws -> Data`。
- [x] 在同一 PDF 内按任务 6 的段落顺序渲染，每段从新页起，标明同一份记录、语言、区间与时区。翻译标题、表头、图例、数值说明、空态、页脚、元数据和医疗免责声明。保留既有授权字段范围，不翻译原文。单独检查评分 0 的展示和用药日脚注。
- [x] 从明细去掉无提示的 `prefix(2)`。测量与绘制使用相同字体、有效宽度和断行规则。每行高为最大单元高度加上下内边距。超出页脚前分页并重绘表头。单格超过整页时按 Core Text 可见字符范围分片，续页标明对应行，验证每轮消费字符数大于 0。
```swift
let bounds = (text as NSString).boundingRect(
    with: CGSize(width: width - 2 * padding, height: .greatestFiniteMagnitude),
    options: [.usesLineFragmentOrigin, .usesFontLeading],
    attributes: [.font: font], context: nil)
let height = ceil(bounds.height) + 2 * padding
```
- [x] 运行 `runMigraineLocaleTests -only-testing:migraine_noteTests/MedicalReportGeneratorTests -only-testing:migraine_noteTests/ReportSummaryTests`。比较四份单语及两份双语的数字、语言段数、原文顺序、剂量与末页。A09、A11 另附逐页、深浅色和打印证据。

### Task 8 · CSV 默认兼容，显式选择本地化

**文件**　改 `App/Utils/CSVExporter.swift`、`App/Views/Profile/DataExportView.swift`、`Tests/CSVExporterTests.swift`，新增 `Tests/CSVLocalizationTests.swift`。调用路径为 `exportCompleteHealthData`。

- [ ] 先固定虚构 UUID、时区、生成时间和档案，保存 1.9.1 完整 CSV 基准。包含事件、天气、空值、引号、逗号、换行和非整数剂量。按段核对，不只测试 `exportAttacks`。
- [x] 在现有完整导出函数参数末尾增加 `format: CSVFormat = .legacySimplifiedChinese`。保留默认简中多段结构、日期协议、字段顺序、BOM、数值精度与旧列名。仅显式选择本地化时替换段名、列名、说明和能确定来源的内置词。机器数值保持稳定，双语不加列。
```swift
enum CSVFormat: Equatable {
    case legacySimplifiedChinese
    case localized(AppLanguage)
}
```
- [x] 文件名区分格式和语言，不含个人姓名。格式、语言、范围、权益变化时使旧任务失效，异步完成时校验本次任务标识和有效权益后才显示系统分享。取消、失败及分享结束后清理本次临时 URL，不能误删用户已保存的文件。
- [x] 运行 `runMigraineLocaleTests -only-testing:migraine_noteTests/CSVExporterTests -only-testing:migraine_noteTests/CSVLocalizationTests -only-testing:migraine_noteTests/ReportSummaryTests`。用 `XCTAttachment` 留个人虚构文件，将基准与复测默认文件按 `old.csv` 和 `new.csv` 放在本次 QA 目录。固定时间与相同样本下执行下列比较。症状纠错用单独用例核对原值。
```zsh
python3 - "$QA/old.csv" "$QA/new.csv" <<'PY'
import csv, pathlib, sys
def read(name):
    path = pathlib.Path(name)
    assert path.read_bytes().startswith(b"\xef\xbb\xbf")
    with path.open(encoding="utf-8-sig", newline="") as stream:
        return list(csv.reader(stream, strict=True))
old, new = map(read, sys.argv[1:])
assert old and old == new
PY
```
- [x] 用同一解析方法对四语本地化文件逐段比较列数、记录 ID、含换行字段及剂量。验证空区间不分享，样例没有 CSV 入口。A10、A11。

### Task 9 · 方案、购买、恢复、权限和支持页面

**文件**　改 `App/Views/Premium/SubscriptionView.swift`、`App/Views/Premium/PremiumGateView.swift`、`App/Services/PremiumManager.swift`、`App/Views/Settings/SettingsView.swift`、`Tests/ReportStoreKitTests.swift`。核对 `App/Services/StoreKitManager.swift` 与 `Tests/ReportTest.storekit`。新增 `App/Localization/PurchaseCopy.swift`。网页拟在 `pages/en/`、`pages/zh-Hant/`、`pages/ja/` 各增加 `index.html`、`privacy-policy.html`、`support.html`、`terms-of-service.html`，保留 `pages/` 下对应简中入口。

- [x] 对三档各传入虚构价格占位串，断言含原串一次、周期正确和年付默认。测试 `PurchaseType.defaultPlan == .yearly`，以及月、年、买断后缀 `monthly`、`yearly_2`、`lifetime` 完全不变。模拟不返回年付、全部离线、购买取消、待批、拒绝、恢复、到期、撤销和买断。
- [x] 用下列接口生成购买按钮，参数只取 `product(for:)?.displayPrice`。价格为 nil 时展示加载或缺价，禁止买当前档并保留重试、其他档和退出。月年自动续订，终身一次支付。不可因变更语言重置等待或缓存权益。
```swift
enum PurchaseCopy {
    static func action(_ plan: PurchaseType, price: String, language: AppLanguage) -> String {
        let key: String
        switch plan {
        case .monthly: key = "premium.buyMonth"
        case .yearly: key = "premium.buyYear"
        case .lifetime: key = "premium.buyOnce"
        }
        return String(format: Copy.text(key, in: language),
                      locale: Locale(identifier: language.rawValue), price)
    }
}
```
- [x] 核对权限触发与说明逐项一致。Apple 健康只读经期，定位后向 Apple 查天气和地名，可选 iCloud 和主动分享范围都须可读。系统设置入口使用 `UIApplication.openSettingsURLString`。网页沿用 Apple 标准 EULA 和已核实的简中链接，语言页未部署前不在 App 写入失效 URL。
- [x] 运行 `runMigraineLocaleTests -only-testing:migraine_noteTests/ReportStoreKitTests -only-testing:migraine_noteUITests/ReportFlowUITests`。本地 StoreKit 六项在专用 iPhone 16 通过。真实沙盒、通知、实际权限框和网页仍需单独验收，不能把本地 StoreKit 模拟当作正式商品开售证据。

### Task 10 · 四语界面验收、母语审校与素材

**文件**　新增 `UI/InternationalizationUITests.swift`，复用 `UI/ReportFlowUITests.swift`、`UI/QuickRecordUITests.swift`、`UI/RecordingFlowUITests.swift`、`UI/ExperienceUITests.swift`。更新 [词表](../../国际化-2026-12-15/terms.tsv)、[商店字段](../../国际化-2026-12-15/store.tsv)和[签核说明](../../国际化-2026-12-15/商店与增长.md)。

- [x] 将现有写死简中的启动参数收进可注入的测试辅助方法，旧测试默认保持简中。对每个组合重新启动，先用实际标题断言切换成功，再按稳定标识操作。以下为免费离线示例入口检查，使用已有测试辅助滚动方法使元素可点。
```swift
for (language, region, tab, badge) in [
    ("zh-Hans", "zh_CN", "我的", "示例数据"), ("en", "en_US", "Profile", "Sample data"),
    ("zh-Hant", "zh_TW", "我的", "範例資料"), ("ja", "ja_JP", "マイページ", "サンプルデータ")
] {
    let app = XCUIApplication()
    app.launchArguments = ["-inMemoryTesting", "-hasCompletedOnboarding", "YES",
                           "-debug_premium_override", "NO", "-simulateStoreOffline",
                           "-AppleLanguages", "(\(language))", "-AppleLocale", region]
    app.launch()
    XCTAssertTrue(app.tabBars.buttons[tab].waitForExistence(timeout: 10))
    app.tabBars.buttons[tab].tap()
    let entry = app.descendants(matching: .any)["profile.sampleReport"]
    XCTAssertTrue(entry.waitForExistence(timeout: 5))
    entry.tap()
    let label = app.descendants(matching: .any)["sampleReport.badge"]
    XCTAssertTrue(label.waitForExistence(timeout: 5))
    XCTAssertTrue(label.label.contains(badge))
    XCTAssertFalse(app.buttons["personalExport.share"].exists)
    app.terminate()
}
```
- [ ] 用 `home.quickRecord`、`home.record`、`record.save` 检查计时、补录、必填校验及无 `subscription.purchase` 干扰。逐语加入空库、拒绝权限、已购直达、购买恢复、截止日及辅助大字号。对照 en_GB、zh_HK 与日语和历，分开记录系统网络断开和模拟缺价。
- [ ] 运行 `runMigraineLocaleTests -only-testing:migraine_noteUITests/InternationalizationUITests`。使用 `XCTAttachment(screenshot: app.screenshot())` 与 `.keepAlways` 保存取证。四语各录 iPhone、iPad 三屏基准图。真人用 VoiceOver 复述指标和计费规则，完成计时及保存。模拟器不能替代这一步。
- [ ] 对候选包中全部可见文案做语境审校，核对购买、医学措辞、隐私、截图及四语支持页。简中、英语、台湾和香港用语、日语分别记录通过人、构建和复测日期。A01、A04、A07、A11–A16。

### Task 11 · 覆盖升级、发布与复盘

**文件**　沿用 [旧版升级办法](../../优化实施-2026-12-14/覆盖升级验收.md)，结果写入[验证记录](../../国际化-2026-12-15/验证记录.md)、[验收矩阵](../../国际化-2026-12-15/验收与发布.md)和[复盘表](../../国际化-2026-12-15/商店与增长.md)。本地取证目录为 `DerivedData/InternationalizationQA/`。

- [x] 先执行 `xcodebuild "${common[@]}" build`、`runMigraineLocaleTests -only-testing:migraine_noteTests`、`runMigraineLocaleTests -only-testing:migraine_noteUITests`。核对每个 xcresult 用例数量、错误与跳过，按 A01 检查实际打包资源。再单独构建 Release。
- [ ] 在两台新建的项目设备，分别装核验过的 1.9（2）、1.9.1（3）Release 模拟器包。对照[覆盖步骤](../../国际化-2026-12-15/验收与发布.md#覆盖升级与回归)写入虚构记录、拍照、保存九表摘要。覆盖安装候选，离线切四语、冷启、编辑指定记录再比对。不能卸载、清库或使用内存参数验证持久化。
- [ ] 真机另测最低系统、打印、VoiceOver、购买恢复与两台隔离设备 iCloud 合并。按 A01–A16 核验。共享数据、剂量或权益问题阻断所有语言。单一语言未过审校则暂缓该语的包、报告、网页和商店声明。双语失败可单独撤下选项和文案后复测。
- [ ] 获得下一版独立发布授权后才处理商店和构建。核对区域、语言栏、商品组及单项、审核备注、真实截图和发布设置。发生重大问题按[发布和回退](../../国际化-2026-12-15/验收与发布.md#发布和回退)停止或提交更高版本修复，不能把已安装应用降级作为回退手段。
- [ ] 实际可见日、24 小时、72 小时、第 7 天和随后两个完整月分别回填。分开看月付生效、真实续订、流失、退款、期末状态及年付和买断。第二个完整月末仍至少 2 个有效付费月方案且观察到真实续订，才考虑增加报告能力。新增语言另看地区信号与审校可用性。

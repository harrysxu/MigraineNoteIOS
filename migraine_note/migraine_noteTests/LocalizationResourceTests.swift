import XCTest
@testable import migraine_note

final class LocalizationResourceTests: XCTestCase {
    func testDateFallbackKeepsRegionAndClockWithoutMixingLanguages() {
        for id in ["fr_FR", "en_FR", "en_US", "ja_JP@calendar=japanese"] {
            let original = Locale(identifier: id)
            let localized = AppLanguage.simplified.dateLocale(for: original)
            XCTAssertEqual(AppLanguage.matching(localized), .simplified)
            XCTAssertEqual(localized.region, original.region)
            XCTAssertEqual(localized.calendar.identifier, original.calendar.identifier)
            XCTAssertEqual(localized.firstDayOfWeek, original.firstDayOfWeek)
            XCTAssertEqual(localized.hourCycle, original.hourCycle)
            let label = Date.now.formatted(.dateTime.weekday(.wide).locale(localized))
            XCTAssertTrue(label.contains("星期"), label)
        }
        for lang in AppLanguage.allCases {
            XCTAssertEqual(lang.dateLocale(for: lang.locale), lang.locale)
        }
    }

    func testFourLanguagesContainLocalizedSampleAndSettingsCopy() throws {
        let expected: [AppLanguage: (badge: String, settings: String)] = [
            .simplified: ("示例数据", "App 语言"),
            .english: ("Sample data", "App language"),
            .traditional: ("範例資料", "App 語言"),
            .japanese: ("サンプルデータ", "アプリの言語")
        ]

        for language in AppLanguage.allCases {
            let localization = try XCTUnwrap(
                AppLanguage.bundle.url(forResource: language.rawValue, withExtension: "lproj"),
                "Missing \(language.rawValue).lproj in the application bundle"
            )
            let bundle = try XCTUnwrap(Bundle(url: localization))
            XCTAssertEqual(language.text("sample.badge", table: "Localizable"), expected[language]?.badge)
            XCTAssertEqual(language.text("settings.language", table: "Localizable"), expected[language]?.settings)
            XCTAssertFalse(
                bundle.localizedString(forKey: "NSHealthShareUsageDescription", value: nil, table: "InfoPlist").isEmpty,
                "Missing localized HealthKit disclosure for \(language.rawValue)"
            )
        }
    }

    func testCoreNavigationAndRecordingKeysExistInEveryLanguage() throws {
        let keys = [
            "nav.home", "nav.entries", "nav.insights", "nav.profile", "home.start", "home.stop",
            "home.log", "home.complete", "record.comfort", "record.save", "record.required",
            "record.score", "record.location", "headmap.orientationHint", "common.done"
        ]

        for language in AppLanguage.allCases {
            let url = try XCTUnwrap(AppLanguage.bundle.url(forResource: language.rawValue, withExtension: "lproj"))
            let bundle = try XCTUnwrap(Bundle(url: url))
            for key in keys {
                let value = bundle.localizedString(forKey: key, value: nil, table: "Localizable")
                XCTAssertFalse(value.isEmpty, "Empty \(key) translation in \(language.rawValue)")
                XCTAssertNotEqual(value, key, "Missing \(key) translation in \(language.rawValue)")
            }
        }
    }

    func testAppLanguageHasStableLanguageNamesAndRegionalFormats() {
        XCTAssertEqual(AppLanguage.simplified.menuName, "简体中文")
        XCTAssertEqual(AppLanguage.english.locale.identifier, "en_US")
        XCTAssertEqual(AppLanguage.traditional.locale.identifier, "zh_TW")
        XCTAssertEqual(AppLanguage.japanese.locale.identifier, "ja_JP")
        XCTAssertEqual(AppLanguage.matching(Locale(identifier: "zh_HK")), .traditional)
        XCTAssertEqual(AppLanguage.matching(Locale(identifier: "zh_CN")), .simplified)
        XCTAssertEqual(AppLanguage.matching(Locale(identifier: "en_GB")), .english)
    }

    func testPainLocationTranslationsPreserveStableStoredIdentity() {
        XCTAssertEqual(PainLocation.leftTemple.rawValue, "left_temple")
        XCTAssertEqual(PainLocation.leftTemple.localizedName(in: .english), "Left temple")
        XCTAssertEqual(PainLocation.rightOrbit.localizedName(in: .japanese), "右目の奥")
        XCTAssertEqual(PainLocation.leftTemple.localizedShortName(in: .traditional), "左側頭部")
        XCTAssertEqual(HeadViewDirection.left.localizedName(in: .japanese), "左側")
        XCTAssertEqual(HeadViewDirection.right.localizedName(in: .english), "Right")
    }

    func testActualCompiledResourcesHaveTheSameCompleteKeySets() throws {
        var reference = [String: Set<String>]()
        for language in AppLanguage.allCases {
            let folder = try XCTUnwrap(AppLanguage.bundle.url(forResource: language.rawValue, withExtension: "lproj"))
            for table in ["Localizable", "Export", "InfoPlist"] {
                let data = try Data(contentsOf: folder.appendingPathComponent(table + ".strings"))
                let values = try PropertyListDecoder().decode([String: String].self, from: data)
                let keys = Set(values.keys)
                if let expected = reference[table] { XCTAssertEqual(keys, expected) }
                reference[table] = keys
                if table == "Localizable" { XCTAssertGreaterThan(keys.count, 350) }
                if table == "InfoPlist" {
                    XCTAssertTrue(Set(["CFBundleDisplayName", "NSLocationWhenInUseUsageDescription",
                                       "NSHealthShareUsageDescription", "NSHealthUpdateUsageDescription"]).isSubset(of: keys))
                }
                for (key, value) in values where !key.isEmpty {
                    XCTAssertFalse(value.isEmpty, "\(language) \(table) \(key)")
                    XCTAssertNotEqual(key, value, "\(language) \(table) \(key)")
                }
            }
        }
    }

    func testEnglishCountsAndExplicitScript() {
        XCTAssertEqual(AppLanguage.matching(Locale(identifier: "zh-Hans-HK")), .simplified)
        XCTAssertEqual(AppLanguage.matching(Locale(identifier: "zh-Hant-CN")), .traditional)
        XCTAssertNil(AppLanguage.matching(Locale(identifier: "fr_FR")))
        XCTAssertEqual(Copy.counted("unit.days", 1, in: .english), "day")
        XCTAssertEqual(Copy.counted("unit.days", 0, in: .english), "days")
        XCTAssertEqual(Copy.counted("unit.minutes", 1, in: .english), "1 minute")
        XCTAssertEqual(Copy.counted("unit.minutes", 2, in: .english), "2 minutes")
        XCTAssertEqual(Copy.counted("headmap.selectedCount", 1, in: .english), "1 location selected")
    }

    func testPlanPriceAppearsOnceAndIdentifiersStayStable() {
        XCTAssertEqual(PurchaseType.defaultPlan, .yearly)
        for (plan, suffix) in [(PurchaseType.monthly, "monthly"), (.yearly, "yearly_2"), (.lifetime, "lifetime")] {
            XCTAssertEqual(plan.productId, "com.xxl.migraine_note.pro." + suffix)
            for language in AppLanguage.allCases {
                let price = "TEST 12,34"
                let title = plan.purchaseTitle(displayPrice: price, in: language)
                XCTAssertEqual(title.components(separatedBy: price).count, 2)
            }
        }
    }
}

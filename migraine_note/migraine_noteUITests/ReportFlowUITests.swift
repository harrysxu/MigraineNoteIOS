import XCTest

@MainActor
final class ReportFlowUITests: XCTestCase {
    private let app = XCUIApplication()

    private func launch(
        premium: Bool,
        textSize: UIContentSizeCategory? = nil,
        storeOffline: Bool = false,
        language: String = "zh-Hans",
        region: String = "zh_CN"
    ) {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments = [
            "-hasCompletedOnboarding", "YES", "-inMemoryTesting",
            "-debug_premium_override", premium ? "YES" : "NO",
            "-AppleLanguages", "(\(language))",
            "-AppleLocale", region
        ]
        if storeOffline { app.launchArguments.append("-simulateStoreOffline") }
        if let textSize {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", textSize.rawValue]
        }
        app.launch()
        let profileTab = language == "en" ? "Profile" : language == "zh-Hant" ? "我的" : language == "ja" ? "マイページ" : "我的"
        XCTAssertTrue(tab(profileTab).waitForExistence(timeout: 10))
    }

    // iPad's floating tabs are exposed outside the iPhone TabBar hierarchy.
    private func tab(_ label: String) -> XCUIElement {
        if UIDevice.current.userInterfaceIdiom == .pad {
            return app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
        }
        return app.tabBars.buttons[label]
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func show(_ target: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        for _ in 0..<12 {
            if target.exists {
                let center = target.frame.midY
                let bottomInset: CGFloat = app.tabBars.firstMatch.exists ? 110 : 44
                if target.isHittable && center > 95 && center < app.frame.height - bottomInset { return }
                if center < 95 {
                    app.swipeDown(velocity: .slow)
                    continue
                }
            }
            app.swipeUp(velocity: .slow)
        }
        XCTFail("未找到可交互控件 \(target)", file: file, line: line)
    }

    private func tap(_ identifier: String) {
        let target = element(identifier)
        if identifier != "subscription.close" { show(target) }
        target.tap()
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func openSample() {
        tab("我的").tap()
        let entry = element("profile.sampleReport")
        show(entry)
        capture("report-entry")
        entry.tap()
        XCTAssertTrue(element("sampleReport.badge").waitForExistence(timeout: 5))
        XCTAssertEqual(element("sampleReport.badge").label, "示例数据")
        let period = element("sampleReport.period").label
        XCTAssertTrue(period.contains("2026年6月1日") && period.contains("2026年6月30日"))
        XCTAssertEqual(element("sampleReport.attackDays").value as? String, "3")
        XCTAssertEqual(element("sampleReport.attacks").value as? String, "4")
        XCTAssertEqual(element("sampleReport.medicationDays").value as? String, "2")
        XCTAssertEqual(element("sampleReport.intensity").value as? String, "5.5/10")
        XCTAssertFalse(element("personalExport.share").exists)
        XCTAssertFalse(element("subscription.purchase").exists)
        XCTAssertFalse(element("personalExport.viewPlans").exists)
        XCTAssertFalse(app.alerts.firstMatch.exists)
    }

    func testFreeSampleThenPlanSelectionAndClose() throws {
        launch(premium: false)
        openSample()
        try app.performAccessibilityAudit(for: [.sufficientElementDescription, .textClipped, .trait])
        capture("sample")
        app.swipeUp()
        XCTAssertTrue(element("sampleReport.badge").isHittable)
        app.navigationBars.buttons.firstMatch.tap()
        tap("profile.personalExport")
        XCTAssertTrue(element("personalExport.viewPlans").waitForExistence(timeout: 5))
        XCTAssertFalse(element("personalExport.share").exists)
        capture("export-gate")
        tap("personalExport.viewPlans")
        XCTAssertTrue(element("subscription.yearly").waitForExistence(timeout: 5))
        XCTAssertTrue(element("subscription.yearly").isSelected)
        XCTAssertTrue(element("subscription.restore").exists)
        XCTAssertTrue((element("subscription.monthly").value as? String)?.contains("每月自动续订") == true)
        XCTAssertTrue((element("subscription.yearly").value as? String)?.contains("每年自动续订") == true)
        XCTAssertTrue((element("subscription.lifetime").value as? String)?.contains("一次付费") == true)
        capture("plans")
        tap("subscription.monthly")
        XCTAssertTrue(element("subscription.monthly").isSelected)
        tap("subscription.lifetime")
        XCTAssertTrue(element("subscription.lifetime").isSelected)
        tap("subscription.close")
        XCTAssertTrue(element("personalExport.viewPlans").waitForExistence(timeout: 5))
    }

    func testSampleReportLanguageCanChangeWithoutChangingStatistics() throws {
        launch(premium: false)
        openSample()

        let languagePicker = element("sampleReport.language")
        let languages: [(menu: String, badge: String, firstDate: String, lastDate: String)] = [
            ("English", "Sample data", "June 1, 2026", "June 30, 2026"),
            ("繁體中文", "範例資料", "2026年6月1日", "2026年6月30日"),
            ("日本語", "サンプルデータ", "2026年6月1日", "2026年6月30日")
        ]

        for (index, language) in languages.enumerated() {
            show(languagePicker)
            languagePicker.tap()
            let option = app.buttons[language.menu]
            XCTAssertTrue(option.waitForExistence(timeout: 5))
            option.tap()

            XCTAssertEqual(languagePicker.value as? String, language.menu)
            XCTAssertEqual(element("sampleReport.badge").label, language.badge)
            XCTAssertTrue(element("sampleReport.period").label.contains(language.firstDate))
            XCTAssertTrue(element("sampleReport.period").label.contains(language.lastDate))
            XCTAssertEqual(element("sampleReport.attackDays").value as? String, "3")
            XCTAssertEqual(element("sampleReport.attacks").value as? String, "4")
            XCTAssertEqual(element("sampleReport.medicationDays").value as? String, "2")
            XCTAssertEqual(element("sampleReport.intensity").value as? String, "5.5/10")
            XCTAssertFalse(element("personalExport.share").exists)
            XCTAssertFalse(element("subscription.purchase").exists)
            if index == 0 { capture("sample-english") }
        }
    }

    func testBilingualSampleKeepsMetricsAndResetsWhenClosed() {
        launch(premium: false)
        openSample()
        for option in ["简体中文 + English", "繁體中文 + English"] {
            tap("sampleReport.language")
            let button = app.buttons[option]
            XCTAssertTrue(button.waitForExistence(timeout: 5))
            button.tap()
            let period = element("sampleReport.second.period")
            XCTAssertTrue(period.waitForExistence(timeout: 5))
            XCTAssertTrue(period.label.contains("June 30, 2026"))
            for metric in ["attacks", "attackDays", "medicationDays", "intensity"] {
                XCTAssertEqual(element("sampleReport.second." + metric).value as? String,
                               element("sampleReport." + metric).value as? String)
            }
            XCTAssertFalse(element("personalExport.share").exists)
            show(period)
            XCTAssertTrue(element("sampleReport.badge").isHittable)
            capture("sample-bilingual")
        }
        app.navigationBars.buttons.firstMatch.tap()
        openSample()
        XCTAssertFalse(element("sampleReport.second.period").exists)
    }

    func testEnglishAppPreferenceLoadsLanguageSettingsResources() {
        launch(premium: false, language: "en", region: "en_GB")
        XCTAssertTrue(tab("Home").waitForExistence(timeout: 10))
        tab("Profile").tap()

        let languageSettings = element("profile.languageSettings")
        show(languageSettings)
        languageSettings.tap()

        XCTAssertTrue(app.navigationBars["App language"].waitForExistence(timeout: 5))
        XCTAssertTrue(element("languageSettings.openSystemSettings").exists)
        let languageInfo = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS %@", "per-app language selected")
        ).firstMatch
        XCTAssertTrue(languageInfo.exists)

        tab("Home").tap()
        let startTimer = app.buttons["Start timer"]
        XCTAssertTrue(startTimer.waitForExistence(timeout: 5))
        XCTAssertFalse(element("subscription.purchase").exists)
        capture("home-english-quick-record")
        startTimer.tap()
        let stopTimer = app.buttons["Stop timer"]
        XCTAssertTrue(stopTimer.waitForExistence(timeout: 5))
        XCTAssertFalse(element("subscription.purchase").exists)
        stopTimer.tap()
        XCTAssertTrue(startTimer.waitForExistence(timeout: 5))

        let recordButton = element("home.record")
        XCTAssertTrue(recordButton.label.contains("Log a headache"))
        recordButton.tap()
        XCTAssertTrue(app.navigationBars["Log a headache"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["record.comfort"].label.contains("Low-stimulation mode"))
        XCTAssertTrue(app.buttons["Forehead"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Left temple"].exists)
        app.buttons["record.intensity.6"].tap()
        app.buttons["record.location.forehead"].tap()
        XCTAssertTrue(app.buttons["record.save"].isEnabled)
        capture("record-english-before-save")
        app.buttons["record.save"].tap()
        XCTAssertTrue(element("home.record").waitForExistence(timeout: 5))
        XCTAssertFalse(element("subscription.purchase").exists)
    }

    func testOfflinePricesCanRetryAndCloseThenReadFreeSample() {
        launch(premium: false, storeOffline: true)
        tab("我的").tap()
        tap("profile.personalExport")
        tap("personalExport.viewPlans")
        let retry = element("subscription.retry")
        XCTAssertTrue(retry.waitForExistence(timeout: 5))
        XCTAssertTrue(element("subscription.error").exists)
        XCTAssertFalse(element("subscription.purchase").isEnabled)
        for plan in ["monthly", "yearly", "lifetime"] {
            let option = element("subscription." + plan)
            XCTAssertTrue((option.value as? String)?.contains("暂无价格") == true)
            show(option)
            option.tap()
            XCTAssertTrue(option.isSelected)
            XCTAssertFalse(element("subscription.purchase").isEnabled)
        }
        tap("subscription.retry")
        XCTAssertTrue(element("subscription.error").waitForExistence(timeout: 5))
        XCTAssertFalse(element("subscription.purchase").isEnabled)
        XCTAssertTrue(element("subscription.restore").isEnabled)
        capture("plans-offline")
        tap("subscription.close")
        XCTAssertTrue(element("personalExport.viewPlans").waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        openSample()
    }

    // The fixed sample badge is part of the viewport. An element can be hittable
    // even when its title is hidden underneath the badge at AX5.
    private func showFully(_ row: XCUIElement, below header: XCUIElement,
                           file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(row.waitForExistence(timeout: 5), file: file, line: line)
        let top = header.frame.maxY
        let bottom = app.frame.maxY - 20
        for _ in 0..<10 {
            let frame = row.frame
            if frame.minY >= top && frame.maxY <= bottom && row.isHittable {
                return
            }
            // Keep the drag between the language menu and the system scroll indicator.
            let margin = app.coordinate(withNormalizedOffset: CGVector(dx: 0.965, dy: 0.6))
            let step = (bottom - top) * 0.35
            let dy = min(step, max(-step, (top + bottom) / 2 - frame.midY))
            margin.press(forDuration: 0.05, thenDragTo: margin.withOffset(CGVector(dx: 0, dy: dy)),
                         withVelocity: .slow, thenHoldForDuration: 0.2)
        }
        XCTFail("Row not fully visible: \(row)", file: file, line: line)
    }

    func testMaximumTextFreeSampleAndPlanControls() {
        launch(premium: false, textSize: .accessibilityExtraExtraExtraLarge,
               storeOffline: true, language: "en", region: "en_US")
        tab("Profile").tap()
        tap("profile.sampleReport")
        let badge = element("sampleReport.badge")
        XCTAssertTrue(badge.waitForExistence(timeout: 5))
        XCTAssertEqual(badge.label, "Sample data")
        capture("A14-max-en-sample")
        let period = element("sampleReport.period")
        showFully(period, below: badge)
        XCTAssertTrue(badge.isHittable)
        XCTAssertTrue(period.label.contains("June 1, 2026"))
        XCTAssertTrue(period.label.contains("June 30, 2026"))
        capture("A14-max-en-period")
        for (metric, value) in [("attackDays", "3"), ("attacks", "4"), ("intensity", "5.5/10"), ("medicationDays", "2")] {
            let row = element("sampleReport." + metric)
            showFully(row, below: badge)
            XCTAssertTrue(badge.isHittable)
            XCTAssertEqual(row.value as? String, value)
            capture("A14-max-en-" + metric)
        }
        XCTAssertFalse(element("personalExport.share").exists)
        XCTAssertFalse(element("subscription.purchase").exists)
        app.navigationBars.buttons.firstMatch.tap()

        tap("profile.personalExport")
        let plans = element("personalExport.viewPlans")
        XCTAssertTrue(plans.waitForExistence(timeout: 5))
        app.swipeUp(velocity: .fast)
        showFully(plans, below: app.navigationBars.firstMatch)
        XCTAssertFalse(element("personalExport.share").exists)
        capture("A14-max-en-export")
        plans.tap()
        let annual = element("subscription.yearly")
        XCTAssertTrue(annual.waitForExistence(timeout: 6))
        let close = element("subscription.close")
        showFully(annual, below: close)
        XCTAssertTrue(annual.isSelected)
        XCTAssertFalse(element("subscription.purchase").isEnabled)
        capture("A14-max-en-plans")
        let restore = element("subscription.restore")
        showFully(restore, below: close)
        XCTAssertTrue(restore.isEnabled)
        capture("A14-max-en-restore")
        tap("subscription.close")
        XCTAssertTrue(plans.waitForExistence(timeout: 5))
    }

    func testMaximumTextBillingAndPolicyLinks() {
        launch(premium: false, textSize: .accessibilityExtraExtraExtraLarge,
               storeOffline: true, language: "en", region: "en_US")
        tab("Profile").tap()
        tap("profile.personalExport")
        tap("personalExport.viewPlans")
        let close = element("subscription.close")
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        let billing = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "renew automatically")).firstMatch
        let cancellation = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "at least 24 hours")).firstMatch
        XCTAssertTrue(billing.label.contains("one-time purchase"))
        XCTAssertTrue(cancellation.label.contains("Settings"))

        // Inspect both destinations without opening external pages.
        let terms = app.links["Terms of Use"]
        let privacy = app.links["Privacy policy"]
        show(terms)
        showFully(terms, below: close)
        showFully(privacy, below: close)
        XCTAssertLessThanOrEqual(terms.frame.maxY, privacy.frame.minY)
        XCTAssertTrue(terms.isHittable && privacy.isHittable)
        capture("A14-max-en-legal")
        tap("subscription.close")
        XCTAssertTrue(element("personalExport.viewPlans").waitForExistence(timeout: 5))
    }

    func testLargeSampleLeavesPremiumHistoryEmpty() {
        launch(premium: true, textSize: .accessibilityExtraLarge)
        openSample()
        capture("sample-large")
        app.navigationBars.buttons.firstMatch.tap()
        tap("profile.personalExport")
        XCTAssertTrue(element("personalExport.share").waitForExistence(timeout: 5))
        XCTAssertFalse(element("personalExport.share").isEnabled)
        XCTAssertFalse(element("sampleReport.badge").exists)
        XCTAssertTrue(app.staticTexts["所选时间范围内无记录数据"].exists)
    }

    private func fillRecord(editing: Bool) {
        let save = element("record.save")
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertFalse(save.isEnabled)
        let comfort = element("record.comfort")
        XCTAssertEqual(comfort.label, "低刺激模式")
        if comfort.value as? String == "已开启" {
            tap("record.comfort")
            XCTAssertEqual(comfort.value as? String, "已关闭")
        }
        tap("record.comfort")
        XCTAssertEqual(comfort.value as? String, "已开启")
        XCTAssertFalse(element("subscription.purchase").exists)
        capture(editing ? "comfort-large" : "comfort")
        tap("record.intensity.6")
        XCTAssertTrue(element("record.intensity.6").isSelected)
        XCTAssertEqual(element("record.intensity").label, "疼痛强度")
        XCTAssertTrue((element("record.intensity").value as? String)?.contains("6") == true)
        XCTAssertFalse(save.isEnabled)
        tap("record.location.forehead")
        XCTAssertTrue(element("record.location.forehead").isSelected)
        XCTAssertEqual(element("record.location.forehead").label, "前额")
        XCTAssertTrue(save.isEnabled)
        XCTAssertEqual(save.label, editing ? "保存修改" : "保存记录")
        capture(editing ? "record-large" : "record")
        save.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: 5))
        XCTAssertFalse(element("subscription.purchase").exists)
    }

    func testQuickStartAndLargeComfortEditThenQuickEnd() {
        launch(premium: false, textSize: .accessibilityExtraLarge)
        tap("home.quickRecord")
        XCTAssertTrue(app.buttons["快速结束"].waitForExistence(timeout: 5))
        tap("home.record")
        fillRecord(editing: true)
        tap("home.quickRecord")
        XCTAssertTrue(app.buttons["快速开始"].waitForExistence(timeout: 5))
        XCTAssertFalse(element("subscription.purchase").exists)
    }

    func testNewComfortRecordThenExportOnlyPersonalData() {
        launch(premium: true)
        tap("home.record")
        fillRecord(editing: false)
        openSample()
        app.navigationBars.buttons.firstMatch.tap()
        tap("profile.personalExport")
        let share = element("personalExport.share")
        XCTAssertTrue(share.waitForExistence(timeout: 5))
        XCTAssertTrue(share.isEnabled)
        XCTAssertFalse(element("sampleReport.badge").exists)
        XCTAssertEqual(element("发作次数").value as? String, "1次")
        XCTAssertEqual(element("平均强度").value as? String, "6.0/10")
        tap("personalExport.range")
        app.buttons["近1个月"].tap()
        XCTAssertEqual(element("personalExport.range").value as? String, "近1个月")
        XCTAssertTrue(share.isEnabled)
        capture("personal-export")
        for format in ["CSV", "PDF"] {
            let option = app.segmentedControls.buttons[format]
            show(option)
            option.tap()
            show(share)
            if format == "PDF" { capture("personal-pdf") }
            share.tap()
            let sheet = app.otherElements["ActivityListView"]
            XCTAssertTrue(sheet.waitForExistence(timeout: 7))
            let close = app.buttons["header.closeButton"]
            XCTAssertTrue(close.waitForExistence(timeout: 5))
            if format == "PDF" {
                let pdfHeader = app.descendants(matching: .any)
                    .matching(NSPredicate(format: "identifier == %@ AND label BEGINSWITH %@", "LP.CaptionBar.TopCaption", "headache_butler_data_export_")).firstMatch
                let pdfType = app.descendants(matching: .any)
                    .matching(NSPredicate(format: "identifier == %@ AND label BEGINSWITH %@", "LP.CaptionBar.BottomCaption", "PDF")).firstMatch
                XCTAssertTrue(pdfHeader.waitForExistence(timeout: 5))
                XCTAssertTrue(pdfType.waitForExistence(timeout: 5))
            } else {
                let csvFilename = app.descendants(matching: .any)
                    .matching(NSPredicate(format: "identifier == %@ AND label BEGINSWITH %@", "LP.CaptionBar.BottomCaption", "headache_butler_health_data_")).firstMatch
                XCTAssertTrue(csvFilename.waitForExistence(timeout: 5))
                XCTAssertTrue(csvFilename.label.localizedCaseInsensitiveContains(".csv"))
            }
            capture("share-\(format)")
            close.tap()
            XCTAssertTrue(sheet.waitForNonExistence(timeout: 5))
        }
    }

    func testPremiumCanShareLocalizedFilesInEnglishWithoutChangingInterfaceLanguage() {
        launch(premium: true, language: "en", region: "en_GB")
        tap("home.record")
        XCTAssertTrue(app.buttons["record.intensity.7"].waitForExistence(timeout: 5))
        app.buttons["record.intensity.7"].tap()
        app.buttons["record.location.forehead"].tap()
        XCTAssertTrue(app.buttons["record.save"].isEnabled)
        app.buttons["record.save"].tap()
        XCTAssertTrue(app.buttons["record.save"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(element("home.record").waitForExistence(timeout: 5))
        tab("Profile").tap()
        tap("profile.personalExport")
        let share = element("personalExport.share")
        XCTAssertTrue(share.waitForExistence(timeout: 5))
        XCTAssertFalse(element("subscription.purchase").exists)
        XCTAssertEqual(element("personalExport.csvLanguage").value as? String, "Legacy format (Simplified Chinese)")
        XCTAssertEqual(element("Health events").value as? String, "0")
        for (format, selector, choice, filename) in [
            ("CSV", "personalExport.csvLanguage", "English", "headache_butler_health_data_en_"),
            ("PDF", "personalExport.pdfLanguage", "繁體中文 + English", "headache_butler_data_export_zh-Hant_en_")
        ] {
            let option = app.segmentedControls.buttons[format]
            show(option)
            option.tap()
            tap(selector)
            let language = app.buttons[choice]
            XCTAssertTrue(language.waitForExistence(timeout: 5))
            language.tap()
            XCTAssertEqual(element(selector).label, format == "CSV" ? "CSV format" : "Report language")
            XCTAssertEqual(element(selector).value as? String, choice)
            capture("language-en-" + format)
            show(share)
            XCTAssertTrue(share.isEnabled)
            capture("personal-en-" + format)
            share.tap()
            let sheet = app.otherElements["ActivityListView"]
            XCTAssertTrue(sheet.waitForExistence(timeout: 8))
            let file = app.descendants(matching: .any)
                .matching(NSPredicate(format: "label BEGINSWITH %@", filename)).firstMatch
            XCTAssertTrue(file.waitForExistence(timeout: 5))
            app.buttons["header.closeButton"].tap()
            XCTAssertTrue(sheet.waitForNonExistence(timeout: 5))
            XCTAssertFalse(element("sampleReport.badge").exists)
        }
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(tab("Profile").waitForExistence(timeout: 5))
    }

    func testFourLanguagesOfflineEntryTimerAndPlans() throws {
        let scenarios = [
            ("zh-Hans", "zh_CN", "我的", "首页", "快速开始", "快速结束", "示例数据", "暂无价格"),
            ("en", "en_US", "Profile", "Home", "Start timer", "Stop timer", "Sample data", "Price unavailable"),
            ("zh-Hant", "zh_HK", "我的", "首頁", "開始計時", "結束計時", "範例資料", "暫無價格"),
            ("ja", "ja_JP", "マイページ", "ホーム", "計測を開始", "計測を終了", "サンプルデータ", "価格を取得できません")
        ]
        for (language, region, profile, home, start, stop, badge, missingPrice) in scenarios {
            launch(premium: false, storeOffline: true, language: language, region: region)
            XCTAssertTrue(tab(home).exists)
            XCTAssertTrue(app.buttons[start].waitForExistence(timeout: 5))
            capture("i18n-\(language)-home")
            tab(profile).tap()
            tap("profile.sampleReport")
            XCTAssertTrue(element("sampleReport.badge").waitForExistence(timeout: 5))
            XCTAssertEqual(element("sampleReport.badge").label, badge)
            for (metric, expected) in [("attacks", "4"), ("attackDays", "3"), ("medicationDays", "2"), ("intensity", "5.5/10")] {
                XCTAssertEqual(element("sampleReport." + metric).value as? String, expected)
            }
            XCTAssertFalse(element("personalExport.share").exists)
            XCTAssertFalse(element("subscription.purchase").exists)
            XCTAssertFalse(app.alerts.firstMatch.exists)
            capture("i18n-\(language)-sample")
            app.navigationBars.buttons.firstMatch.tap()
            tap("profile.personalExport")
            tap("personalExport.viewPlans")
            XCTAssertTrue(element("subscription.retry").waitForExistence(timeout: 5))
            XCTAssertTrue(element("subscription.yearly").isSelected)
            XCTAssertTrue((element("subscription.yearly").value as? String)?.contains(missingPrice) == true)
            XCTAssertFalse(element("subscription.purchase").isEnabled)
            XCTAssertTrue(element("subscription.restore").isEnabled)
            capture("i18n-\(language)-plans")
            tap("subscription.close")
            XCTAssertTrue(element("personalExport.viewPlans").waitForExistence(timeout: 5))
            app.navigationBars.buttons.firstMatch.tap()
            tab(home).tap()
            app.buttons[start].tap()
            XCTAssertTrue(app.buttons[stop].waitForExistence(timeout: 5))
            XCTAssertFalse(element("subscription.purchase").exists)
            app.buttons[stop].tap()
            XCTAssertTrue(app.buttons[start].waitForExistence(timeout: 5))
            element("home.record").tap()
            XCTAssertTrue(app.buttons["record.intensity.7"].waitForExistence(timeout: 5))
            XCTAssertFalse(app.buttons["record.save"].isEnabled)
            app.buttons["record.intensity.7"].tap()
            XCTAssertFalse(app.buttons["record.save"].isEnabled)
            app.buttons["record.location.forehead"].tap()
            XCTAssertTrue(app.buttons["record.save"].isEnabled)
            XCTAssertTrue(app.buttons["record.location.forehead"].isSelected)
            capture("i18n-\(language)-record")
            app.buttons["record.save"].tap()
            XCTAssertTrue(element("home.record").waitForExistence(timeout: 5))
            XCTAssertFalse(element("subscription.purchase").exists)
            app.terminate()
        }
    }
}

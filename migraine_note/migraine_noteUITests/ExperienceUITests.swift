import XCTest

@MainActor
final class ExperienceUITests: XCTestCase {
    let app = XCUIApplication()

    private func launch(premium: Bool, onboarding: Bool = false, large: Bool = false) {
        continueAfterFailure = false
        app.launchArguments = [
            "-inMemoryTesting",
            "-debug_premium_override", premium ? "YES" : "NO",
            "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"
        ]
        app.launchArguments += onboarding ? ["-testFirstVisit"] : ["-hasCompletedOnboarding", "YES"]
        if large {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]
        }
        app.launch()
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func tab(_ title: String) {
        let target = app.tabBars.buttons[title]
        XCTAssertTrue(target.waitForExistence(timeout: 5))
        target.tap()
        XCTAssertTrue(target.isSelected)
    }

    private func button(_ id: String) {
        let target = app.buttons[id]
        XCTAssertTrue(target.waitForExistence(timeout: 5))
        target.tap()
    }

    func testFirstVisitAndMainSections() {
        launch(premium: false, onboarding: true)
        XCTAssertTrue(app.buttons["跳过"].waitForExistence(timeout: 8))
        capture("01-welcome")
        button("welcome.continue")
        XCTAssertTrue(app.buttons["welcome.continue"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["home.record"].waitForExistence(timeout: 5))
        capture("02-home")
        tab("记录")
        capture("03-list")
        tab("数据")
        capture("04-gate")
        button("gate.sample")
        XCTAssertTrue(app.descendants(matching: .any)["sampleReport.badge"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["personalExport.share"].exists)
        capture("11-freeSample")
        button("完成")
        tab("我的")
        capture("05-profile")
        tab("首页")
        button("home.record")
        XCTAssertTrue(app.buttons["record.save"].waitForExistence(timeout: 5))
        capture("06-record")
        XCTAssertFalse(app.buttons["record.save"].isEnabled)
        button("取消")
        button("放弃记录")
        tab("记录")
        XCTAssertTrue(app.buttons["history.new"].exists)
        XCTAssertFalse(app.buttons["history.item"].exists)
    }

    func testActiveAttackAndHistory() {
        launch(premium: true)
        button("home.quickRecord")
        XCTAssertTrue(app.buttons["快速结束"].waitForExistence(timeout: 5))
        capture("07-active")
        tab("记录")
        capture("08-history")
        tab("数据")
        capture("09-analytics")
        tab("首页")
        button("home.quickRecord")
        XCTAssertTrue(app.buttons["快速开始"].waitForExistence(timeout: 5))
        capture("10-finished")
        button("home.calendar")
        XCTAssertTrue(app.tabBars.buttons["数据"].isSelected)
        XCTAssertTrue(app.segmentedControls.buttons["日历"].isSelected)
        capture("12-calendar")
    }

    func testFilterAndCompleteTimedRecord() {
        launch(premium: true)
        button("home.quickRecord")
        button("快速结束")
        tab("记录")
        button("history.filter")
        button("健康事件")
        button("完成")
        XCTAssertTrue(app.buttons["history.clear"].waitForExistence(timeout: 5))
        capture("13-noMatches")
        button("history.clear")
        button("history.item")
        XCTAssertTrue(app.staticTexts["强度待补充"].waitForExistence(timeout: 5))
        capture("14-detail")
        button("detail.edit")
        button("record.intensity.4")
        button("record.location.forehead")
        button("record.save")
        XCTAssertTrue(app.buttons["detail.edit"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["强度待补充"].exists)
        capture("15-complete")
        button("关闭")
        let row = app.buttons["history.item"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("前额"))
        row.swipeLeft()
        button("删除")
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5))
        app.alerts.buttons["取消"].tap()
        XCTAssertEqual(app.buttons.matching(identifier: "history.item").count, 1)
    }

    func testEmptyListAndHealthEvent() {
        launch(premium: false)
        tab("记录")
        button("history.new")
        XCTAssertTrue(app.buttons["record.save"].waitForExistence(timeout: 5))
        button("取消")
        button("放弃记录")
        XCTAssertTrue(app.buttons["history.new"].waitForExistence(timeout: 5))
        tab("首页")
        button("home.healthEvent")
        XCTAssertTrue(app.navigationBars["添加健康事件"].waitForExistence(timeout: 5))
        capture("16-event")
        button("取消")
        tab("我的")
        app.swipeUp()
        capture("17-settings")
        XCTAssertTrue(app.buttons["profile.health"].exists)
        XCTAssertTrue(app.buttons["profile.location"].exists)
        button("profile.location")
        XCTAssertTrue(app.navigationBars["位置服务"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        button("profile.health")
        XCTAssertTrue(app.navigationBars["Apple 健康"].waitForExistence(timeout: 5))
    }

    func testDarkAppearanceAndEmptyStatistics() {
        app.launchArguments = [
            "-hasCompletedOnboarding", "YES", "-inMemoryTesting", "-debug_premium_override", "YES",
            "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN", "-app_theme", "深色模式"
        ]
        app.launch()
        XCTAssertTrue(app.buttons["home.record"].waitForExistence(timeout: 5))
        capture("21-darkHome")
        tab("数据")
        XCTAssertTrue(app.buttons["前往记录"].waitForExistence(timeout: 5))
        capture("22-darkData")
        button("前往记录")
        XCTAssertTrue(app.buttons["history.new"].waitForExistence(timeout: 5))
        tab("我的")
        capture("23-darkProfile")
    }

    func testLargeHomeAndRecording() {
        launch(premium: false, large: true)
        XCTAssertTrue(app.buttons["home.record"].waitForExistence(timeout: 5))
        capture("18-largeHome")
        button("home.record")
        XCTAssertTrue(app.buttons["record.save"].waitForExistence(timeout: 5))
        capture("19-largeRecord")
        button("record.intensity.5")
        XCTAssertTrue(app.buttons["record.intensity.5"].isSelected)
        let location = app.buttons["record.location.forehead"]
        for _ in 0..<5 {
            if location.exists && location.isHittable && location.frame.midY > 125 &&
                location.frame.midY < app.buttons["record.save"].frame.minY { break }
            if location.exists && location.frame.midY <= 125 {
                app.swipeDown(velocity: .slow)
            } else {
                app.swipeUp(velocity: .slow)
            }
        }
        XCTAssertTrue(location.isHittable)
        location.tap()
        XCTAssertTrue(location.isSelected)
        capture("20-largeLocation")
        XCTAssertTrue(app.buttons["record.save"].isEnabled)
        button("record.save")
        XCTAssertTrue(app.buttons["快速结束"].waitForExistence(timeout: 5))
    }
}

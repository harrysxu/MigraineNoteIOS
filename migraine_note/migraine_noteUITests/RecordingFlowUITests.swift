//
//  RecordingFlowUITests.swift
//  migraine_noteUITests
//
//  记录流程 UI 测试
//

import XCTest

@MainActor
final class RecordingFlowUITests: XCTestCase {
    let app = XCUIApplication()

    private func launch() {
        continueAfterFailure = false
        app.launchArguments = [
            "-inMemoryTesting", "-hasCompletedOnboarding", "YES", "-debug_premium_override", "NO",
            "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"
        ]
        app.launch()
        XCTAssertTrue(app.buttons["home.record"].waitForExistence(timeout: 5))
    }

    func testRecordingFlow_CanNavigateToRecordPage() throws {
        launch()
        let history = app.tabBars.buttons["记录"]
        history.tap()
        XCTAssertTrue(history.isSelected)
        let add = app.buttons["history.new"]
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        add.tap()
        XCTAssertTrue(app.buttons["record.save"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["record.save"].isEnabled)
        try app.performAccessibilityAudit(for: [.hitRegion, .sufficientElementDescription])
    }

    func testRecordingFlow_CancelButton() {
        launch()
        app.buttons["home.record"].tap()
        let rating = app.buttons["record.intensity.6"]
        XCTAssertTrue(rating.waitForExistence(timeout: 5))
        rating.tap()
        app.buttons["取消"].tap()
        app.alerts.buttons["继续编辑"].tap()
        XCTAssertTrue(rating.isSelected)
        app.buttons["取消"].tap()
        app.alerts.buttons["放弃记录"].tap()
        XCTAssertTrue(app.buttons["home.record"].waitForExistence(timeout: 5))
        app.tabBars.buttons["记录"].tap()
        XCTAssertTrue(app.buttons["history.new"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["history.item"].exists)
    }
}

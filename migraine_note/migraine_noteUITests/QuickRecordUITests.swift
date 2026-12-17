//
//  QuickRecordUITests.swift
//  migraine_noteUITests
//
//  快速开始/结束和健康事件按钮 UI 测试
//

import XCTest

@MainActor
final class QuickRecordUITests: XCTestCase {
    let app = XCUIApplication()

    private func launch() {
        continueAfterFailure = false
        app.launchArguments = [
            "-inMemoryTesting", "-hasCompletedOnboarding", "YES", "-debug_premium_override", "NO",
            "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"
        ]
        app.launch()
    }

    func testQuickStartButton_Exists() throws {
        launch()
        let quick = app.buttons["home.quickRecord"]
        XCTAssertTrue(quick.waitForExistence(timeout: 5))
        XCTAssertTrue(quick.isHittable)
        XCTAssertEqual(quick.label, "快速开始")
        quick.tap()
        XCTAssertTrue(app.buttons["快速结束"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["subscription.purchase"].exists)
        quick.tap()
        XCTAssertTrue(app.buttons["快速开始"].waitForExistence(timeout: 5))
    }

    func testHealthEventButton_Exists() throws {
        launch()
        let health = app.buttons["home.healthEvent"]
        XCTAssertTrue(health.waitForExistence(timeout: 5))
        XCTAssertTrue(health.isHittable)
        XCTAssertEqual(health.label, "健康事件")
        try app.performAccessibilityAudit(for: [.hitRegion, .sufficientElementDescription])
    }
}

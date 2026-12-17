import XCTest

@MainActor
final class JournalIconUITests: XCTestCase {
    private let app = XCUIApplication()

    private func launch(dark: Bool) {
        continueAfterFailure = false
        app.launchArguments = [
            "-inMemoryTesting", "-hasCompletedOnboarding", "YES", "-debug_premium_override", "NO",
            "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN",
            "-app_theme", dark ? "深色模式" : "浅色模式",
            "-recording_comfort_mode", dark ? "YES" : "NO"
        ]
        app.launch()
        tap("home.record")
        tap("record.intensity.6")
        tap("record.location.mode")
    }

    private func tap(_ identifier: String) {
        let button = app.buttons[identifier]
        XCTAssertTrue(button.waitForExistence(timeout: 5), identifier)
        XCTAssertTrue(button.isHittable, identifier)
        button.tap()
    }

    private func capture(_ name: String) {
        let done = app.buttons["map.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        XCTAssertTrue(done.isHittable)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testHeadMapAngles() throws {
        launch(dark: false)
        try app.performAccessibilityAudit(for: [.hitRegion, .sufficientElementDescription])
        tap("map.region.forehead")
        XCTAssertTrue(app.buttons["map.region.forehead"].isSelected)
        XCTAssertTrue(app.buttons["map.remove.forehead"].waitForExistence(timeout: 5))
        capture("01-front")
        tap("左侧")
        tap("map.region.left_parietal")
        XCTAssertTrue(app.buttons["map.region.left_parietal"].isSelected)
        XCTAssertTrue(app.buttons["map.remove.left_parietal"].waitForExistence(timeout: 5))
        capture("02-left")
        tap("右侧")
        tap("map.region.right_orbit")
        XCTAssertTrue(app.buttons["map.region.right_orbit"].isSelected)
        XCTAssertTrue(app.buttons["map.remove.right_orbit"].waitForExistence(timeout: 5))
        capture("03-right")
        tap("背面")
        tap("map.region.neck")
        XCTAssertTrue(app.buttons["map.region.neck"].isSelected)
        XCTAssertTrue(app.buttons["map.remove.neck"].waitForExistence(timeout: 5))
        capture("04-back")
        tap("map.done")
        XCTAssertTrue(app.buttons["record.location.forehead"].isSelected)
        XCTAssertTrue(app.buttons["record.location.neck"].isSelected)
        XCTAssertTrue(app.buttons["record.location.left_parietal"].isSelected)
        XCTAssertTrue(app.buttons["record.location.right_orbit"].isSelected)
    }

    func testHeadMapInComfortMode() {
        launch(dark: true)
        tap("map.region.left_temple")
        XCTAssertTrue(app.buttons["map.region.left_temple"].isSelected)
        XCTAssertTrue(app.buttons["map.remove.left_temple"].waitForExistence(timeout: 5))
        capture("05-dark")
        tap("map.remove.left_temple")
        tap("map.done")
        XCTAssertFalse(app.buttons["record.save"].isEnabled)
    }
}

import XCTest

@MainActor
final class HomeAccessibilityUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUpWithError() throws {
        continueAfterFailure = false
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone, "Checks phone tab bar placement")
    }

    private func launch(_ language: String, _ locale: String, size: UIContentSizeCategory = .accessibilityExtraExtraExtraLarge) {
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments = [
            "-inMemoryTesting", "-hasCompletedOnboarding", "YES", "-debug_premium_override", "NO",
            "-AppleLanguages", "(\(language))", "-AppleLocale", locale,
            "-UIPreferredContentSizeCategoryName", size.rawValue
        ]
        app.launch()
        XCTAssertTrue(app.buttons["home.record"].waitForExistence(timeout: 10))
    }

    private func capture(_ name: String) {
        let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        image.name = "A14-\(name)"
        image.lifetime = .keepAlways
        add(image)
    }

    private func reveal(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let save = app.buttons["record.save"]
        let top = save.exists ? app.navigationBars.firstMatch.frame.maxY : app.frame.minY
        let bottom = save.exists ? save.frame.minY : app.tabBars.firstMatch.frame.minY
        for _ in 0..<10 {
            if element.exists {
                let frame = element.frame
                if frame.midY < top {
                    app.swipeDown(velocity: .slow)
                    continue
                }
                if frame.midY < bottom && element.isHittable { return }
            }
            app.swipeUp(velocity: .slow)
        }
        XCTFail("Control unreachable: \(element)", file: file, line: line)
    }

    // isHittable alone can pass even when the floating tab bar covers part of the label.
    private func assertTimerVisible(_ timer: XCUIElement) {
        XCTAssertTrue(timer.isHittable)
        XCTAssertGreaterThanOrEqual(timer.frame.height, 44)
        XCTAssertLessThanOrEqual(timer.frame.maxY, app.tabBars.firstMatch.frame.minY)
    }

    private func checkTimer(start: String, stop: String, language: String) {
        let timer = app.buttons["home.quickRecord"]
        XCTAssertTrue(timer.wait(for: \.label, toEqual: start, timeout: 5))
        capture("max-\(language)-home")
        assertTimerVisible(timer)
        timer.tap()
        XCTAssertTrue(timer.wait(for: \.label, toEqual: stop, timeout: 5))
        XCTAssertFalse(app.buttons["subscription.purchase"].exists)
        assertTimerVisible(timer)
        capture("max-\(language)-running")
        timer.tap()
        XCTAssertTrue(timer.wait(for: \.label, toEqual: start, timeout: 5))
        XCTAssertFalse(app.buttons["subscription.purchase"].exists)
    }

    func testEnglishRecordStatusFitsAtDefaultSize() {
        launch("en", "en_US", size: .large)
        app.buttons["home.record"].tap()
        let comfort = app.buttons["record.comfort"]
        XCTAssertTrue(comfort.waitForExistence(timeout: 6))
        let statuses = app.descendants(matching: .any)
        let intensity = statuses["record.status.intensity"]
        let location = statuses["record.status.location"]
        XCTAssertEqual(intensity.label, "Pain intensity")
        XCTAssertEqual(location.label, "Pain location")
        XCTAssertEqual(intensity.frame.midY, location.frame.midY, accuracy: 1)
        XCTAssertLessThanOrEqual(intensity.frame.maxX, location.frame.minX)
        for status in [intensity, location] {
            XCTAssertLessThan(status.frame.height, 32, "Default subheadline should fit on one line")
            XCTAssertFalse(status.frame.intersects(comfort.frame))
        }
        XCTAssertTrue(comfort.isHittable)
        capture("default-en-record")
    }

    func testLargestTextHomeActionsRemainReachable() {
        launch("en", "en_US")
        let record = app.buttons["home.record"]
        XCTAssertEqual(record.label, "Log a headache")
        XCTAssertTrue(record.isHittable)
        XCTAssertLessThanOrEqual(record.frame.maxY, app.tabBars.firstMatch.frame.minY)
        checkTimer(start: "Start timer", stop: "Stop timer", language: "en")

        let event = app.buttons["home.healthEvent"]
        reveal(event)
        XCTAssertEqual(event.label, "Health event")
        capture("max-en-event")
        event.tap()
        let eventPage = app.navigationBars["Add health event"]
        XCTAssertTrue(eventPage.waitForExistence(timeout: 6))
        eventPage.buttons["Cancel"].tap()
        XCTAssertTrue(eventPage.waitForNonExistence(timeout: 5))

        reveal(record)
        record.tap()
        let save = app.buttons["record.save"]
        XCTAssertTrue(save.waitForExistence(timeout: 8))
        XCTAssertFalse(save.isEnabled)
        let comfort = app.buttons["record.comfort"]
        reveal(comfort)
        if comfort.value as? String == "On" { comfort.tap() }
        XCTAssertEqual(comfort.value as? String, "Off")
        comfort.tap()
        XCTAssertEqual(comfort.value as? String, "On")
        XCTAssertFalse(app.buttons["subscription.purchase"].exists)
        capture("max-en-record")
        let intensity = app.buttons["record.intensity.5"]
        reveal(intensity)
        intensity.tap()
        XCTAssertTrue(intensity.isSelected)
        XCTAssertFalse(save.isEnabled)
        let forehead = app.buttons["record.location.forehead"]
        reveal(forehead)
        forehead.tap()
        XCTAssertTrue(forehead.isSelected)
        XCTAssertTrue(save.isEnabled && save.isHittable)
        capture("max-en-save")
        save.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: 6))
        XCTAssertTrue(app.buttons["Stop timer"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["subscription.purchase"].exists)
        let timer = app.buttons["home.quickRecord"]
        reveal(timer)
        timer.tap()
        XCTAssertTrue(timer.wait(for: \.label, toEqual: "Start timer", timeout: 5))
        app.tabBars.buttons["Entries"].tap()
        let entry = app.buttons["history.item"].firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 6))
        XCTAssertTrue(entry.label.contains("Forehead"))
        XCTAssertTrue(entry.label.contains("5 out of 10"), entry.label)
        capture("max-en-history")
    }

    func testLargestTextTimerInChineseAndJapanese() {
        for (language, locale, start, stop) in [
            ("zh-Hans", "zh_CN", "快速开始", "快速结束"),
            ("zh-Hant", "zh_TW", "開始計時", "結束計時"),
            ("ja", "ja_JP", "計測を開始", "計測を終了")
        ] {
            launch(language, locale)
            checkTimer(start: start, stop: stop, language: language)
            app.terminate()
        }
    }
}

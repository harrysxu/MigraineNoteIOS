import XCTest
import SwiftData
@testable import migraine_note

@MainActor
final class LabelDisplayTests: XCTestCase {
    private func fixture() -> CustomLabelConfig {
        CustomLabelConfig(category: "symptom", labelKey: "neckStiffness",
                          displayName: "颈部僵硬", isDefault: true, subcategory: "western")
    }

    func testAllBuiltInLabelsBindToFourLanguageResources() throws {
        let context = try makeTestModelContext()
        LabelManager.shared.initializeDefaultLabelsIfNeeded(context: context)
        let labels = try context.fetch(FetchDescriptor<CustomLabelConfig>()).filter { $0.category != "medication" }
        XCTAssertEqual(labels.count, 99)
        for label in labels {
            XCTAssertEqual(LabelDisplay.title(label, language: .simplified), label.displayName)
            XCTAssertFalse(LabelDisplay.title(label, language: .english).contains(where: { $0.unicodeScalars.contains { $0.properties.isIdeographic } }))
            for language in AppLanguage.allCases {
                let text = LabelDisplay.title(label, language: language)
                XCTAssertFalse(text.isEmpty)
                XCTAssertFalse(text.hasPrefix(label.category + "."))
            }
        }
    }

    func testHiddenHistoricalLabelCanBeFoundInBothScriptsWithoutMutation() {
        let label = fixture()
        label.isHidden = true
        let display = LabelDisplay([label], language: .english)
        XCTAssertEqual(display.name(label.displayName, in: .symptom), "Neck stiffness")
        for query in ["颈部", "ＮＥＣＫ", "sTiff"] {
            XCTAssertTrue(display.matches(label.displayName, in: .symptom, query: query))
        }
        XCTAssertEqual(label.displayName, "颈部僵硬")
        XCTAssertEqual(display.name("虚构项甲", in: .symptom), "虚构项甲")
        XCTAssertEqual(display.name("颈部僵硬", in: .trigger), "颈部僵硬")
        XCTAssertTrue(LabelDisplay.contains("Fixture B", "ＦＩＸＴＵＲＥ b"))
    }

    func testCustomAmbiguousRenamedOrMismatchedLabelsStayVerbatim() {
        let label = fixture()
        let custom = fixture()
        custom.isDefault = false
        let ambiguous = LabelDisplay([label, custom], language: .english)
        XCTAssertEqual(ambiguous.name("颈部僵硬", in: .symptom), "颈部僵硬")
        XCTAssertFalse(ambiguous.matches("颈部僵硬", in: .symptom, query: "Neck"))
        for item in [label, custom] {
            item.subcategory = "tcm"
            XCTAssertEqual(LabelDisplay.title(item, language: .english), "颈部僵硬")
            item.subcategory = "western"
            item.displayName = "虚构项甲"
            XCTAssertEqual(LabelDisplay.title(item, language: .japanese), "虚构项甲")
        }
    }
}

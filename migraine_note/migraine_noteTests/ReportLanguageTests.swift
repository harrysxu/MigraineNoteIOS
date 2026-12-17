import XCTest
@testable import migraine_note

final class ReportLanguageTests: XCTestCase {
    func testSelectionUsesOnlyTheRequestedLanguagesInOrder() {
        XCTAssertEqual(ReportLanguage.allCases.count, 7)
        for app in AppLanguage.allCases {
            XCTAssertEqual(ReportLanguage.followApp.sections(app: app), [app])
            XCTAssertEqual(ReportLanguage.chineseEnglish(traditional: true).sections(app: app), [.traditional, .english])
            XCTAssertEqual(ReportLanguage.chineseEnglish(traditional: false).sections(app: app), [.simplified, .english])
            for option in AppLanguage.allCases {
                XCTAssertEqual(ReportLanguage.single(option).sections(app: app), [option])
            }
        }
    }

    func testSampleAndEmptyStatesUseTheSameNumbersAcrossLanguages() {
        let sample = SampleReport.followUp
        let empty = ReportSummary(attacks: [])
        let unrated = ReportSummary(attacks: [ReportAttack(startedAt: sample.dateRange.start, painIntensity: 0, medicationCount: 0)])
        for language in AppLanguage.allCases {
            XCTAssertEqual(sample.summary.intensityText(language: language, locale: language.locale), "5.5/10")
            XCTAssertNotEqual(empty.intensityText(language: language), unrated.intensityText(language: language))
        }
    }
}

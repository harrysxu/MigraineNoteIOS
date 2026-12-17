import Foundation

/// A document preference with a lifetime limited to the current view.
enum ReportLanguage: Hashable, CaseIterable {
    case followApp
    case single(AppLanguage)
    case chineseEnglish(traditional: Bool)

    static var allCases: [Self] {
        [.followApp] + AppLanguage.allCases.map(Self.single) +
            [.chineseEnglish(traditional: false), .chineseEnglish(traditional: true)]
    }

    func sections(app: AppLanguage = .current) -> [AppLanguage] {
        switch self {
        case .followApp: [app]
        case .single(let language): [language]
        case .chineseEnglish(let traditional): [traditional ? .traditional : .simplified, .english]
        }
    }

    var menuName: String {
        switch self {
        case .followApp: Copy.text("report.follow")
        case .single(let language): language.menuName
        case .chineseEnglish(let traditional):
            (traditional ? AppLanguage.traditional : .simplified).menuName + " + English"
        }
    }
}

extension ReportSummary {
    func intensityText(language: AppLanguage = .current, locale: Locale = .current) -> String {
        guard let value = averagePainIntensity else {
            return Copy.text(attackCount == 0 ? "record.empty" : "record.notRated", in: language)
        }
        return value.formatted(.number.precision(.fractionLength(1)).locale(locale)) + "/10"
    }
}

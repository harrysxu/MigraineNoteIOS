import Foundation

final class AppLocalizationBundleToken: NSObject {}

enum AppLanguage: String, CaseIterable, Equatable {
    case simplified = "zh-Hans"
    case english = "en"
    case traditional = "zh-Hant"
    case japanese = "ja"

    var localeIdentifier: String {
        switch self {
        case .simplified: "zh_CN"
        case .english: "en_US"
        case .traditional: "zh_TW"
        case .japanese: "ja_JP"
        }
    }

    var locale: Locale { Locale(identifier: localeIdentifier) }

    var menuName: String {
        switch self {
        case .simplified: "简体中文"
        case .english: "English"
        case .traditional: "繁體中文"
        case .japanese: "日本語"
        }
    }

    static func matching(_ locale: Locale) -> AppLanguage? {
        let languageCode = locale.language.languageCode?.identifier.lowercased()
        if languageCode == "zh" {
            let identifier = locale.identifier.uppercased()
            if identifier.contains("HANS") { return .simplified }
            if identifier.contains("HANT") || ["TW", "HK", "MO"].contains(locale.region?.identifier) {
                return .traditional
            }
            return .simplified
        }
        switch languageCode {
        case "en": return .english
        case "ja": return .japanese
        default: return nil
        }
    }

    /// Foundation can choose a different fallback language than the app bundle.
    /// Keep the user's date preferences when restoring the UI language.
    func dateLocale(for region: Locale) -> Locale {
        guard Self.matching(region) != self else { return region }
        var components = Locale.Components(locale: region)
        components.languageComponents = Locale.Language.Components(identifier: rawValue)
        components.languageComponents.region = region.region
        components.calendar = region.calendar.identifier
        components.firstDayOfWeek = region.firstDayOfWeek
        components.hourCycle = region.hourCycle
        return Locale(components: components)
    }

    static var dateLocale: Locale { current.dateLocale(for: .current) }

    static var current: AppLanguage {
        bundle.preferredLocalizations
            .compactMap(AppLanguage.init(rawValue:))
            .first ?? .simplified
    }

    static var bundle: Bundle {
        Bundle(for: AppLocalizationBundleToken.self)
    }

    func text(_ key: String, table: String? = nil) -> String {
        guard let url = Self.bundle.url(forResource: rawValue, withExtension: "lproj"),
              let bundle = Bundle(url: url) else {
            return Self.bundle.localizedString(forKey: key, value: key, table: table)
        }
        return bundle.localizedString(forKey: key, value: key, table: table)
    }
}

enum Copy {
    static func text(_ key: String, in language: AppLanguage = .current) -> String {
        language.text(key, table: "Localizable")
    }

    // Only English distinguishes singular from plural among the supported languages.
    static func counted(_ key: String, _ count: Int, in language: AppLanguage = .current) -> String {
        let selected = language == .english && count == 1 ? key + ".one" : key
        return format(selected, in: language, Int64(count))
    }

    static func format(_ key: String, in language: AppLanguage = .current, _ arguments: CVarArg...) -> String {
        String(format: text(key, in: language), locale: Locale.current, arguments: arguments)
    }
}

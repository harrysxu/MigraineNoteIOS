import Foundation

/// Weekdays in stored reminders use Calendar's Sunday = 1 convention.
enum WeekLayout {
    static func order(first: Int) -> [Int] {
        (0..<7).map { (first - 1 + $0) % 7 + 1 }
    }

    static func offset(weekday: Int, first: Int) -> Int {
        (weekday - first + 7) % 7
    }

    static func labels(calendar: Calendar = .current, locale: Locale = AppLanguage.dateLocale) -> [String] {
        var local = calendar
        local.locale = locale
        return local.shortStandaloneWeekdaySymbols
    }
}

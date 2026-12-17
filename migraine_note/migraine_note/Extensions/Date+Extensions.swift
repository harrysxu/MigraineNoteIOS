//
//  Date+Extensions.swift
//  migraine_note
//
//  Created on 2026/2/2.
//

import Foundation

extension Date {
    /// Date formatters may round the last fraction of a day up to midnight.
    /// Use only for presentation. The actual query keeps its full precision.
    var displaySecond: Date {
        Date(timeIntervalSinceReferenceDate: timeIntervalSinceReferenceDate.rounded(.down))
    }

    /// Locale-aware diary date for display in the current interface language.
    func smartFormatted(locale: Locale = AppLanguage.dateLocale) -> String {
        let calendar = Calendar.current
        let language = AppLanguage.matching(locale) ?? .simplified
        let time = formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: locale,
                                              calendar: calendar, timeZone: calendar.timeZone))
        if calendar.isDateInToday(self) {
            return "\(Copy.text("date.today", in: language)) \(time)"
        }
        if calendar.isDateInYesterday(self) {
            return "\(Copy.text("date.yesterday", in: language)) \(time)"
        }
        return formatted(Date.FormatStyle(date: .abbreviated, time: .shortened, locale: locale,
                                          calendar: calendar, timeZone: calendar.timeZone))
    }

    /// Locale-aware time for display. Compact export formats below remain stable.
    func shortTime(locale: Locale = AppLanguage.dateLocale) -> String {
        let calendar = Calendar.current
        return formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: locale,
                                          calendar: calendar, timeZone: calendar.timeZone))
    }

    /// Locale-aware date for display.
    func fullDate(locale: Locale = AppLanguage.dateLocale) -> String {
        let calendar = Calendar.current
        return displaySecond.formatted(Date.FormatStyle(date: .long, time: .omitted, locale: locale,
                                          calendar: calendar, timeZone: calendar.timeZone))
    }

    /// Locale-aware date and time for display.
    func fullDateTime(locale: Locale = AppLanguage.dateLocale) -> String {
        let calendar = Calendar.current
        return displaySecond.formatted(Date.FormatStyle(date: .long, time: .shortened, locale: locale,
                                          calendar: calendar, timeZone: calendar.timeZone))
    }

    /// Locale-aware month heading for calendar navigation.
    func monthTitle(locale: Locale = AppLanguage.dateLocale) -> String {
        let base = Date.FormatStyle().locale(locale)
        return formatted(base.year().month(.wide))
    }

    /// Locale-aware month name.
    func monthName(locale: Locale = AppLanguage.dateLocale) -> String {
        let base = Date.FormatStyle().locale(locale)
        return formatted(base.month(locale.language.languageCode?.identifier == "zh" ? .abbreviated : .wide))
    }

    /// Compact date format used by existing filenames and compatibility paths.
    func compactDate() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = .current
        formatter.dateFormat = "yyyyMMdd"
        return formatter.string(from: displaySecond)
    }

    /// Stable report table timestamp retained for existing exported documents.
    func compactDateTime() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "MM/dd HH:mm"
        return formatter.string(from: displaySecond)
    }

    /// Stable CSV/PDF generation timestamp retained for existing files.
    func reportDateTime() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.string(from: displaySecond)
    }

    /// Compact date and time for a stable report layout.
    func briefDateTime() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "MM.dd HH:mm"
        return formatter.string(from: displaySecond)
    }

    var year: Int {
        Calendar.current.component(.year, from: self)
    }

    func yearTitle(locale: Locale = AppLanguage.dateLocale) -> String {
        let base = Date.FormatStyle().locale(locale)
        return formatted(base.year())
    }

    func startOfDay() -> Date {
        Calendar.current.startOfDay(for: self)
    }

    func endOfDay(calendar: Calendar = .current) -> Date {
        guard let startOfNextDay = calendar.dateInterval(of: .day, for: self)?.end else { return self }
        return Date(timeIntervalSinceReferenceDate: startOfNextDay.timeIntervalSinceReferenceDate.nextDown)
    }

    static func normalizedDateRange(start: Date, end: Date) -> (start: Date, end: Date) {
        (start.startOfDay(), end.endOfDay())
    }
}

import Foundation

// Diagnostic command-line target only. No ModelContainer, production preferences or network.
@main
struct Probe {
    static func main() throws {
        let path = CommandLine.arguments[1]
        let lines = try String(contentsOfFile: CommandLine.arguments[2], encoding: .utf8)
            .split(separator: "\n").dropFirst()
        let sample = SampleReport.followUp
        let c = sample.calendar
        let summary = sample.summary
        precondition(c.identifier == .gregorian && c.timeZone.secondsFromGMT() == 8 * 3600)
        precondition(c.dateComponents([.year, .month, .day], from: sample.dateRange.start)
                     == DateComponents(year: 2026, month: 6, day: 1))
        precondition(c.dateComponents([.year, .month, .day], from: sample.dateRange.end)
                     == DateComponents(year: 2026, month: 6, day: 30))
        precondition(ReportSummary.inclusiveDays(from: sample.dateRange.start,
                                                to: sample.dateRange.end, calendar: c) == 30)
        precondition(summary.attackCount == 4 && summary.attackDayCount == 3)
        precondition(summary.medicationDayCount == 2 && summary.averagePainIntensity == 5.5)
        let timed = ReportAttack(startedAt: sample.attacks[0].startedAt, painIntensity: 0, medicationCount: 0)
        let mixed = ReportSummary(attacks: sample.attacks + [timed], calendar: c)
        precondition(mixed.attackCount == 5 && mixed.ratedCount == 4 && mixed.averagePainIntensity == 5.5)
        precondition(mixed.medicationDayCount == 2 && mixed.attackDayCount == 3)
        precondition(ReportSummary(attacks: [timed], calendar: c).averagePainIntensity == nil)
        precondition(ReportSummary(attacks: [], calendar: c).attackCount == 0)
        let raw = ["0.5", "1.25", "0.125"]
        for id in ["en_US", "en_GB", "zh_CN", "zh_TW", "zh_HK", "ja_JP", "de_DE"] {
            let locale = Locale(identifier: id)
            for value in raw {
                let sampleDose = Double(value)!
                precondition(DoseText.parse(DoseText.string(sampleDose, locale: locale), locale: locale) == sampleDose)
                let number = Decimal(string: value, locale: Locale(identifier: "en_US_POSIX"))!
                let rendered = number.formatted(.number.locale(locale).grouping(.never))
                precondition(Decimal(string: rendered, locale: locale) == number, "\(id) \(value)")
            }
        }
        for first in [1, 2, 7] {
            let order = (0..<7).map { (first - 1 + $0) % 7 + 1 }
            precondition(Set(order) == Set(1...7))
            let column = (c.component(.weekday, from: sample.dateRange.start) - first + 7) % 7
            precondition(order[column] == 2 && column == (first == 1 ? 1 : first == 2 ? 0 : 2))
        }
        var pacific = Calendar(identifier: .gregorian)
        pacific.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        for (month, day, hours) in [(3, 8, 23), (11, 1, 25)] {
            let start = pacific.date(from: DateComponents(year: 2026, month: month, day: day))!
            let next = pacific.date(byAdding: .day, value: 1, to: start)!
            precondition(next.timeIntervalSince(start) == Double(hours * 3600))
            precondition(ReportSummary.inclusiveDays(from: start, to: next.addingTimeInterval(-0.001),
                                                     calendar: pacific) == 1)
        }
        print("Prototype checks passed: 7 number locales x 3 values, 3 first weekdays, 2 DST boundaries")
        for (i, language) in ["zh-Hans", "en", "zh-Hant", "ja"].enumerated() {
            let bundle = Bundle(path: "\(path)/\(language).lproj")!
            func copy(_ key: String) -> String {
                bundle.localizedString(forKey: key, value: "MISSING", table: "Preview")
            }
            for line in lines {
                let fields = line.split(separator: "\t")
                let key = String(fields[0])
                precondition(copy(key) == String(fields[i + 1]), "Invalid \(language) \(key)")
            }
            let locale = Locale(identifier: language)
            let dates = Date.FormatStyle(date: .long, time: .omitted, locale: locale, calendar: c, timeZone: c.timeZone)
            let a = sample.dateRange.start.formatted(dates)
            let b = sample.dateRange.end.formatted(dates)
            for key in ["premium.buyYear", "premium.buyMonth", "premium.buyOnce", "a11y.remove"] {
                let message = String(format: copy(key), locale: locale, "TEST_VALUE")
                precondition(message.components(separatedBy: "TEST_VALUE").count == 2)
            }
            for location in PainLocation.allCases {
                precondition(copy("pain." + location.rawValue) != "MISSING")
            }
            let hint = String(format: copy("a11y.score"), locale: locale, Int64(7))
            precondition(hint.contains("7"))
            print(language, copy("sample.badge"), a, b, copy("report.attacks"), summary.attackCount,
                  copy("report.days"), summary.attackDayCount, copy("report.medicationDays"), summary.medicationDayCount,
                  copy("report.intensity"), summary.averagePainIntensity!)
        }
        let unknown = Symptom(type: .nausea)
        unknown.typeRawValue = "颈部僵硬"
        precondition(unknown.name == unknown.typeRawValue)
        print("Raw symptom and dose round trips passed")
        print("Preview lookup and fixed sample checks passed")
    }
}

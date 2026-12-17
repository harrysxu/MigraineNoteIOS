import Foundation

/// 固定的虚构示例，不使用个人数据模型或系统权限。
struct SampleReport {
    let calendar: Calendar
    let dateRange: DateInterval
    let attacks: [ReportAttack]

    var summary: ReportSummary {
        ReportSummary(attacks: attacks, calendar: calendar)
    }

    static let followUp: Self = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        calendar.locale = Locale(identifier: "zh-Hans")

        func date(_ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: 6, day: day, hour: hour, minute: minute))!
        }

        let end = calendar.date(byAdding: .month, value: 1, to: date(1))!.addingTimeInterval(-0.001)
        return Self(
            calendar: calendar,
            dateRange: DateInterval(start: date(1), end: end),
            attacks: [
                ReportAttack(startedAt: date(3, 9), painIntensity: 5, medicationCount: 1),
                ReportAttack(startedAt: date(3, 18, 20), painIntensity: 7, medicationCount: 1),
                ReportAttack(startedAt: date(14, 13, 30), painIntensity: 4, medicationCount: 0),
                ReportAttack(startedAt: date(27, 20, 15), painIntensity: 6, medicationCount: 1)
            ]
        )
    }()
}

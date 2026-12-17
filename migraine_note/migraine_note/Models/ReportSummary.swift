import Foundation

struct ReportAttack {
    let startedAt: Date
    let painIntensity: Int
    let medicationCount: Int

    init(startedAt: Date, painIntensity: Int, medicationCount: Int) {
        self.startedAt = startedAt
        self.painIntensity = painIntensity
        self.medicationCount = medicationCount
    }

    init(record: AttackRecord) {
        self.init(startedAt: record.startTime, painIntensity: record.painIntensity, medicationCount: record.medications.count)
    }
}

struct ReportSummary: Equatable {
    let attackCount: Int
    let attackDayCount: Int
    let averagePainIntensity: Double?
    let medicationDayCount: Int
    let ratedCount: Int

    private static func ratings<S: Sequence>(_ values: S) -> (count: Int, average: Double?) where S.Element == Int {
        var total = 0
        var count = 0
        for value in values where (1...10).contains(value) {
            total += value
            count += 1
        }
        return (count, count == 0 ? nil : Double(total) / Double(count))
    }

    static func averageIntensity<S: Sequence>(_ values: S) -> Double? where S.Element == Int {
        ratings(values).average
    }

    // 输入为所选时间范围内的发作。独立的健康事件用药另行统计。
    init(attacks: [ReportAttack], calendar: Calendar = .current) {
        attackCount = attacks.count
        var attackDays = Set<Date>()
        var medicationDays = Set<Date>()

        for attack in attacks {
            let day = calendar.startOfDay(for: attack.startedAt)
            attackDays.insert(day)
            if attack.medicationCount > 0 {
                medicationDays.insert(day)
            }
        }

        attackDayCount = attackDays.count
        let ratings = Self.ratings(attacks.lazy.map(\.painIntensity))
        ratedCount = ratings.count
        averagePainIntensity = ratings.average
        medicationDayCount = medicationDays.count
    }

    static func inclusiveDays(from start: Date, to end: Date, calendar: Calendar = .current) -> Int {
        guard end >= start else { return 0 }
        // 午夜跳至 01:00 的地区，两个日首时刻相减可能少算一天。
        let first = calendar.startOfDay(for: start)
        let last = calendar.startOfDay(for: end)
        if calendar.isDate(first, equalTo: last, toGranularity: .era),
           let firstDay = calendar.ordinality(of: .day, in: .era, for: first),
           let lastDay = calendar.ordinality(of: .day, in: .era, for: last) {
            return lastDay - firstDay + 1
        }
        return (calendar.dateComponents([.day], from: first, to: last).day ?? 0) + 1
    }

    var formattedAveragePainIntensity: String {
        averagePainIntensity.map { String(format: "%.1f/10", $0) } ?? (attackCount == 0 ? "无记录" : "未填写")
    }
}

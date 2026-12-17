import PDFKit
import SwiftData
import XCTest
@testable import migraine_note

@MainActor
final class ReportSummaryTests: XCTestCase {
    func testSampleUsesFixedCalendarAndFictionalAttacksOnly() throws {
        let context = try makeTestModelContext()
        let report = SampleReport.followUp
        let calendar = report.calendar
        XCTAssertEqual(calendar.timeZone.secondsFromGMT(), 8 * 3600)
        XCTAssertEqual(calendar.dateComponents([.year, .month, .day], from: report.dateRange.start),
                       DateComponents(year: 2026, month: 6, day: 1))
        XCTAssertEqual(calendar.dateComponents([.year, .month, .day], from: report.dateRange.end),
                       DateComponents(year: 2026, month: 6, day: 30))
        XCTAssertTrue(report.attacks.allSatisfy { report.dateRange.contains($0.startedAt) })
        XCTAssertEqual(report.attacks.map(\.painIntensity), [5, 7, 4, 6])
        XCTAssertEqual(report.attacks.map(\.medicationCount), [1, 1, 0, 1])
        XCTAssertEqual(report.summary.attackCount, 4)
        XCTAssertEqual(report.summary.attackDayCount, 3)
        XCTAssertEqual(report.summary.averagePainIntensity, 5.5)
        XCTAssertEqual(report.summary.medicationDayCount, 2)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<AttackRecord>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<HealthEvent>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<MedicationLog>()), 0)
    }

    func testTimingOnlyRecordPreservesCountsAndDoesNotBecomeMildPain() throws {
        let context = try makeTestModelContext()
        let start = Calendar.current.startOfDay(for: Date())
        let range = DateInterval(start: start, duration: 3600)
        let timed = createAttack(in: context, startTime: start, painIntensity: 0)
        let unrated = ReportSummary(attacks: [ReportAttack(record: timed)])
        XCTAssertNil(unrated.averagePainIntensity)
        XCTAssertEqual(unrated.formattedAveragePainIntensity, "未填写")
        let rated = createAttack(in: context, startTime: start.addingTimeInterval(1800), painIntensity: 6)
        try context.save()
        let analytics = AnalyticsEngine(modelContext: context)
        let distribution = analytics.analyzePainIntensityDistribution(in: (range.start, range.end))
        XCTAssertEqual(distribution.mild, 0)
        XCTAssertEqual(distribution.moderate, 1)
        let csv = CSVExporter().exportCompleteHealthData(
            [timed, rated], healthEvents: [], analytics: analytics, dateRange: (range.start, range.end)
        )
        let text = try XCTUnwrap(String(data: csv, encoding: .utf8))
        for row in ["发作次数,2", "发作天数,1", "平均疼痛强度,6.0", "已评分发作次数,1"] {
            XCTAssertTrue(text.contains("\n\(row)\n"), "缺少 \(row)")
        }
        let data = try MedicalReportGenerator(modelContext: context).generateReport(
            attacks: [timed, rated], userProfile: nil, dateRange: range, healthEvents: []
        )
        let content = try XCTUnwrap(PDFDocument(data: data)?.string).filter { !$0.isWhitespace }
        XCTAssertTrue(content.contains("平均疼痛强度：6.0/10"))
        XCTAssertTrue(content.contains("已评分1次"))
        XCTAssertEqual(timed.painIntensity, 0)
    }

    func testNoAttacksOrOnlyIndependentHealthEvents() throws {
        let context = try makeTestModelContext()
        let range = SampleReport.followUp.dateRange
        let empty = PersonalReportSelection(dateRange: range, attacks: [], healthEvents: [])
        XCTAssertFalse(empty.hasExportableData)
        let event = createHealthEvent(in: context, eventType: .medication, eventDate: range.start)
        createMedicationLog(in: context, timeTaken: range.start, healthEvent: event)
        let eventsOnly = PersonalReportSelection(dateRange: range, attacks: [], healthEvents: [event])
        XCTAssertTrue(eventsOnly.hasExportableData)
        let summary = ReportSummary(attacks: eventsOnly.attacks.map { ReportAttack(record: $0) })
        XCTAssertEqual(summary.attackDayCount, 0)
        XCTAssertNil(summary.averagePainIntensity)
        XCTAssertEqual(summary.formattedAveragePainIntensity, "无记录")
        XCTAssertEqual(summary.medicationDayCount, 0)
    }

    func testCustomRangeIncludesLastFractionOfDayAndExcludesNextMidnight() throws {
        let context = try makeTestModelContext()
        let first = makeDate(year: 2026, month: 3, day: 7)
        let last = makeDate(year: 2026, month: 3, day: 8)
        let midnight = makeDate(year: 2026, month: 3, day: 9, hour: 0)
        let range = ExportTimeRange.custom.dateInterval(customStart: first, customEnd: last)
        let reversed = ExportTimeRange.custom.dateInterval(customStart: last, customEnd: first)
        XCTAssertEqual(range, reversed)
        XCTAssertEqual(range.start, first.startOfDay())
        let dates = [range.start.addingTimeInterval(-1), range.start,
                     midnight.addingTimeInterval(-0.0002), midnight]
        let attacks = dates.map { createAttack(in: context, startTime: $0) }
        let healthEvents = dates.map { createHealthEvent(in: context, eventType: .medication, eventDate: $0) }
        let selection = PersonalReportSelection(dateRange: range, attacks: attacks, healthEvents: healthEvents)
        XCTAssertEqual(selection.attacks.map(\.startTime), Array(dates[1...2]))
        XCTAssertEqual(selection.healthEvents.map(\.eventDate), Array(dates[1...2]))
        XCTAssertEqual(ExportTimeRange.lastMonth.dateInterval(customStart: first, customEnd: last, now: last).end, last)
    }

    func testPersonalReportDoesNotIncludeSampleAndAgreesWithCSVAndPDF() throws {
        let context = try makeTestModelContext()
        let start = makeDate(year: 2026, month: 4, day: 3)
        let last = makeDate(year: 2026, month: 4, day: 5)
        let range = ExportTimeRange.custom.dateInterval(customStart: start, customEnd: last)
        let first = createCompletedAttack(in: context, startTime: start, painIntensity: 9)
        let second = createCompletedAttack(in: context, startTime: start.addingTimeInterval(10800), painIntensity: 6)
        let third = createCompletedAttack(in: context, startTime: last, painIntensity: 3)
        let outside = createAttack(in: context, startTime: range.start.addingTimeInterval(-1), painIntensity: 10)
        createMedicationLog(in: context, timeTaken: start, attack: first)
        createMedicationLog(in: context, timeTaken: last, attack: first)
        createMedicationLog(in: context, timeTaken: last, attack: second)
        let event = createHealthEvent(in: context, eventType: .medication, eventDate: last)
        createMedicationLog(in: context, timeTaken: last, healthEvent: event)

        let selection = PersonalReportSelection(dateRange: range, attacks: [first, second, third, outside],
                                                healthEvents: [event])
        let summary = ReportSummary(attacks: selection.attacks.map { ReportAttack(record: $0) })
        XCTAssertEqual(summary.attackCount, 3)
        XCTAssertEqual(summary.attackDayCount, 2)
        XCTAssertEqual(summary.medicationDayCount, 1)
        XCTAssertEqual(summary.formattedAveragePainIntensity, "6.0/10")
        let analytics = AnalyticsEngine(modelContext: context)
        let stats = analytics.analyzeMedicationUsage(in: (range.start, range.end))
        XCTAssertEqual(stats.medicationDays, summary.medicationDayCount)
        XCTAssertEqual(stats.totalMedicationUses, 3)

        let csv = CSVExporter().exportCompleteHealthData(
            selection.attacks, healthEvents: selection.healthEvents,
            analytics: analytics, dateRange: (range.start, range.end)
        )
        let text = try XCTUnwrap(String(data: csv, encoding: .utf8))
        for row in ["发作次数,3", "发作天数,2", "平均疼痛强度,6.0", "发作用药天数,1", "总用药次数,3"] {
            XCTAssertTrue(text.contains("\n\(row)\n"), "缺少 \(row)")
        }
        XCTAssertFalse(text.contains(outside.id.uuidString))
        XCTAssertFalse(text.contains("示例数据"))

        let data = try MedicalReportGenerator(modelContext: context).generateReport(
            attacks: selection.attacks, userProfile: nil, dateRange: range, healthEvents: selection.healthEvents
        )
        let pdf = try XCTUnwrap(PDFDocument(data: data)?.string)
        let compact = pdf.filter { !$0.isWhitespace }
        for value in ["总发作次数：3次", "发作天数：2天", "平均疼痛强度：6.0/10", "用药天数：1天",
                      "2026年4月3日至2026年4月5日"] {
            XCTAssertTrue(compact.contains(value), "报告中缺少 \(value)")
        }
        XCTAssertFalse(pdf.contains("示例数据"))
        XCTAssertFalse(pdf.contains("5.5/10"))
    }

    func testExportShowsTheSelectedDayThroughItsLastFractionalSecond() throws {
        let context = try makeTestModelContext()
        let day = makeDate(year: 2026, month: 12, day: 31)
        let range = ExportTimeRange.custom.dateInterval(customStart: day, customEnd: day)
        let midnight = makeDate(year: 2027, month: 1, day: 1, hour: 0)
        let record = createAttack(in: context, startTime: midnight.addingTimeInterval(-0.0002))
        let excluded = createAttack(in: context, startTime: midnight)
        let selection = PersonalReportSelection(dateRange: range, attacks: [record, excluded], healthEvents: [])
        XCTAssertEqual(selection.attacks.map(\.id), [record.id])
        let csv = CSVExporter()
        let bytes = csv.exportCompleteHealthData(
            selection.attacks, healthEvents: [], analytics: AnalyticsEngine(modelContext: context),
            dateRange: (range.start, range.end)
        )
        let text = try XCTUnwrap(String(data: bytes, encoding: .utf8))
        XCTAssertTrue(text.contains("统计时间范围: 2026-12-31 至 2026-12-31"))
        XCTAssertTrue(text.contains("\(record.id.uuidString),2026-12-31,23:59:59,"))
        XCTAssertFalse(text.contains(excluded.id.uuidString))
        XCTAssertEqual(csv.generateFilename(prefix: "报告", dateRange: (range.start, range.end)),
                       "报告_2026-12-31至2026-12-31.csv")

        let pdf = try MedicalReportGenerator(modelContext: context).generateReport(
            attacks: selection.attacks, userProfile: nil, dateRange: range
        )
        let compact = try XCTUnwrap(PDFDocument(data: pdf)?.string).filter { !$0.isWhitespace }
        XCTAssertTrue(compact.contains("2026年12月31日至2026年12月31日"))
        XCTAssertTrue(compact.contains("12/3123:59"))
    }

    func testCustomDayStartingAtOneDoesNotIncludeNextMidnight() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Sao_Paulo"))
        let day = try XCTUnwrap(calendar.date(from: DateComponents(year: 2018, month: 11, day: 4, hour: 12)))
        let midnight = try XCTUnwrap(calendar.date(from: DateComponents(year: 2018, month: 11, day: 5)))
        let range = ExportTimeRange.custom.dateInterval(customStart: day, customEnd: day, calendar: calendar)
        XCTAssertEqual(calendar.component(.hour, from: range.start), 1)
        XCTAssertTrue(range.contains(midnight.addingTimeInterval(-0.0002)))
        XCTAssertFalse(range.contains(midnight))
        XCTAssertEqual(ReportSummary.inclusiveDays(from: day, to: midnight, calendar: calendar), 2)
    }

    func testMonthlyTrendIncludesBothPartialMonths() throws {
        let context = try makeTestModelContext()
        let first = makeDate(year: 2026, month: 1, day: 31)
        let last = makeDate(year: 2026, month: 2, day: 1)
        let attacks = [first, first, last].map { createAttack(in: context, startTime: $0) }
        let values = MedicalReportGenerator(modelContext: context).getMonthlyTrendData(
            attacks: attacks, dateRange: (first, last)
        )
        XCTAssertEqual(values.map(\.monthName), ["1月", "2月"])
        XCTAssertEqual(values.map(\.attackDays), [1, 1])
    }

    func testMonthlyPDFCountsDatesNotDosesAndIncludesOngoingAttacks() throws {
        let context = try makeTestModelContext()
        let start = makeDate(year: 2026, month: 2, day: 1)
        let last = makeDate(year: 2026, month: 2, day: 28)
        let range = ExportTimeRange.custom.dateInterval(customStart: start, customEnd: last)
        let medication = createMedication(in: context, name: "测试药甲")
        let crossing = createCompletedAttack(in: context, startTime: makeDate(year: 2026, month: 2, day: 1, hour: 23))
        let sameDay = createCompletedAttack(in: context, startTime: start)
        let ongoing = createAttack(in: context, startTime: last)
        for attack in [crossing, sameDay, ongoing] {
            createMedicationLog(in: context, medication: medication, timeTaken: attack.startTime, attack: attack)
        }
        createMedicationLog(in: context, medication: medication, timeTaken: last, attack: ongoing)
        let event = createHealthEvent(in: context, eventType: .medication, eventDate: range.end)
        let data = try MedicalReportGenerator(modelContext: context).generateReport(
            attacks: [crossing, sameDay, ongoing], userProfile: nil, dateRange: range, healthEvents: [event]
        )
        let pdf = try XCTUnwrap(PDFDocument(data: data)?.string).filter { !$0.isWhitespace }
        for row in ["发作用药天数：2天", "NSAID类用药：2天", "总用药次数：4次", "统计天数：28天", "用药天数：1天"] {
            XCTAssertTrue(pdf.contains(row), "报告中缺少 \(row)")
        }
        let engine = AnalyticsEngine(modelContext: context)
        let oneDay = engine.analyzeMedicationAdherence(in: (range.end, range.end))
        XCTAssertEqual(oneDay.totalDays, 1)
        XCTAssertEqual(oneDay.adherenceRate, 100)
        XCTAssertEqual(ReportSummary.inclusiveDays(from: range.end, to: range.start), 0)
    }
}

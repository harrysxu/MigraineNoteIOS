import SwiftData
import XCTest
@testable import migraine_note

final class CSVLocalizationTests: XCTestCase {
    func testLocalizedCSVChangesHeadersAndPreservesMultilineUserText() {
        let userNote = "完整健康记录摘要\n统计时间范围: keep, this note"
        let source = """
        \u{FEFF}完整健康记录摘要
        统计时间范围: 2026-06-01 至 2026-06-30
        生成时间: 2026-06-30 10:00
        【第三部分：偏头痛发作详细记录】
        记录ID,发作日期,发作时间,结束日期,结束时间,持续时长(小时),疼痛强度(0-10),疼痛部位,疼痛性质,有先兆,先兆类型,先兆持续时间(分钟),伴随症状,症状严重程度,诱因,诱因类别,用药,用药剂量,用药疗效,副作用,非药物干预,天气情况,中医证候,备注,创建时间
        Fixture-ID,"\(userNote)"
        """

        let localized = ExportLocalization.localizedCSV(source, language: .english)

        XCTAssertTrue(localized.hasPrefix("\u{FEFF}Complete health record summary"))
        XCTAssertTrue(localized.contains("Date range: 2026-06-01 – 2026-06-30"))
        XCTAssertTrue(localized.contains("Generated at: 2026-06-30 10:00"))
        XCTAssertTrue(localized.contains("Part 3: Detailed migraine attacks"))
        XCTAssertTrue(localized.contains("Fixture-ID,\"\(userNote)\""))
        XCTAssertTrue(localized.contains("Complete health record summary"))
        XCTAssertFalse(localized.contains("记录ID,发作日期,发作时间"))
    }

    @MainActor
    func testCompleteExportKeepsColumnCountsIDsAndPersonalTextInEveryLanguage() throws {
        let context = try makeTestModelContext()
        let start = makeDate(year: 2026, month: 6, day: 1)
        let end = makeDate(year: 2026, month: 6, day: 30)
        let note = "指标,数值\r\n\"Test\", テスト\n完整健康记录摘要"
        let attack = createAttack(in: context, startTime: start, endTime: end, painIntensity: 7,
                                  painLocations: [.forehead], notes: note)
        attack.id = try XCTUnwrap(UUID(uuidString: "ADD00000-0000-0000-0000-000000000001"))
        attack.createdAt = start
        let symptom = Symptom(storedName: "颈部僵硬")
        context.insert(symptom)
        attack.symptoms = [symptom]
        let label = CustomLabelConfig(category: "symptom", labelKey: "neckStiffness", displayName: symptom.name,
                                      isDefault: true, subcategory: "western")
        attack.painQuality = ["很痛; 自填,内容"]
        let weather = WeatherSnapshot(timestamp: start)
        weather.temperature = 18
        weather.condition = "晴天"
        weather.location = "Fixture, City"
        context.insert(weather)
        attack.weatherSnapshot = weather
        let event = createHealthEvent(in: context, eventDate: end, notes: note)
        event.createdAt = end
        event.id = try XCTUnwrap(UUID(uuidString: "ADD00000-0000-0000-0000-000000000002"))
        let drug = createMedication(in: context, name: "发作次数")
        let log = createMedicationLog(in: context, medication: drug, dosage: 1.25, timeTaken: start, attack: attack)
        log.unit = "mg"
        let independent = createMedicationLog(in: context, dosage: 0.125, timeTaken: end, healthEvent: event)
        independent.medicationName = "Test \"A\", B"
        independent.unit = "mg"
        let profile = UserProfile()
        profile.name = "指标"
        profile.medicalNotes = note
        context.insert(profile)
        try context.save()
        let exporter = CSVExporter()
        let analytics = AnalyticsEngine(modelContext: context)
        func data(_ format: CSVFormat) -> Data {
            exporter.exportCompleteHealthData([attack], healthEvents: [event], analytics: analytics,
                                              dateRange: (start, end), userProfile: profile, format: format, generatedAt: end, labels: [label])
        }
        let legacy = data(.legacySimplifiedChinese)
        let implicit = exporter.exportCompleteHealthData([attack], healthEvents: [event], analytics: analytics,
                                                         dateRange: (start, end), userProfile: profile, generatedAt: end)
        XCTAssertEqual(legacy, implicit)
        let baseline = ExportLocalization.parseCSV(String(decoding: legacy, as: UTF8.self))
        XCTAssertTrue(baseline.contains(["发作次数", "1"]))
        XCTAssertTrue(baseline.contains(["姓名", "指标"]))
        for language in AppLanguage.allCases {
            let result = data(.localized(language))
            XCTAssertTrue(result.starts(with: [0xEF, 0xBB, 0xBF]))
            let rows = ExportLocalization.parseCSV(String(decoding: result, as: UTF8.self))
            XCTAssertEqual(rows.map(\.count), baseline.map(\.count))
            let entry = try XCTUnwrap(rows.first { $0.first == attack.id.uuidString })
            let health = try XCTUnwrap(rows.first { $0.first == event.id.uuidString })
            XCTAssertEqual(entry.count, 25)
            XCTAssertEqual(health.count, 13)
            guard entry.count == 25, health.count == 13 else { continue }
            XCTAssertEqual(entry[8], "很痛; 自填,内容")
            XCTAssertEqual(entry[12], Copy.text("symptom.neckStiffness", in: language))
            XCTAssertEqual(entry[13], entry[12] + ":" + String(symptom.severity))
            XCTAssertEqual(entry[7], PainLocation.forehead.localizedName(in: language))
            XCTAssertTrue(entry[21].contains(Copy.text("weather.temperature", in: language)))
            XCTAssertTrue(entry[21].contains(Copy.text("sky.clear", in: language)))
            XCTAssertEqual(entry[18], Copy.text("pdf.noEffectRating", in: language))
            XCTAssertTrue(rows.contains { $0.first == PainLocation.forehead.localizedName(in: language) })
            XCTAssertEqual(entry[16], "发作次数")
            XCTAssertEqual(entry[17], "1.25mg")
            XCTAssertTrue(entry[21].contains("Fixture, City"))
            XCTAssertEqual(entry[23], note)
            XCTAssertEqual(health[4], independent.medicationName)
            XCTAssertEqual(health[5], "0.125mg")
            XCTAssertEqual(health[11], note)
            XCTAssertTrue(rows.contains([Copy.text("person.notes", in: language), note]))
            XCTAssertTrue(rows.contains([Copy.text("report.attacks", in: language), "1"]))
            let attachment = XCTAttachment(data: result, uniformTypeIdentifier: "public.comma-separated-values-text")
            attachment.name = "CSV-" + language.rawValue + ".csv"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        let attachment = XCTAttachment(data: implicit, uniformTypeIdentifier: "public.comma-separated-values-text")
        attachment.name = "CSV-legacy.csv"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

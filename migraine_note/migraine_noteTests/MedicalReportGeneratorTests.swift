//
//  MedicalReportGeneratorTests.swift
//  migraine_noteTests
//
//  PDF数据导出生成器单元测试
//

import PDFKit
import UIKit
import XCTest
import SwiftData
@testable import migraine_note

@MainActor
final class MedicalReportGeneratorTests: XCTestCase {
    
    var generator: MedicalReportGenerator!
    var modelContext: ModelContext!
    
    override func setUp() {
        super.setUp()
        modelContext = try! makeTestModelContext()
        generator = MedicalReportGenerator(modelContext: modelContext)
    }
    
    override func tearDown() {
        generator = nil
        modelContext = nil
        super.tearDown()
    }
    
    // MARK: - 生成报告测试
    
    func testGenerateReport_EmptyData_ReturnsValidPDF() throws {
        let dateRange = DateInterval(start: dateAgo(days: 30), end: Date())
        
        let pdfData = try generator.generateReport(
            attacks: [],
            userProfile: nil,
            dateRange: dateRange
        )
        
        XCTAssertFalse(pdfData.isEmpty, "PDF数据不应为空")
        
        // 检查PDF魔数 (%PDF-)
        let prefix = pdfData.prefix(5)
        let pdfHeader = String(data: prefix, encoding: .ascii)
        XCTAssertEqual(pdfHeader, "%PDF-", "生成的数据应为有效的PDF格式")
    }
    
    func testGenerateReport_WithAttacks_ReturnsValidPDF() throws {
        let attack1 = createCompletedAttack(in: modelContext, startTime: dateAgo(days: 5),
                                             durationHours: 3.0, painIntensity: 7)
        let attack2 = createCompletedAttack(in: modelContext, startTime: dateAgo(days: 10),
                                             durationHours: 2.0, painIntensity: 5)
        
        let dateRange = DateInterval(start: dateAgo(days: 30), end: Date())
        
        let pdfData = try generator.generateReport(
            attacks: [attack1, attack2],
            userProfile: nil,
            dateRange: dateRange
        )
        
        XCTAssertFalse(pdfData.isEmpty)
        XCTAssertTrue(pdfData.count > 100, "有数据的报告应比空报告大")
    }
    
    func testGenerateReport_WithUserProfile() throws {
        let profile = UserProfile()
        profile.name = "测试用户"
        profile.age = 35
        profile.gender = .female
        modelContext.insert(profile)
        
        let dateRange = DateInterval(start: dateAgo(days: 30), end: Date())
        
        let pdfData = try generator.generateReport(
            attacks: [],
            userProfile: profile,
            dateRange: dateRange
        )
        
        XCTAssertFalse(pdfData.isEmpty)
    }
    
    func testGenerateReport_WithHealthEvents() throws {
        let event1 = createHealthEvent(in: modelContext, eventType: .medication, eventDate: dateAgo(days: 3))
        let event2 = createHealthEvent(in: modelContext, eventType: .tcmTreatment, eventDate: dateAgo(days: 5),
                                        tcmTreatmentType: "针灸", tcmDuration: 1800)
        
        let dateRange = DateInterval(start: dateAgo(days: 30), end: Date())
        
        let pdfData = try generator.generateReport(
            attacks: [],
            userProfile: nil,
            dateRange: dateRange,
            healthEvents: [event1, event2]
        )
        
        XCTAssertFalse(pdfData.isEmpty)
    }
    
    func testReportTitleRemainsVisibleOnWhitePaperInDarkMode() throws {
        let start = makeDate(year: 2026, month: 4, day: 5)
        var output: Result<Data, Error>?
        UITraitCollection(userInterfaceStyle: .dark).performAsCurrent {
            output = Result {
                try self.generator.generateReport(
                    attacks: [], userProfile: nil, dateRange: DateInterval(start: start, duration: 60)
                )
            }
        }
        let data = try XCTUnwrap(output).get()
        let document = try XCTUnwrap(PDFDocument(data: data))
        let page = try XCTUnwrap(document.page(at: 0))
        let title = try XCTUnwrap(document.findString("头痛数据导出", withOptions: []).first)
        let bounds = title.bounds(for: page).integral
        let width = Int(bounds.width)
        let height = Int(bounds.height)
        let context = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
        ))
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(origin: .zero, size: bounds.size))
        context.translateBy(x: -bounds.minX, y: -bounds.minY)
        context.drawPDFPage(try XCTUnwrap(page.pageRef))
        let pixels = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        let ink = UnsafeBufferPointer(start: pixels, count: width * height).filter { $0 < 128 }
        XCTAssertGreaterThan(ink.count, width * height / 20, "深色模式生成的 PDF 标题需要在白纸上可见")
    }

    func testEveryPageHasItsOwnNumberAndDisclaimer() throws {
        let start = makeDate(year: 2026, month: 4, day: 5)
        let dates = (0..<35).map { start.addingTimeInterval(Double($0) * 3600) }
        let attacks = dates.map { createAttack(in: modelContext, startTime: $0) }
        let events = dates.map { createHealthEvent(in: modelContext, eventType: .medication, eventDate: $0) }
        let bytes = try generator.generateReport(
            attacks: attacks, userProfile: nil,
            dateRange: DateInterval(start: start, end: try XCTUnwrap(dates.last)), healthEvents: events
        )
        let document = try XCTUnwrap(PDFDocument(data: bytes))
        XCTAssertGreaterThanOrEqual(document.pageCount, 4)
        let disclaimer = "本摘要仅整理用户记录，不提供诊断、治疗建议或用药建议。"
        for index in 0..<document.pageCount {
            let page = try XCTUnwrap(document.page(at: index)?.string).filter { !$0.isWhitespace }
            XCTAssertTrue(page.contains("第\(index + 1)页"), "第 \(index + 1) 页缺少正确页码")
            XCTAssertEqual(page.components(separatedBy: disclaimer).count - 1, 1, "第 \(index + 1) 页声明异常")
        }
        let attachment = XCTAttachment(data: bytes, uniformTypeIdentifier: "com.adobe.pdf")
        attachment.name = "SyntheticReport.pdf"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testReportPreservesTheSameFrozenSelectionAcrossAllSixLanguageOptions() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Tokyo"))
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 9, day: 3)))
        let range = DateInterval(start: start, end: start.endOfDay(calendar: calendar))
        let first = createAttack(in: modelContext, startTime: start, painIntensity: 7, painLocations: [.leftTemple])
        let timed = createAttack(in: modelContext, startTime: start.addingTimeInterval(3600), painIntensity: 0)
        let future = createAttack(in: modelContext, startTime: range.end.addingTimeInterval(1), painIntensity: 9)
        let event = createHealthEvent(in: modelContext, eventDate: start, notes: "原文, \"メモ\"")
        let profile = UserProfile()
        profile.name = "Fixture-Profile"
        profile.medicalNotes = "元のメモ"
        for (index, name) in ["Fixture-A", "Fixture-B", "Fixture-C"].enumerated() {
            let medicine = createMedication(in: modelContext, name: name)
            createMedicationLog(in: modelContext, medication: medicine, dosage: [0.5, 1.25, 2][index],
                                timeTaken: start.addingTimeInterval(Double(index)), attack: first)
        }
        let routine = createMedication(in: modelContext, name: "Event-Only")
        createMedicationLog(in: modelContext, medication: routine, dosage: 0.125, timeTaken: start, healthEvent: event)
        let snapshot = ReportSnapshot(attacks: [future, first, timed], userProfile: profile, dateRange: range,
                                      healthEvents: [event], calendar: calendar, generatedAt: start)
        XCTAssertEqual(snapshot.summary.attackCount, 2)
        XCTAssertEqual(snapshot.summary.attackDayCount, 1)
        XCTAssertEqual(snapshot.summary.medicationDayCount, 1)
        XCTAssertEqual(snapshot.summary.averagePainIntensity, 7)
        XCTAssertEqual(snapshot.charts.intensity, [0, 0, 1])
        XCTAssertEqual(snapshot.charts.hours.prefix(2).map { $0 }, [1, 1])
        XCTAssertEqual(snapshot.charts.months.map(\.days), [1])

        first.painIntensity = 1
        first.medications.first?.medication?.name = "Mutated"
        event.notes = "Mutated"
        profile.name = "Mutated"
        let unrelated = createAttack(in: modelContext, startTime: start, painIntensity: 3)
        createTrigger(in: modelContext, specificType: "NotSelected", attack: unrelated)
        try modelContext.save()
        let variants: [[AppLanguage]] = [
            [.simplified], [.traditional], [.english], [.japanese],
            [.simplified, .english], [.traditional, .english]
        ]
        for languages in variants {
            let data = try generator.generateReport(snapshot: snapshot, languages: languages)
            let document = try XCTUnwrap(PDFDocument(data: data))
            let text = try XCTUnwrap(document.string).filter { !$0.isWhitespace }
            for original in ["Fixture-Profile", "元のメモ", "Fixture-C", "Event-Only", "0.5mg", "1.25mg",
                             "0.125mg", "7.0/10", "Asia/Tokyo", "原文,", "メモ"] {
                XCTAssertTrue(text.contains(original), "\(languages) · \(original)")
            }
            XCTAssertFalse(text.contains("Mutated"))
            XCTAssertFalse(text.contains("NotSelected"))
            XCTAssertFalse(text.contains("pdf."))
            XCTAssertFalse(text.contains("report."))
            XCTAssertEqual(text.components(separatedBy: "Fixture-Profile").count - 1, languages.count)
            let pages = (0..<document.pageCount).compactMap { document.page(at: $0)?.string }
            let indices = try languages.map { language -> Int in
                let title = Copy.text("pdf.title", in: language)
                let label = Copy.text("report.days", in: language).filter { !$0.isWhitespace }
                XCTAssertTrue(text.contains(label))
                return try XCTUnwrap(pages.firstIndex { $0.contains(title) })
            }
            XCTAssertEqual(indices.first, 0)
            if languages.count == 2 { XCTAssertGreaterThan(indices[1], indices[0]) }
            let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "com.adobe.pdf")
            attachment.name = "Personal-" + languages.map(\.rawValue).joined(separator: "-") + ".pdf"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        XCTAssertThrowsError(try generator.generateReport(snapshot: snapshot, languages: []))
        XCTAssertThrowsError(try generator.generateReport(snapshot: snapshot, languages: [.japanese, .english]))
    }

    func testLongMedicationAndEventNotesRetainTheirLastLineAcrossPages() throws {
        let start = makeDate(year: 2026, month: 4, day: 5)
        let attack = createAttack(in: modelContext, startTime: start)
        let name = "BeginMedicine " + String(repeating: "甲乙丙メモ ", count: 380) + " EndMedicine"
        let medicine = createMedication(in: modelContext, name: name)
        createMedicationLog(in: modelContext, medication: medicine, dosage: 1.25, timeTaken: start, attack: attack)
        let notes = "BeginNotes\n" + String(repeating: "虚构の記録\n", count: 135) + "EndNotes"
        let event = createHealthEvent(in: modelContext, eventDate: start, notes: notes)
        let snapshot = ReportSnapshot(attacks: [attack], userProfile: nil, dateRange: DateInterval(start: start, duration: 60),
                                      healthEvents: [event])
        let data = try generator.generateReport(snapshot: snapshot, languages: [.english])
        let document = try XCTUnwrap(PDFDocument(data: data))
        let text = try XCTUnwrap(document.string).filter { !$0.isWhitespace }
        XCTAssertGreaterThan(document.pageCount, 4)
        XCTAssertTrue(text.contains("continued"))
        XCTAssertTrue(text.contains("BeginMedicine"))
        XCTAssertTrue(text.contains("EndMedicine"))
        XCTAssertTrue(text.contains("1.25mg"))
        XCTAssertTrue(text.contains("BeginNotes"))
        XCTAssertTrue(text.contains("EndNotes"))
        XCTAssertEqual(text.components(separatedBy: "虚构の記録").count - 1, 135)
        let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "com.adobe.pdf")
        attachment.name = "LongRows.pdf"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testTableFragmentsRespectUTF16BoundariesAndMakeProgress() {
        let value = String(repeating: "e\u{301} 甲乙👩🏾‍⚕️\nA-1.25 mg 🎗️", count: 20)
        let font = UIFont.systemFont(ofSize: 9)
        let slices = ReportTableLayout.visibleSlices(value, width: 82, height: 55, font: font)
        XCTAssertGreaterThan(slices.count, 1)
        XCTAssertTrue(slices.allSatisfy { !$0.isEmpty })
        XCTAssertEqual(Array(slices.joined().utf16), Array(value.utf16))
        let narrow = ReportTableLayout.visibleSlices("🩺次", width: 1, height: 1, font: font)
        XCTAssertEqual(narrow.joined(), "🩺次")
    }

    func testGenerateReport_FullData() throws {
        // 创建完整的测试数据
        let profile = UserProfile()
        profile.name = "张三"
        profile.age = 30
        modelContext.insert(profile)
        
        let med = createMedication(in: modelContext, name: "布洛芬")
        let attack = createCompletedAttack(in: modelContext, startTime: dateAgo(days: 3),
                                            durationHours: 4.0, painIntensity: 8)
        attack.setPainLocations([.leftTemple])
        attack.setPainQuality([.pulsating])
        createMedicationLog(in: modelContext, medication: med, dosage: 400, attack: attack)
        createSymptom(in: modelContext, type: .nausea, attack: attack)
        createTrigger(in: modelContext, category: .food, specificType: "巧克力", attack: attack)
        
        let dateRange = DateInterval(start: dateAgo(days: 30), end: Date())
        
        let pdfData = try generator.generateReport(
            attacks: [attack],
            userProfile: profile,
            dateRange: dateRange
        )
        
        XCTAssertFalse(pdfData.isEmpty)
        
        let prefix = pdfData.prefix(5)
        let pdfHeader = String(data: prefix, encoding: .ascii)
        XCTAssertEqual(pdfHeader, "%PDF-")
    }
}

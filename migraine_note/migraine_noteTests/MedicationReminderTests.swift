//
//  MedicationReminderTests.swift
//  migraine_noteTests
//
//  用药提醒功能单元测试
//

import UserNotifications
import XCTest
@testable import migraine_note

@MainActor
final class MedicationReminderTests: XCTestCase {
    
    private final class TestCenter: PendingReminderCenter {
        var status = UNAuthorizationStatus.authorized
        var pending: [String: UNNotificationRequest] = [:]
        var updates: [String] = []
        var reads = 0

        func authorization() async -> UNAuthorizationStatus { status }

        func pendingNotificationRequests() async -> [UNNotificationRequest] {
            reads += 1
            return Array(pending.values)
        }

        func add(_ request: UNNotificationRequest) async throws {
            updates.append(request.identifier)
            pending[request.identifier] = request
        }
    }

    func testLanguageRefreshOnlyReplacesAuthorizedPendingRecurringRequests() async throws {
        let manager = MedicationReminderManager.shared
        let previous = manager.reminders
        defer { manager.reminders = previous }
        let time = Date(timeIntervalSinceReferenceDate: 800_000_000)
        var active = MedicationReminder(medicationName: "虚构药 A", dosage: 1.25, unit: "mg",
                                        times: [time, time.addingTimeInterval(3600)], weekdays: [1, 2])
        var disabled = MedicationReminder(medicationName: "虚构药 B", times: [time])
        let center = TestCenter()
        let original = MedicationReminderManager.requests(for: active, language: .simplified)
        let disabledRequest = try XCTUnwrap(MedicationReminderManager.requests(for: disabled, language: .simplified).first)
        disabled.isEnabled = false
        // One request is no longer pending, another is not a repeating calendar notification.
        let oneShot = UNNotificationRequest(identifier: original[2].identifier, content: original[2].content,
                                             trigger: UNTimeIntervalNotificationTrigger(timeInterval: 90, repeats: false))
        for request in [original[0], original[1], oneShot, disabledRequest] {
            center.pending[request.identifier] = request
        }
        let originalIDs = Set(center.pending.keys)
        // The existing trigger is authoritative even if the local timezone changed.
        active.times[0].addTimeInterval(7200)
        manager.reminders = [active, disabled]
        for status in [UNAuthorizationStatus.denied, .notDetermined] {
            center.status = status
            await manager.refreshPendingLanguage(center: center, language: .english)
        }
        XCTAssertEqual(center.reads, 0)
        XCTAssertTrue(center.updates.isEmpty)
        center.status = .authorized
        for language in [AppLanguage.english, .japanese, .traditional, .simplified] {
            center.updates.removeAll()
            for _ in 0..<2 {
                await manager.refreshPendingLanguage(center: center, language: language, locale: language.locale)
            }
            XCTAssertEqual(Set(center.pending.keys), originalIDs)
            XCTAssertEqual(center.updates, original.prefix(2).map(\.identifier))
            for request in original.prefix(2) {
                let updated = try XCTUnwrap(center.pending[request.identifier])
                XCTAssertEqual(updated.trigger, request.trigger)
                XCTAssertEqual(updated.content.title, language.text("reminder.title"))
                XCTAssertEqual(updated.content.body, "虚构药 A 1.25mg")
            }
        }
        XCTAssertEqual(center.pending[oneShot.identifier], oneShot)
        XCTAssertEqual(center.pending[disabledRequest.identifier], disabledRequest)
    }

    // MARK: - MedicationReminder Model Tests
    
    func testMedicationReminderInit() {
        let reminder = MedicationReminder(
            medicationName: "布洛芬",
            dosage: 400,
            unit: "mg",
            times: [makeTime(hour: 8, minute: 0), makeTime(hour: 20, minute: 0)],
            weekdays: [],
            isEnabled: true
        )
        
        XCTAssertEqual(reminder.medicationName, "布洛芬")
        XCTAssertEqual(reminder.dosage, 400)
        XCTAssertEqual(reminder.unit, "mg")
        XCTAssertEqual(reminder.times.count, 2)
        XCTAssertTrue(reminder.weekdays.isEmpty)
        XCTAssertTrue(reminder.isEnabled)
    }
    
    func testRepeatDescription_EveryDay() {
        let reminder = MedicationReminder(
            medicationName: "Test",
            weekdays: []
        )
        
        XCTAssertEqual(reminder.repeatDescription, Copy.text("reminder.everyDay"))
    }
    
    func testRepeatDescription_SpecificDays() {
        let reminder = MedicationReminder(
            medicationName: "Test",
            weekdays: [2, 4, 6] // 周一、周三、周五
        )
        
        let symbols = Calendar.current.shortStandaloneWeekdaySymbols
        let separator = AppLanguage.current == .english ? ", " : "、"
        XCTAssertEqual(reminder.repeatDescription, [symbols[1], symbols[3], symbols[5]].joined(separator: separator))
        XCTAssertEqual(reminder.weekdays, [2, 4, 6])
    }
    
    func testRepeatDescription_Weekend() {
        let reminder = MedicationReminder(
            medicationName: "Test",
            weekdays: [1, 7] // 周日、周六
        )
        
        let symbols = Calendar.current.shortStandaloneWeekdaySymbols
        let order = Calendar.current.firstWeekday == 1 ? [symbols[0], symbols[6]] : [symbols[6], symbols[0]]
        let separator = AppLanguage.current == .english ? ", " : "、"
        XCTAssertEqual(reminder.repeatDescription, order.joined(separator: separator))
        XCTAssertEqual(reminder.weekdays, [1, 7])
    }
    
    func testTimeDescription() {
        let time1 = makeTime(hour: 8, minute: 30)
        let time2 = makeTime(hour: 20, minute: 0)
        
        let reminder = MedicationReminder(
            medicationName: "Test",
            times: [time1, time2]
        )
        
        let desc = reminder.timeDescription
        XCTAssertTrue(desc.contains(time1.shortTime()))
        XCTAssertTrue(desc.contains(time2.shortTime()))
    }
    
    func testMedicationReminderCodable() throws {
        let original = MedicationReminder(
            medicationName: "布洛芬",
            dosage: 400,
            unit: "mg",
            times: [makeTime(hour: 8, minute: 0)],
            weekdays: [2, 4, 6],
            isEnabled: true,
            notes: "饭后服用"
        )
        
        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(MedicationReminder.self, from: encoded)
        
        XCTAssertEqual(decoded.medicationName, original.medicationName)
        XCTAssertEqual(decoded.dosage, original.dosage)
        XCTAssertEqual(decoded.unit, original.unit)
        XCTAssertEqual(decoded.weekdays, original.weekdays)
        XCTAssertEqual(decoded.isEnabled, original.isEnabled)
        XCTAssertEqual(decoded.notes, original.notes)
    }
    
    func testMedicationReminderEquatable() {
        let id = UUID()
        let reminder1 = MedicationReminder(id: id, medicationName: "布洛芬")
        let reminder2 = MedicationReminder(id: id, medicationName: "布洛芬")
        let reminder3 = MedicationReminder(medicationName: "对乙酰氨基酚")
        
        XCTAssertEqual(reminder1, reminder2)
        XCTAssertNotEqual(reminder1, reminder3)
    }
    
    // MARK: - MedicationReminderManager Tests
    
    func testManagerAddReminder() {
        let manager = MedicationReminderManager.shared
        let initialCount = manager.reminders.count
        
        let reminder = MedicationReminder(
            medicationName: "测试药物_Add",
            dosage: 100,
            unit: "mg",
            times: [makeTime(hour: 8, minute: 0)]
        )
        
        manager.addReminder(reminder)
        
        XCTAssertEqual(manager.reminders.count, initialCount + 1)
        XCTAssertTrue(manager.reminders.contains(where: { $0.id == reminder.id }))
        
        // 清理
        manager.removeReminder(reminder)
    }
    
    func testManagerRemoveReminder() {
        let manager = MedicationReminderManager.shared
        
        let reminder = MedicationReminder(
            medicationName: "测试药物_Remove",
            times: [makeTime(hour: 9, minute: 0)]
        )
        
        manager.addReminder(reminder)
        let countAfterAdd = manager.reminders.count
        
        manager.removeReminder(reminder)
        
        XCTAssertEqual(manager.reminders.count, countAfterAdd - 1)
        XCTAssertFalse(manager.reminders.contains(where: { $0.id == reminder.id }))
    }
    
    func testManagerToggleReminder() {
        let manager = MedicationReminderManager.shared
        
        let reminder = MedicationReminder(
            medicationName: "测试药物_Toggle",
            times: [makeTime(hour: 10, minute: 0)],
            isEnabled: true
        )
        
        manager.addReminder(reminder)
        XCTAssertTrue(manager.reminders.first(where: { $0.id == reminder.id })?.isEnabled ?? false)
        
        manager.toggleReminder(reminder)
        XCTAssertFalse(manager.reminders.first(where: { $0.id == reminder.id })?.isEnabled ?? true,
                       "toggle 后应变为禁用")
        
        // 再次 toggle
        let updatedReminder = manager.reminders.first(where: { $0.id == reminder.id })!
        manager.toggleReminder(updatedReminder)
        XCTAssertTrue(manager.reminders.first(where: { $0.id == reminder.id })?.isEnabled ?? false,
                      "再次 toggle 后应变为启用")
        
        // 清理
        manager.removeReminder(reminder)
    }
    
    func testManagerUpdateReminder() {
        let manager = MedicationReminderManager.shared
        
        var reminder = MedicationReminder(
            medicationName: "原始名称",
            dosage: 100,
            times: [makeTime(hour: 8, minute: 0)]
        )
        
        manager.addReminder(reminder)
        
        reminder.medicationName = "更新后名称"
        reminder.dosage = 200
        manager.updateReminder(reminder)
        
        let updated = manager.reminders.first(where: { $0.id == reminder.id })
        XCTAssertEqual(updated?.medicationName, "更新后名称")
        XCTAssertEqual(updated?.dosage, 200)
        
        // 清理
        manager.removeReminder(reminder)
    }
    
    func testManagerRemoveNonexistentReminder_DoesNotCrash() {
        let manager = MedicationReminderManager.shared
        let initialCount = manager.reminders.count
        
        let nonexistent = MedicationReminder(medicationName: "不存在的")
        manager.removeReminder(nonexistent)
        
        XCTAssertEqual(manager.reminders.count, initialCount,
                       "移除不存在的提醒不应影响列表")
    }
    
    func testManagerUpdateNonexistentReminder_DoesNotCrash() {
        let manager = MedicationReminderManager.shared
        let initialCount = manager.reminders.count
        
        let nonexistent = MedicationReminder(medicationName: "不存在的")
        manager.updateReminder(nonexistent)
        
        XCTAssertEqual(manager.reminders.count, initialCount)
    }
    
    // MARK: - Helper
    
    private func makeTime(hour: Int, minute: Int) -> Date {
        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        return Calendar.current.date(from: components)!
    }
}

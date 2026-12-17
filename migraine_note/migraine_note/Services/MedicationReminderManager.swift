//
//  MedicationReminderManager.swift
//  migraine_note
//
//  Created by AI Assistant on 2026/2/6.
//

import SwiftUI
import SwiftData
import UserNotifications

/// Refresh can inspect and replace requests, but cannot prompt for permission or delete notifications.
protocol PendingReminderCenter {
    func authorization() async -> UNAuthorizationStatus
    func pendingNotificationRequests() async -> [UNNotificationRequest]
    func add(_ request: UNNotificationRequest) async throws
}

extension UNUserNotificationCenter: PendingReminderCenter {
    func authorization() async -> UNAuthorizationStatus {
        await notificationSettings().authorizationStatus
    }
}

/// 用药提醒管理器
@Observable
class MedicationReminderManager {
    static let shared = MedicationReminderManager()
    
    var isNotificationAuthorized = false
    var reminders: [MedicationReminder] = []
    
    private init() {
        loadReminders()
        checkAuthorizationStatus()
    }
    
    // MARK: - 通知权限
    
    /// 请求通知权限
    func requestAuthorization() async -> Bool {
        do {
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
            await MainActor.run {
                isNotificationAuthorized = granted
            }
            return granted
        } catch {
            return false
        }
    }
    
    /// 检查当前权限状态
    func checkAuthorizationStatus() {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            Task { @MainActor in
                self.isNotificationAuthorized = settings.authorizationStatus == .authorized
            }
        }
    }
    
    // MARK: - 提醒管理
    
    /// 添加用药提醒
    func addReminder(_ reminder: MedicationReminder) {
        reminders.append(reminder)
        saveReminders()
        scheduleNotification(for: reminder)
    }
    
    /// 移除用药提醒
    func removeReminder(_ reminder: MedicationReminder) {
        reminders.removeAll { $0.id == reminder.id }
        saveReminders()
        cancelNotification(for: reminder)
    }
    
    /// 更新用药提醒
    func updateReminder(_ reminder: MedicationReminder) {
        if let index = reminders.firstIndex(where: { $0.id == reminder.id }) {
            cancelNotification(for: reminders[index])
            reminders[index] = reminder
            saveReminders()
            if reminder.isEnabled {
                scheduleNotification(for: reminder)
            }
        }
    }
    
    /// 切换提醒启用/禁用
    func toggleReminder(_ reminder: MedicationReminder) {
        if let index = reminders.firstIndex(where: { $0.id == reminder.id }) {
            reminders[index].isEnabled.toggle()
            saveReminders()
            if reminders[index].isEnabled {
                scheduleNotification(for: reminders[index])
            } else {
                cancelNotification(for: reminders[index])
            }
        }
    }
    
    // MARK: - 通知调度
    
    /// 调度单个提醒的通知
    private func scheduleNotification(for reminder: MedicationReminder) {
        for request in Self.requests(for: reminder) {
            UNUserNotificationCenter.current().add(request)
        }
    }

    static func requests(for reminder: MedicationReminder, language: AppLanguage = .current,
                         calendar: Calendar = .current, locale: Locale = .current) -> [UNNotificationRequest] {
        guard reminder.isEnabled else { return [] }
        let content = UNMutableNotificationContent()
        content.title = Copy.text("reminder.title", in: language)
        content.body = reminder.medicationName
        if reminder.dosage > 0 {
            content.body += " \(DoseText.string(reminder.dosage, locale: locale))\(reminder.unit)"
        }
        content.sound = .default
        content.categoryIdentifier = "MEDICATION_REMINDER"
        let days: [Int?] = reminder.weekdays.isEmpty ? [nil] : Set(reminder.weekdays)
            .filter { (1...7).contains($0) }.sorted().map(Optional.some)
        var requests = [UNNotificationRequest]()
        for (index, time) in reminder.times.enumerated() {
            for day in days {
                var components = calendar.dateComponents([.hour, .minute], from: time)
                components.weekday = day
                let id = "\(reminder.id.uuidString)_\(index)" + (day.map { "_\($0)" } ?? "")
                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
                requests.append(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            }
        }
        return requests
    }

    /// Replace only pending, enabled reminders. Do not prompt or replay missed notifications.
    @MainActor
    func refreshPendingLanguage() async {
        await refreshPendingLanguage(center: UNUserNotificationCenter.current(), language: .current)
    }

    func refreshPendingLanguage(
        center: any PendingReminderCenter,
        language: AppLanguage,
        locale: Locale = .current
    ) async {
        guard reminders.contains(where: \.isEnabled) else { return }
        let status = await center.authorization()
        guard status == .authorized || status == .provisional else { return }
        let pending = await center.pendingNotificationRequests()
        let byID = Dictionary(uniqueKeysWithValues: pending.map { ($0.identifier, $0) })
        for reminder in reminders where reminder.isEnabled {
            for request in Self.requests(for: reminder, language: language, locale: locale) {
                guard !Task.isCancelled, reminders.contains(reminder),
                      let old = byID[request.identifier],
                      old.content.categoryIdentifier == "MEDICATION_REMINDER",
                      let trigger = old.trigger as? UNCalendarNotificationTrigger,
                      trigger.repeats, trigger.nextTriggerDate() != nil,
                      old.content.title != request.content.title || old.content.body != request.content.body else { continue }
                let update = UNNotificationRequest(identifier: old.identifier, content: request.content, trigger: trigger)
                try? await center.add(update)
            }
        }
    }

    private func cancelNotification(for reminder: MedicationReminder) {
        var active = reminder
        active.isEnabled = true
        let identifiers = Self.requests(for: active).map(\.identifier)
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    /// 重新调度所有提醒
    func rescheduleAllReminders() {
        // 重新调度已启用的提醒
        for reminder in reminders where reminder.isEnabled {
            scheduleNotification(for: reminder)
        }
    }
    
    // MARK: - 急性用药频次提醒
    
    /// 检查并发送急性用药频次通知
    func checkAndNotifyMOHRisk(acuteMedicationDays: Int) {
        if acuteMedicationDays >= 10 {
            let content = UNMutableNotificationContent()
            content.title = Copy.text("reminder.moh")
            content.body = Copy.format("reminder.mohInfo", Int64(acuteMedicationDays))
            content.sound = .default
            content.categoryIdentifier = "MOH_WARNING"
            
            let request = UNNotificationRequest(
                identifier: "moh_warning_\(Date().compactDate())",
                content: content,
                trigger: nil // 立即发送
            )
            
            UNUserNotificationCenter.current().add(request)
        }
    }
    
    /// 检查并发送库存不足通知
    func checkAndNotifyLowInventory(medications: [Medication]) {
        let lowStock = medications.filter { $0.inventory > 0 && $0.inventory <= 5 }
        
        for medication in lowStock {
            let content = UNMutableNotificationContent()
            content.title = Copy.text("reminder.low")
            content.body = Copy.format("reminder.lowInfo", medication.name, String(medication.inventory), medication.unit)
            content.sound = .default
            content.categoryIdentifier = "LOW_INVENTORY"
            
            let request = UNNotificationRequest(
                identifier: "low_inventory_\(medication.id.uuidString)_\(Date().compactDate())",
                content: content,
                trigger: nil
            )
            
            UNUserNotificationCenter.current().add(request)
        }
    }
    
    // MARK: - 持久化
    
    private let remindersKey = "medication_reminders"
    
    private func saveReminders() {
        if let encoded = try? JSONEncoder().encode(reminders) {
            UserDefaults.standard.set(encoded, forKey: remindersKey)
        }
    }
    
    private func loadReminders() {
        if let data = UserDefaults.standard.data(forKey: remindersKey),
           let decoded = try? JSONDecoder().decode([MedicationReminder].self, from: data) {
            reminders = decoded
        }
    }
}

// MARK: - 用药提醒数据模型

struct MedicationReminder: Identifiable, Codable, Equatable {
    let id: UUID
    var medicationName: String
    var dosage: Double
    var unit: String
    var times: [Date]        // 每天的提醒时间
    var weekdays: [Int]      // 星期几 (1=周日, 2=周一..7=周六)，空数组=每天
    var isEnabled: Bool
    var notes: String?
    
    init(
        id: UUID = UUID(),
        medicationName: String,
        dosage: Double = 0,
        unit: String = "mg",
        times: [Date] = [],
        weekdays: [Int] = [],
        isEnabled: Bool = true,
        notes: String? = nil
    ) {
        self.id = id
        self.medicationName = medicationName
        self.dosage = dosage
        self.unit = unit
        self.times = times
        self.weekdays = weekdays
        self.isEnabled = isEnabled
        self.notes = notes
    }
    
    /// 显示用的时间描述
    var timeDescription: String {
        times.map { $0.shortTime() }.joined(separator: ", ")
    }

    var repeatDescription: String {
        if weekdays.isEmpty { return Copy.text("reminder.everyDay") }
        let labels = WeekLayout.labels()
        return WeekLayout.order(first: Calendar.current.firstWeekday)
            .filter { weekdays.contains($0) }.map { labels[$0 - 1] }
            .joined(separator: AppLanguage.current == .english ? ", " : "、")
    }
}

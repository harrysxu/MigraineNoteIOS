//
//  MedicationReminderView.swift
//  migraine_note
//
//  Created by AI Assistant on 2026/2/6.
//

import SwiftUI
import SwiftData

/// 用药提醒管理页面
struct MedicationReminderView: View {
    @State private var reminderManager = MedicationReminderManager.shared
    @State private var showAddReminder = false
    @State private var editingReminder: MedicationReminder?
    
    var body: some View {
        List {
            // 通知权限状态
            if !reminderManager.isNotificationAuthorized {
                Section {
                    HStack(spacing: 12) {
                        Image(systemName: "bell.slash.fill")
                            .font(.title3)
                            .foregroundStyle(Color.statusWarning)
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text(Copy.text("reminder.disabled"))
                                .font(.subheadline.weight(.medium))
                            Text(Copy.text("reminder.enable"))
                                .font(.caption)
                                .foregroundStyle(Color.textSecondary)
                        }
                        
                        Spacer()
                        
                        Button(Copy.text("reminder.settings")) {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.accentPrimary)
                    }
                }
            }
            
            // 提醒列表
            Section {
                if reminderManager.reminders.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "bell.badge")
                            .font(.system(size: 36))
                            .foregroundStyle(Color.textTertiary)
                        
                        Text(Copy.text("reminder.empty"))
                            .font(.subheadline)
                            .foregroundStyle(Color.textSecondary)
                        
                        Text(Copy.text("reminder.emptyInfo"))
                            .font(.caption)
                            .foregroundStyle(Color.textTertiary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                } else {
                    ForEach(reminderManager.reminders) { reminder in
                        ReminderRow(
                            reminder: reminder,
                            onToggle: {
                                reminderManager.toggleReminder(reminder)
                            },
                            onTap: {
                                editingReminder = reminder
                            }
                        )
                    }
                    .onDelete { indexSet in
                        for index in indexSet {
                            reminderManager.removeReminder(reminderManager.reminders[index])
                        }
                    }
                }
            } header: {
                Text(Copy.text("reminder.title"))
            }
        }
        .navigationTitle(Copy.text("reminder.title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showAddReminder = true
                } label: {
                    Image(systemName: "plus")
                        .foregroundStyle(Color.accentPrimary)
                }
            }
        }
        .sheet(isPresented: $showAddReminder) {
            AddReminderSheet(isPresented: $showAddReminder)
        }
        .sheet(item: $editingReminder) { reminder in
            EditReminderSheet(reminder: reminder, isPresented: Binding(
                get: { editingReminder != nil },
                set: { if !$0 { editingReminder = nil } }
            ))
        }
        .onAppear {
            reminderManager.checkAuthorizationStatus()
        }
    }
}

// MARK: - 提醒行

struct ReminderRow: View {
    let reminder: MedicationReminder
    let onToggle: () -> Void
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(reminder.medicationName)
                        .font(.body.weight(.medium))
                        .foregroundStyle(reminder.isEnabled ? Color.textPrimary : Color.textTertiary)
                    
                    if reminder.dosage > 0 {
                        Text("\(DoseText.string(reminder.dosage)) \(reminder.unit)")
                            .font(.caption)
                            .foregroundStyle(Color.textSecondary)
                    }
                    
                    HStack(spacing: 8) {
                        HStack(spacing: 4) {
                            Image(systemName: "clock")
                                .font(.caption2)
                            Text(reminder.timeDescription)
                        }
                        
                        HStack(spacing: 4) {
                            Image(systemName: "repeat")
                                .font(.caption2)
                            Text(reminder.repeatDescription)
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(Color.textTertiary)
                }
                
                Spacer()
                
                Toggle("", isOn: Binding(
                    get: { reminder.isEnabled },
                    set: { _ in onToggle() }
                ))
                .labelsHidden()
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 添加提醒

struct AddReminderSheet: View {
    @Binding var isPresented: Bool
    @State private var reminderManager = MedicationReminderManager.shared
    
    @State private var medicationName = ""
    @State private var doseInput = ""
    @State private var unit = "mg"
    @State private var selectedTime = Date()
    @State private var times: [Date] = []
    @State private var weekdays: Set<Int> = []
    @State private var isEveryDay = true
    
    @Query(sort: \Medication.name) private var medications: [Medication]
    
    var body: some View {
        NavigationStack {
            Form {
                Section(Copy.text("med.info")) {
                    // 药物名称（可选择已有药物）
                    if !medications.isEmpty {
                        Picker(Copy.text("reminder.select"), selection: $medicationName) {
                            Text(Copy.text("reminder.manual")).tag("")
                            ForEach(medications, id: \.id) { medication in
                                Text(medication.name).tag(medication.name)
                            }
                        }
                    }
                    
                    if medicationName.isEmpty || medications.isEmpty {
                        TextField(Copy.text("med.name"), text: $medicationName)
                    }
                    
                    HStack {
                        Text(Copy.text("med.dose"))
                        Spacer()
                        TextField("0", text: $doseInput)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                        Text(unit)
                            .foregroundStyle(Color.textSecondary)
                    }
                }
                
                Section(Copy.text("reminder.times")) {
                    // 已添加的时间列表
                    ForEach(Array(times.enumerated()), id: \.offset) { index, time in
                        HStack {
                            Text(time.shortTime())
                            
                            Spacer()
                            
                            Button {
                                times.remove(at: index)
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .foregroundStyle(Color.statusDanger)
                            }
                        }
                    }
                    
                    // 添加时间
                    HStack {
                        DatePicker("", selection: $selectedTime, displayedComponents: .hourAndMinute)
                            .labelsHidden()
                        
                        Spacer()
                        
                        Button {
                            times.append(selectedTime)
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .foregroundStyle(Color.accentPrimary)
                        }
                    }
                }
                
                Section(Copy.text("reminder.repeat")) {
                    Toggle(Copy.text("reminder.daily"), isOn: $isEveryDay)
                    
                    if !isEveryDay {
                        let weekdayNames = WeekLayout.labels()
                        ForEach(WeekLayout.order(first: Calendar.current.firstWeekday), id: \.self) { day in
                            HStack {
                                Text(weekdayNames[day - 1])
                                Spacer()
                                if weekdays.contains(day) {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Color.accentPrimary)
                                }
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if weekdays.contains(day) {
                                    weekdays.remove(day)
                                } else {
                                    weekdays.insert(day)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle(Copy.text("reminder.add"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Copy.text("record.cancel")) {
                        isPresented = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.text("common.save")) {
                        saveReminder()
                    }
                    .disabled(medicationName.isEmpty || times.isEmpty || (!isEveryDay && weekdays.isEmpty) || DoseText.optionalDose(doseInput) == nil)
                }
            }
        }
        .onAppear {
            // 请求通知权限
            Task {
                await reminderManager.requestAuthorization()
            }
        }
    }
    
    private func saveReminder() {
        let reminder = MedicationReminder(
            medicationName: medicationName,
            dosage: DoseText.optionalDose(doseInput) ?? 0,
            unit: unit,
            times: times,
            weekdays: isEveryDay ? [] : Array(weekdays),
            isEnabled: true
        )
        reminderManager.addReminder(reminder)
        AppToastManager.shared.showSuccess(Copy.text("reminder.added"))
        isPresented = false
    }
}

// MARK: - 编辑提醒

struct EditReminderSheet: View {
    let reminder: MedicationReminder
    @Binding var isPresented: Bool
    @State private var reminderManager = MedicationReminderManager.shared
    
    @State private var medicationName: String
    @State private var doseInput: String
    @State private var unit: String
    @State private var times: [Date]
    @State private var weekdays: Set<Int>
    @State private var isEveryDay: Bool
    @State private var selectedTime = Date()
    
    init(reminder: MedicationReminder, isPresented: Binding<Bool>) {
        self.reminder = reminder
        self._isPresented = isPresented
        _medicationName = State(initialValue: reminder.medicationName)
        _doseInput = State(initialValue: reminder.dosage == 0 ? "" : DoseText.string(reminder.dosage))
        _unit = State(initialValue: reminder.unit)
        _times = State(initialValue: reminder.times)
        _weekdays = State(initialValue: Set(reminder.weekdays))
        _isEveryDay = State(initialValue: reminder.weekdays.isEmpty)
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section(Copy.text("med.info")) {
                    TextField(Copy.text("med.name"), text: $medicationName)
                    
                    HStack {
                        Text(Copy.text("med.dose"))
                        Spacer()
                        TextField("0", text: $doseInput)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                        Text(unit)
                            .foregroundStyle(Color.textSecondary)
                    }
                }
                
                Section(Copy.text("reminder.times")) {
                    ForEach(Array(times.enumerated()), id: \.offset) { index, time in
                        HStack {
                            Text(time.shortTime())
                            
                            Spacer()
                            
                            Button {
                                times.remove(at: index)
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .foregroundStyle(Color.statusDanger)
                            }
                        }
                    }
                    
                    HStack {
                        DatePicker("", selection: $selectedTime, displayedComponents: .hourAndMinute)
                            .labelsHidden()
                        
                        Spacer()
                        
                        Button {
                            times.append(selectedTime)
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .foregroundStyle(Color.accentPrimary)
                        }
                    }
                }
                
                Section(Copy.text("reminder.repeat")) {
                    Toggle(Copy.text("reminder.daily"), isOn: $isEveryDay)
                    
                    if !isEveryDay {
                        let weekdayNames = WeekLayout.labels()
                        ForEach(WeekLayout.order(first: Calendar.current.firstWeekday), id: \.self) { day in
                            HStack {
                                Text(weekdayNames[day - 1])
                                Spacer()
                                if weekdays.contains(day) {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Color.accentPrimary)
                                }
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if weekdays.contains(day) {
                                    weekdays.remove(day)
                                } else {
                                    weekdays.insert(day)
                                }
                            }
                        }
                    }
                }
                
                Section {
                    Button(Copy.text("reminder.delete"), role: .destructive) {
                        reminderManager.removeReminder(reminder)
                        AppToastManager.shared.showSuccess(Copy.text("reminder.removed"))
                        isPresented = false
                    }
                }
            }
            .navigationTitle(Copy.text("reminder.edit"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Copy.text("record.cancel")) {
                        isPresented = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.text("common.save")) {
                        saveChanges()
                    }
                    .disabled(medicationName.isEmpty || times.isEmpty || (!isEveryDay && weekdays.isEmpty) || DoseText.optionalDose(doseInput) == nil)
                }
            }
        }
    }
    
    private func saveChanges() {
        var updated = reminder
        updated.medicationName = medicationName
        updated.dosage = DoseText.optionalDose(doseInput) ?? 0
        updated.unit = unit
        updated.times = times
        updated.weekdays = isEveryDay ? [] : Array(weekdays)
        reminderManager.updateReminder(updated)
        AppToastManager.shared.showSuccess(Copy.text("reminder.updated"))
        isPresented = false
    }
}

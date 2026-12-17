//
//  AddHealthEventView.swift
//  migraine_note
//
//  Created by AI Assistant on 2026/2/5.
//  健康事件记录表单
//

import SwiftUI
import SwiftData

struct AddHealthEventView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @State private var eventType: HealthEventType = .medication
    @State private var eventDate: Date = Date()
    @State private var notes: String = ""
    
    // 用药事件 - 使用 ViewModel 管理
    @State private var medicationViewModel: HealthEventMedicationViewModel?
    @State private var showMedicationSheet = false
    
    // 中医治疗字段
    @State private var tcmTreatmentType: String = TCMTreatmentType.acupuncture.rawValue
    @State private var customTcmType: String = ""
    @State private var tcmDuration: Double = 30 // 默认30分钟
    
    // 手术事件字段
    @State private var surgeryName: String = ""
    @State private var hospitalName: String = ""
    @State private var doctorName: String = ""
    
    @Query(sort: \Medication.name) private var allMedications: [Medication]
    
    var body: some View {
        NavigationStack {
            Form {
                // 事件类型选择
                Section {
                    Picker(Copy.text("event.type"), selection: $eventType) {
                        ForEach(HealthEventType.allCases, id: \.self) { type in
                            Text(type.localizedName).tag(type)
                        }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text(Copy.text("event.select"))
                }
                
                // 日期时间
                Section {
                    DatePicker(Copy.text("event.date"), selection: $eventDate, displayedComponents: [.date, .hourAndMinute])
                } header: {
                    Text(Copy.text("event.time"))
                }
                
                // 根据事件类型显示不同的表单
                switch eventType {
                case .medication:
                    medicationEventSection
                case .tcmTreatment:
                    tcmTreatmentSection
                case .surgery:
                    surgerySection
                }
                
                // 备注（所有类型通用）
                Section {
                    TextField(Copy.text("event.notes"), text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                } header: {
                    Text(Copy.text("detail.notes"))
                }
            }
            .navigationTitle(Copy.text("event.add"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Copy.text("record.cancel")) {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.text("common.save")) {
                        saveHealthEvent()
                    }
                    .disabled(!canSave)
                }
            }
            .sheet(isPresented: $showMedicationSheet) {
                if let viewModel = medicationViewModel {
                    UnifiedMedicationInputSheet(
                        viewModel: viewModel,
                        isPresented: $showMedicationSheet
                    )
                }
            }
            .onAppear {
                if medicationViewModel == nil {
                    medicationViewModel = HealthEventMedicationViewModel(modelContext: modelContext)
                }
            }
        }
    }
    
    // MARK: - 用药事件表单
    
    private var medicationEventSection: some View {
        Group {
            Section {
                // 添加药物按钮
                Button {
                    showMedicationSheet = true
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "plus.circle.fill")
                            .foregroundStyle(Color.accentPrimary)
                            .font(.title3)
                        Text(Copy.text("record.addMedication"))
                            .foregroundStyle(Color.textPrimary)
                        Spacer()
                    }
                }
                
                // 已添加的药物列表
                if let viewModel = medicationViewModel, !viewModel.selectedMedications.isEmpty {
                    ForEach(Array(viewModel.selectedMedications.enumerated()), id: \.offset) { index, medInfo in
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(medInfo.medication?.name ?? medInfo.customName ?? Copy.text("med.unknown"))
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(Color.textPrimary)
                                Text("\(DoseText.string(medInfo.dosage))\(medInfo.unit) - \(medInfo.timeTaken.shortTime())")
                                    .font(.caption)
                                    .foregroundStyle(Color.textSecondary)
                            }
                            Spacer()
                            Button {
                                viewModel.removeMedication(at: index)
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .foregroundStyle(Color.statusError)
                            }
                        }
                    }
                }
            } header: {
                Text(Copy.text("med.info"))
            } footer: {
                if let viewModel = medicationViewModel, !viewModel.selectedMedications.isEmpty {
                    Text(Copy.format("event.meds", Int64(viewModel.selectedMedications.count)))
                        .foregroundStyle(Color.textSecondary)
                }
            }
        }
    }
    
    // MARK: - 中医治疗表单
    
    private var tcmTreatmentSection: some View {
        Group {
            Section {
                Picker(Copy.text("event.treatment"), selection: $tcmTreatmentType) {
                    ForEach(TCMTreatmentType.allCases, id: \.rawValue) { type in
                        Text(type.localizedName).tag(type.rawValue)
                    }
                }
                
                // 如果选择了"其他"，显示自定义输入
                if tcmTreatmentType == TCMTreatmentType.other.rawValue {
                    TextField(Copy.text("event.enter"), text: $customTcmType)
                }
            } header: {
                Text(Copy.text("event.treatment"))
            }
            
            Section {
                HStack {
                    Text(Copy.text("event.duration"))
                    Spacer()
                    Text(Copy.counted("unit.minutes", Int(tcmDuration)))
                        .foregroundStyle(Color.textSecondary)
                }
                
                Slider(value: $tcmDuration, in: 5...120, step: 5)
            } header: {
                Text(Copy.text("event.durationOptional"))
            }
        }
    }
    
    // MARK: - 手术事件表单
    
    private var surgerySection: some View {
        Group {
            Section {
                TextField(Copy.text("event.procedure"), text: $surgeryName)
            } header: {
                Text(Copy.text("event.surgery"))
            }
            
            Section {
                TextField(Copy.text("event.hospitalPrompt"), text: $hospitalName)
                TextField(Copy.text("event.doctorPrompt"), text: $doctorName)
            } header: {
                Text(Copy.text("event.provider"))
            }
        }
    }
    
    // MARK: - 验证和保存
    
    private var canSave: Bool {
        switch eventType {
        case .medication:
            // 需要至少添加一种药物
            return medicationViewModel?.selectedMedications.isEmpty == false
        case .tcmTreatment:
            // 需要有治疗类型
            if tcmTreatmentType == TCMTreatmentType.other.rawValue {
                return !customTcmType.trimmingCharacters(in: .whitespaces).isEmpty
            }
            return true
        case .surgery:
            // 需要有手术名称
            return !surgeryName.trimmingCharacters(in: .whitespaces).isEmpty
        }
    }
    
    private func saveHealthEvent() {
        let event = HealthEvent(eventType: eventType, eventDate: eventDate)
        event.notes = notes.isEmpty ? nil : notes
        
        switch eventType {
        case .medication:
            // 创建多个用药记录
            guard let viewModel = medicationViewModel else { return }
            
            for medInfo in viewModel.selectedMedications {
                let medLog = MedicationLog(
                    dosage: medInfo.dosage,
                    timeTaken: medInfo.timeTaken
                )
                medLog.medication = medInfo.medication
                medLog.medicationName = medInfo.customName
                medLog.unit = medInfo.unit
                
                modelContext.insert(medLog)
                event.medicationLogs.append(medLog)
            }
            
        case .tcmTreatment:
            event.tcmTreatmentType = tcmTreatmentType == TCMTreatmentType.other.rawValue ? customTcmType : tcmTreatmentType
            event.tcmDuration = tcmDuration * 60 // 转换为秒
            
        case .surgery:
            event.surgeryName = surgeryName
            event.hospitalName = hospitalName.isEmpty ? nil : hospitalName
            event.doctorName = doctorName.isEmpty ? nil : doctorName
        }
        
        modelContext.insert(event)
        
        do {
            try modelContext.save()
            dismiss()
        } catch {
            print("保存健康事件失败: \(error)")
        }
    }
}

#Preview {
    AddHealthEventView()
        .modelContainer(for: [HealthEvent.self, Medication.self], inMemory: true)
}

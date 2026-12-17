//
//  HealthEventDetailView.swift
//  migraine_note
//
//  Created by AI Assistant on 2026/2/5.
//  健康事件详情视图
//

import SwiftUI
import SwiftData

struct HealthEventDetailView: View {
    @Environment(\.dismiss) private var dismiss
    let event: HealthEvent
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // 事件类型和日期
                    headerCard
                    
                    // 详细信息
                    switch event.eventType {
                    case .medication:
                        medicationDetailCard
                    case .tcmTreatment:
                        tcmTreatmentDetailCard
                    case .surgery:
                        surgeryDetailCard
                    }
                    
                    // 备注
                    if let notes = event.notes, !notes.isEmpty {
                        notesCard
                    }
                    
                    Spacer()
                }
                .padding(16)
            }
            .background(Color.backgroundPrimary.ignoresSafeArea())
            .navigationTitle(Copy.text("event.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.text("common.done")) {
                        dismiss()
                    }
                }
            }
        }
    }
    
    // MARK: - Header Card
    
    private var headerCard: some View {
        EmotionalCard(style: .elevated) {
            VStack(spacing: 16) {
                // 事件类型图标
                Image(systemName: event.eventType.icon)
                    .font(.system(size: 48))
                    .foregroundStyle(eventColor)
                    .frame(width: 80, height: 80)
                    .background(eventColor.opacity(0.15))
                    .clipShape(Circle())
                
                // 事件类型
                Text(event.eventType.localizedName)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Color.textPrimary)
                
                // 日期时间
                VStack(spacing: 4) {
                    Text(event.eventDate.fullDate())
                        .font(.body)
                        .foregroundStyle(Color.textSecondary)
                    
                    Text(event.eventDate.shortTime())
                        .font(.subheadline)
                        .foregroundStyle(Color.textTertiary)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }
    }
    
    // MARK: - Medication Detail
    
    private var medicationDetailCard: some View {
        EmotionalCard(style: .default) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "pills.fill")
                        .foregroundStyle(Color.accentPrimary)
                    Text(Copy.text("event.details"))
                        .font(.headline)
                }
                
                Divider()
                
                if event.medicationLogs.isEmpty {
                    Text(Copy.text("event.missing"))
                        .font(.subheadline)
                        .foregroundStyle(Color.textTertiary)
                } else {
                    VStack(spacing: 16) {
                        ForEach(Array(event.medicationLogs.enumerated()), id: \.offset) { index, medLog in
                            VStack(spacing: 12) {
                                if event.medicationLogs.count > 1 {
                                    HStack {
                                        Text(Copy.format("event.medicationIndex", Int64(index + 1)))
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(Color.textSecondary)
                                        Spacer()
                                    }
                                }
                                
                                InfoRow(label: Copy.text("med.name"), value: medLog.localizedName())
                                InfoRow(label: Copy.text("med.dose"), value: medLog.localizedDosageString)
                                InfoRow(label: Copy.text("med.when"), value: medLog.timeTaken.shortTime())
                                
                                if let medication = medLog.medication {
                                    InfoRow(label: Copy.text("event.category"), value: medication.category.localizedName)
                                }
                            }
                            
                            if index < event.medicationLogs.count - 1 {
                                Divider()
                            }
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - TCM Treatment Detail
    
    private var tcmTreatmentDetailCard: some View {
        EmotionalCard(style: .default) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "leaf.fill")
                        .foregroundStyle(Color.statusSuccess)
                    Text(Copy.text("event.treatmentInfo"))
                        .font(.headline)
                }
                
                Divider()
                
                VStack(spacing: 12) {
                    if let type = event.tcmTreatmentType {
                        InfoRow(label: Copy.text("event.treatment"), value: type)
                    }
                    
                    if let duration = event.tcmDuration, duration > 0 {
                        let minutes = Int(duration / 60)
                        InfoRow(label: Copy.text("event.duration"), value: Copy.counted("unit.minutes", minutes))
                    }
                }
            }
        }
    }
    
    // MARK: - Surgery Detail
    
    private var surgeryDetailCard: some View {
        EmotionalCard(style: .default) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "cross.case.fill")
                        .foregroundStyle(Color.statusInfo)
                    Text(Copy.text("event.surgery"))
                        .font(.headline)
                }
                
                Divider()
                
                VStack(spacing: 12) {
                    if let name = event.surgeryName {
                        InfoRow(label: Copy.text("event.procedure"), value: name)
                    }
                    
                    if let hospital = event.hospitalName {
                        InfoRow(label: Copy.text("event.hospital"), value: hospital)
                    }
                    
                    if let doctor = event.doctorName {
                        InfoRow(label: Copy.text("event.doctor"), value: doctor)
                    }
                }
            }
        }
    }
    
    // MARK: - Notes Card
    
    private var notesCard: some View {
        EmotionalCard(style: .default) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "note.text")
                        .foregroundStyle(Color.accentSecondary)
                    Text(Copy.text("detail.notes"))
                        .font(.headline)
                }
                
                Divider()
                
                Text(event.notes ?? "")
                    .font(.body)
                    .foregroundStyle(Color.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
    
    // MARK: - Helpers
    
    private var eventColor: Color {
        switch event.eventType {
        case .medication:
            return Color.accentPrimary
        case .tcmTreatment:
            return Color.statusSuccess
        case .surgery:
            return Color.statusInfo
        }
    }
}

#Preview {
    let event = HealthEvent(eventType: .medication)
    event.notes = "测试备注"
    
    return HealthEventDetailView(event: event)
}

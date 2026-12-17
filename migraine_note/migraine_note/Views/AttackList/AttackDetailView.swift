//
//  AttackDetailView.swift
//  migraine_note
//
//  Created on 2026-02-01.
//  发作记录详情页面
//

import SwiftUI
import SwiftData

struct AttackDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var allLabels: [CustomLabelConfig]
    private var display: LabelDisplay { LabelDisplay(allLabels) }
    
    let attack: AttackRecord
    
    @State private var showingEditSheet = false
    @State private var showingDeleteAlert = false
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color.journalCanvas.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: AppSpacing.large) {
                        // 顶部卡片：疼痛概览
                        painOverviewCard
                        
                        // 时间信息
                        timeDetailCard
                        
                        if !attack.painLocations.isEmpty || !attack.painQuality.isEmpty {
                            painDetailsCard
                        }
                        
                        // 症状和先兆
                        if !attack.symptoms.isEmpty || attack.hasAura {
                            symptomsCard
                        }
                        
                        // 诱因
                        if !attack.triggers.isEmpty {
                            triggersCard
                        }
                        
                        // 用药记录
                        if !attack.medicationLogs.isEmpty {
                            medicationsCard
                        }
                        
                        // 非药物干预
                        if !attack.nonPharmInterventionNames.isEmpty {
                            nonPharmInterventionsCard
                        }
                        
                        // 天气信息
                        if let weather = attack.weatherSnapshot {
                            weatherCard(weather)
                        }
                        
                        // 备注
                        if let notes = attack.notes, !notes.isEmpty {
                            notesCard(notes)
                        }
                    }
                    .padding(AppSpacing.medium)
                }
            }
            .navigationTitle(Copy.text("detail.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(Copy.text("common.close")) {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            showingEditSheet = true
                        } label: {
                            Label(Copy.text("detail.edit"), systemImage: "pencil")
                        }
                        
                        Button(role: .destructive) {
                            showingDeleteAlert = true
                        } label: {
                            Label(Copy.text("common.delete"), systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .accessibilityLabel(Copy.text("detail.more"))
                }
            }
            .alert(Copy.text("detail.delete"), isPresented: $showingDeleteAlert) {
                Button(Copy.text("record.cancel"), role: .cancel) { }
                Button(Copy.text("common.delete"), role: .destructive) {
                    deleteAttack()
                }
            } message: {
                Text(Copy.text("detail.confirm"))
            }
            .sheet(isPresented: $showingEditSheet) {
                EditAttackView(attack: attack, modelContext: modelContext)
            }
        }
    }
    
    // MARK: - Pain Overview Card
    
    private var painOverviewCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            if attack.painIntensity > 0 {
                JournalMetric(title: Copy.text("record.score"), value: "\(attack.painIntensity)", unit: "/10", icon: "waveform.path.ecg")
            } else {
                Label(Copy.text("record.missingScore"), systemImage: "timer").font(.headline)
                Text(Copy.text("detail.timerOnly"))
                    .foregroundStyle(Color.journalMuted)
            }
            TimelineView(.periodic(from: .now, by: 60)) { _ in
                JournalMetric(title: attack.isOngoing ? Copy.text("detail.elapsed") : Copy.text("detail.duration"),
                              value: formattedDuration, icon: "clock")
            }
            Button {
                showingEditSheet = true
            } label: {
                Label(attack.painIntensity == 0 ? Copy.text("home.complete") : Copy.text("record.editTitle"), systemImage: "square.and.pencil")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.bordered)
            .tint(Color.journalTint)
            .accessibilityIdentifier("detail.edit")
        }
        .journalPanel()
    }

    // MARK: - Time Info Card
    
    private var timeDetailCard: some View {
        DetailCard(title: Copy.text("detail.time"), icon: "clock") {
            VStack(spacing: AppSpacing.small) {
                InfoRow(label: Copy.text("record.startTime"), value: attack.startTime.fullDateTime())
                
                if let endTime = attack.endTime {
                    InfoRow(label: Copy.text("record.endTime"), value: endTime.fullDateTime())
                } else {
                    InfoRow(label: Copy.text("detail.state"), value: Copy.text("record.ongoing"), valueColor: AppColors.warning)
                }
            }
        }
    }
    
    // MARK: - Pain Details Card
    
    private var painDetailsCard: some View {
        DetailCard(title: Copy.text("detail.pain"), icon: "exclamationmark.circle") {
            VStack(alignment: .leading, spacing: 12) {
                if !attack.painLocations.isEmpty {
                    Text("\(Copy.text("detail.location")) · \(attack.painLocations.map { $0.localizedName() }.formatted(.list(type: .and)))")
                }
                if !attack.painQuality.isEmpty {
                    Text("\(Copy.text("detail.quality")) · \(attack.painQuality.map { display.name($0, in: .painQuality) }.formatted(.list(type: .and)))")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Symptoms Card
    
    private var symptomsCard: some View {
        DetailCard(title: Copy.text("detail.symptoms"), icon: "waveform.path.ecg") {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                // 先兆
                if attack.hasAura {
                    HStack {
                        Image(systemName: "sparkles")
                            .foregroundStyle(AppColors.warning)
                        Text(Copy.text("detail.hasAura"))
                            .appFont(.body)
                            .foregroundStyle(AppColors.textPrimary)
                        Spacer()
                    }
                    .padding(.vertical, 6)
                    .padding(.horizontal, 12)
                    .background(AppColors.warning.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusSmall))
                }
                
                // 症状列表
                if !attack.symptoms.isEmpty {
                    ForEach(attack.symptoms) { symptom in
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(AppColors.success)
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text(display.name(symptom.name, in: .symptom))
                                    .appFont(.body)
                                    .foregroundStyle(AppColors.textPrimary)
                                
                                if let description = symptom.symptomDescription, !description.isEmpty {
                                    Text(description)
                                        .appFont(.caption)
                                        .foregroundStyle(AppColors.textSecondary)
                                }
                                
                                Text(symptom.category.localizedName)
                                    .appFont(.caption)
                                    .foregroundStyle(AppColors.textTertiary)
                            }
                            
                            Spacer()
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
    }
    
    // MARK: - Triggers Card
    
    private var triggersCard: some View {
        DetailCard(title: Copy.text("detail.triggers"), icon: "exclamationmark.triangle") {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(attack.triggers) { trigger in
                    HStack(spacing: 6) {
                        Image(systemName: trigger.category.systemImage)
                            .font(.caption)
                        Text(display.name(trigger.name, in: .trigger))
                            .appFont(.body)
                    }
                    .foregroundStyle(AppColors.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(AppColors.warning.opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusSmall))
                }
            }
        }
    }
    
    // MARK: - Medications Card
    
    private var medicationsCard: some View {
        DetailCard(title: Copy.text("record.medications"), icon: "pills.fill") {
            VStack(spacing: AppSpacing.small) {
                ForEach(attack.medicationLogs) { log in
                    MedicationLogRowView(log: log)
                }
            }
        }
    }
    
    // MARK: - Non-Pharm Interventions Card
    
    private var nonPharmInterventionsCard: some View {
        DetailCard(title: Copy.text("record.intervention"), icon: "leaf.fill") {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(attack.nonPharmInterventionNames, id: \.self) { intervention in
                    Text(display.name(intervention, in: .intervention))
                        .appFont(.body)
                        .foregroundStyle(AppColors.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(AppColors.success.opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusSmall))
                }
            }
        }
    }
    
    // MARK: - Weather Card
    
    private func weatherCard(_ weather: WeatherSnapshot) -> some View {
        DetailCard(title: Copy.text("detail.weather"), icon: "cloud.sun") {
            VStack(spacing: AppSpacing.medium) {
                // 顶部：温度和天气状况
                HStack(spacing: AppSpacing.medium) {
                    // 温度显示
                    VStack(spacing: 4) {
                        Text("\(Int(weather.temperature))°C")
                            .font(.system(size: 48, weight: .bold))
                            .foregroundStyle(AppColors.primary)
                        
                        if !weather.condition.isEmpty {
                            Text(WeatherSnapshot.conditionName(weather.condition))
                                .appFont(.caption)
                                .foregroundStyle(AppColors.textSecondary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    
                    Divider()
                        .frame(height: 60)
                    
                    // 位置和时间
                    VStack(alignment: .leading, spacing: 4) {
                        if !weather.location.isEmpty {
                            HStack(spacing: 4) {
                                Image(systemName: "location.fill")
                                    .font(.caption)
                                Text(weather.location)
                                    .appFont(.body)
                            }
                            .foregroundStyle(AppColors.textPrimary)
                        }
                        
                        HStack(spacing: 4) {
                            Image(systemName: "clock")
                                .font(.caption)
                            Text(weather.timestamp.shortTime())
                                .appFont(.caption)
                        }
                        .foregroundStyle(AppColors.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                
                Divider()
                
                // 详细数据网格
                VStack(spacing: 8) {
                    HStack(spacing: 12) {
                        WeatherDetailBox(
                            icon: "gauge.high",
                            label: Copy.text("weather.pressure"),
                            value: String(format: "%.0f", weather.pressure),
                            unit: "hPa",
                            trend: weather.pressureTrend
                        )
                        
                        WeatherDetailBox(
                            icon: "humidity",
                            label: Copy.text("weather.humidity"),
                            value: String(format: "%.0f", weather.humidity),
                            unit: "%"
                        )
                    }
                    
                    HStack(spacing: 12) {
                        WeatherDetailBox(
                            icon: "wind",
                            label: Copy.text("detail.wind"),
                            value: String(format: "%.1f", weather.windSpeed),
                            unit: "m/s"
                        )
                        
                        WeatherDetailBox(
                            icon: weather.isHighRisk ? "exclamationmark.triangle.fill" : "checkmark.shield.fill",
                            label: Copy.text("detail.attention"),
                            value: weather.isHighRisk ? Copy.text("detail.yes") : Copy.text("detail.no"),
                            unit: "",
                            isWarning: weather.isHighRisk
                        )
                    }
                }
                
                // 天气提示（如果有）
                if !weather.warnings.isEmpty {
                    Divider()
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Text(Copy.text("detail.weatherNote"))
                            .appFont(.subheadline)
                            .foregroundStyle(AppColors.warning)
                            .fontWeight(.semibold)
                        
                        ForEach(weather.warnings, id: \.self) { warning in
                            HStack(spacing: 8) {
                                Image(systemName: "exclamationmark.circle.fill")
                                    .font(.caption)
                                    .foregroundStyle(AppColors.warning)
                                Text(warning)
                                    .appFont(.caption)
                                    .foregroundStyle(AppColors.textSecondary)
                                Spacer()
                            }
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(AppColors.warning.opacity(0.1))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                    }
                }
                
                // Apple Weather 归属信息
                if !weather.isManuallyEdited {
                    Divider()
                    WeatherAttribution(style: .compact)
                        .padding(.top, 4)
                }
            }
        }
    }
    
    // MARK: - Notes Card
    
    private func notesCard(_ notes: String) -> some View {
        DetailCard(title: Copy.text("record.notes"), icon: "note.text") {
            Text(notes)
                .appFont(.body)
                .foregroundStyle(AppColors.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    
    // MARK: - Computed Properties
    
    private var formattedDuration: String {
        let duration = attack.durationOrElapsed
        guard duration >= 60 else { return Copy.text("home.lessThanMinute") }
        let hours = Int(duration / 3600)
        let minutes = Int((duration.truncatingRemainder(dividingBy: 3600)) / 60)
        
        if hours > 0 {
            return Copy.format("detail.hoursAndMinutes", Int64(hours), Int64(minutes))
        } else {
            return Copy.counted("unit.minutes", minutes)
        }
    }
    
    // MARK: - Actions
    
    private func deleteAttack() {
        modelContext.delete(attack)
        try? modelContext.save()
        dismiss()
    }
}

// MARK: - Supporting Views

struct InfoRow: View {
    let label: String
    let value: String
    var valueColor: Color = AppColors.textPrimary
    
    var body: some View {
        HStack {
            Text(label)
                .appFont(.body)
                .foregroundStyle(AppColors.textSecondary)
            Spacer()
            Text(value)
                .appFont(.body)
                .foregroundStyle(valueColor)
        }
    }
}

struct MedicationLogRowView: View {
    let log: MedicationLog
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(log.localizedName())
                    .appFont(.body)
                    .foregroundStyle(AppColors.textPrimary)
                    .fontWeight(.medium)
                
                Spacer()
                
                Text(log.takenAt.shortTime())
                    .appFont(.caption)
                    .foregroundStyle(AppColors.textSecondary)
            }
            
            HStack {
                if let medication = log.medication {
                    Label(medication.category.localizedName, systemImage: "pills")
                        .appFont(.caption)
                        .foregroundStyle(AppColors.textSecondary)
                } else {
                    Label(Copy.text("detail.unknown"), systemImage: "pills")
                        .appFont(.caption)
                        .foregroundStyle(AppColors.textSecondary)
                }
                
                Spacer()
                
                Text(log.localizedDosageString)
                    .appFont(.caption)
                    .foregroundStyle(AppColors.textSecondary)
            }
            
            // 疗效评估
            if let effectiveness = log.effectiveness {
                HStack {
                    Image(systemName: "star.fill")
                        .foregroundStyle(effectivenessColor(effectiveness))
                    Text(effectiveness.localizedName)
                        .appFont(.caption)
                        .foregroundStyle(effectivenessColor(effectiveness))
                }
            }
        }
        .padding(AppSpacing.small)
        .background(AppColors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: AppSpacing.cornerRadiusSmall))
    }
    
    private func effectivenessColor(_ effectiveness: MedicationLog.Effectiveness) -> Color {
        switch effectiveness {
        case .excellent, .good:
            return AppColors.success
        case .moderate:
            return AppColors.warning
        case .poor, .none:
            return AppColors.error
        }
    }
}

struct WeatherDetailBox: View {
    let icon: String
    let label: String
    let value: String
    let unit: String
    var trend: PressureTrend?
    var isWarning: Bool = false
    
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(isWarning ? AppColors.warning : AppColors.primary)
            
            VStack(spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(value)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(AppColors.textPrimary)
                    
                    if !unit.isEmpty {
                        Text(unit)
                            .appFont(.caption)
                            .foregroundStyle(AppColors.textSecondary)
                    }
                    
                    if let trend = trend {
                        Image(systemName: trend.icon)
                            .font(.caption)
                            .foregroundStyle(trendColor(for: trend))
                    }
                }
                
                Text(label)
                    .appFont(.caption)
                    .foregroundStyle(AppColors.textTertiary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(AppColors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
    
    private func trendColor(for trend: PressureTrend) -> Color {
        switch trend {
        case .rising:
            return AppColors.success
        case .falling:
            return AppColors.warning
        case .steady:
            return AppColors.textSecondary
        }
    }
}

#Preview {
    AttackDetailView(attack: {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: AttackRecord.self, configurations: config)
        
        // 创建示例数据
        let attack = AttackRecord(startTime: Date().addingTimeInterval(-7200))
        attack.endTime = Date()
        attack.painIntensity = 7
        attack.setPainLocations([.forehead, .leftTemple])
        attack.hasAura = true
        
        container.mainContext.insert(attack)
        
        return attack
    }())
}

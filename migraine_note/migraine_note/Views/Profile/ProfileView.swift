//
//  ProfileView.swift
//  migraine_note
//
//  Created by AI Assistant on 2026/2/2.
//

import SwiftUI
import SwiftData

/// 我的页面 - 整合药箱管理和设置功能
struct ProfileView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(ThemeManager.self) private var themeManager
    @Query private var medications: [Medication]
    @Query private var profiles: [UserProfile]
    // 移除了 @Query 全量加载 attacks/healthEvents/medicationLogs
    // 改为按需查询当月数据，大幅降低内存占用
    
    /// 使用单例，避免多个实例重复注册通知观察者
    private var cloudKitManager: CloudKitManager { CloudKitManager.shared }
    @State private var premiumManager = PremiumManager.shared
    @State private var showResetDataConfirm = false
    @State private var showClearDataSuccess = false
    @State private var deleteConfirmText = ""
    @State private var isClearingData = false
    @State private var cachedMonthlyMedDays: Int = 0
    @State private var showSubscription = false
    
    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        UserProfileEditView()
                    } label: {
                        profileLabel(profiles.first?.name?.isEmpty == false ? profiles.first?.name ?? Copy.text("profile.details") : Copy.text("profile.details"),
                                     detail: Copy.text("profile.info"), icon: "person.crop.circle", color: .journalTint)
                    }
                    if premiumManager.isPremium {
                        profileLabel(Copy.text("premium.paid"), detail: premiumManager.statusDescription, icon: "checkmark.seal", color: .indigo)
                    } else {
                        Button { showSubscription = true } label: {
                            HStack {
                                profileLabel(Copy.text("premium.title"), detail: Copy.text("profile.buy"), icon: "crown", color: .indigo)
                                Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(Color.secondary)
                            }
                        }
                        .accessibilityIdentifier("profile.upgrade")
                    }
                }
                Section(Copy.text("profile.reportSection", in: .current)) {
                    NavigationLink {
                        SampleReportView()
                    } label: {
                        profileLabel(Copy.text("sample.open", in: .current),
                                     detail: Copy.text("profile.sampleDetail", in: .current),
                                     icon: "doc.text.magnifyingglass")
                    }
                    .accessibilityIdentifier("profile.sampleReport")
                    NavigationLink {
                        PersonalDataExportView()
                    } label: {
                        profileLabel(Copy.text("export.mine"), detail: Copy.text("profile.formats"), icon: "square.and.arrow.up", premium: true)
                    }
                    .accessibilityIdentifier("profile.personalExport")
                }
                Section(Copy.text("profile.med")) {
                    NavigationLink {
                        MedicationListView()
                    } label: {
                        profileLabel(Copy.text("profile.cabinet"), detail: medicationSummary, icon: "pills", color: .blue)
                    }
                    if mohRisk != .none {
                        Label(mohRiskMessage, systemImage: "info.circle")
                            .font(.footnote)
                            .foregroundStyle(Color.journalMuted)
                    }
                    NavigationLink {
                        MedicationReminderView().premiumGated(feature: .medicationReminder)
                    } label: {
                        profileLabel(Copy.text("reminder.title"), icon: "bell", color: .blue, premium: true)
                    }
                }
                Section(Copy.text("profile.preferences")) {
                    NavigationLink { ThemeSettingsView() } label: {
                        profileLabel(Copy.text("profile.theme"), detail: themeManager.currentTheme.localizedName, icon: "circle.lefthalf.filled", color: .indigo)
                    }
                    NavigationLink { FeatureSettingsView() } label: {
                        profileLabel(Copy.text("profile.custom"), icon: "slider.horizontal.3", color: .indigo)
                    }
                    NavigationLink {
                        LanguageSettingsView()
                    } label: {
                        profileLabel(Copy.text("settings.language", in: .current),
                                     detail: AppLanguage.current.menuName,
                                     icon: "globe", color: .indigo)
                    }
                    .accessibilityIdentifier("profile.languageSettings")
                    NavigationLink { LabelManagementView().premiumGated(feature: .customLabels) } label: {
                        profileLabel(Copy.text("profile.manage"), icon: "tag", color: .indigo, premium: true)
                    }
                }
                Section(Copy.text("profile.privacy")) {
                    NavigationLink { HealthDataSettingsView() } label: {
                        profileLabel(Copy.text("profile.health"), detail: Copy.text("profile.compare"), icon: "heart", color: .pink)
                    }
                    .accessibilityIdentifier("profile.health")
                    NavigationLink { LocationSettingsView() } label: {
                        profileLabel(Copy.text("profile.location"), detail: Copy.text("profile.weather"), icon: "location", color: .blue)
                    }
                    .accessibilityIdentifier("profile.location")
                    NavigationLink { CloudSyncSettingsView().premiumGated(feature: .iCloudSync) } label: {
                        profileLabel(Copy.text("premium.sync"), icon: "icloud", color: .blue, premium: true)
                    }
                }
                Section {
                    NavigationLink { AboutView() } label: {
                        profileLabel(Copy.text("profile.about"), icon: "info.circle", color: .secondary)
                    }
                }
                Section {
                    Button(role: .destructive) {
                        deleteConfirmText = ""
                        showResetDataConfirm = true
                    } label: {
                        Label(Copy.text("profile.reset"), systemImage: "trash").frame(minHeight: 44)
                    }
                    .disabled(isClearingData)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(Copy.text("nav.profile", in: .current))
            .sheet(isPresented: $showSubscription) { SubscriptionView() }
        }
        .onAppear {
            cloudKitManager.checkICloudStatus()
            loadMonthlyMedicationDays()
        }
        .alert(Copy.text("profile.reset"), isPresented: $showResetDataConfirm) {
            TextField(Copy.text("profile.delete"), text: $deleteConfirmText)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            Button(Copy.text("record.cancel"), role: .cancel) {
                deleteConfirmText = ""
            }
            Button(Copy.text("profile.resetAction"), role: .destructive) {
                if deleteConfirmText.lowercased() == "delete" {
                    performResetAllData()
                }
                deleteConfirmText = ""
            }
        } message: {
            Text("profile.confirm")
        }
        .alert(Copy.text("profile.resetDone"), isPresented: $showClearDataSuccess) {
            Button(Copy.text("common.confirm"), role: .cancel) { }
        } message: {
            Text(Copy.text("profile.resetInfo"))
        }
    }
    
    // MARK: - 设置项
    
    private var medicationSummary: String {
        let summary = Copy.format("profile.summary", Int64(medications.count), Int64(monthlyMedicationDays))
        guard lowInventoryCount > 0 else { return summary }
        return summary + " · " + Copy.format("profile.low", Int64(lowInventoryCount))
    }

    private func profileLabel(_ title: String, detail: String? = nil, icon: String,
                              color: Color = .journalTint, premium: Bool = false) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body.weight(.medium))
                .foregroundStyle(color)
                .frame(width: 36, height: 36)
                .background(color.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.body.weight(.medium)).foregroundStyle(Color.textPrimary)
                if let detail {
                    Text(detail).font(.subheadline).foregroundStyle(Color.journalMuted)
                }
            }
            if premium && !premiumManager.isPremium {
                Spacer(minLength: 4)
                Image(systemName: "lock").font(.footnote).foregroundStyle(Color.journalMuted)
                    .accessibilityLabel(Copy.text("profile.lock"))
            }
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }

    private func performResetAllData() {
        isClearingData = true
        
        do {
            // 1. 删除子实体（避免级联问题）
            try modelContext.delete(model: Symptom.self)
            try modelContext.delete(model: Trigger.self)
            try modelContext.delete(model: WeatherSnapshot.self)
            try modelContext.delete(model: MedicationLog.self)
            
            // 2. 删除主实体（记录类）
            try modelContext.delete(model: AttackRecord.self)
            try modelContext.delete(model: HealthEvent.self)
            try modelContext.delete(model: Medication.self)
            try modelContext.delete(model: UserProfile.self)
            
            // 3. 自定义标签：只删除非默认标签，默认标签恢复初始状态
            let labelDescriptor = FetchDescriptor<CustomLabelConfig>()
            let allLabels = try modelContext.fetch(labelDescriptor)
            for label in allLabels {
                if label.isDefault {
                    // 恢复默认标签的初始状态
                    label.isHidden = false
                } else {
                    // 删除用户自定义标签
                    modelContext.delete(label)
                }
            }
            
            try modelContext.save()
            
            // 4. 确保默认标签完整（补全可能缺失的默认标签）
            LabelManager.shared.initializeDefaultLabelsIfNeeded(context: modelContext)
            
            // 5. 通知其他页面刷新数据（如首页）
            NotificationCenter.default.post(name: .allDataCleared, object: nil)
            
            showClearDataSuccess = true
        } catch {
            print("重置数据失败: \(error)")
        }
        
        isClearingData = false
    }
    
    // MARK: - 辅助计算属性
    
    /// 本月急性用药天数（按需查询，仅获取当月数据）
    private var monthlyMedicationDays: Int {
        cachedMonthlyMedDays
    }
    
    /// 从 CoreData 按需加载当月用药统计（避免全量 @Query）
    private func loadMonthlyMedicationDays() {
        let calendar = Calendar.current
        let now = Date()
        let startOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: now))!
        let startOfNextMonth = calendar.date(byAdding: .month, value: 1, to: startOfMonth)!
        let endOfMonth = calendar.date(byAdding: .second, value: -1, to: startOfNextMonth)!
        
        let attackDescriptor = FetchDescriptor<AttackRecord>(
            predicate: #Predicate { attack in
                attack.startTime >= startOfMonth && attack.startTime <= endOfMonth
            }
        )
        let eventDescriptor = FetchDescriptor<HealthEvent>(
            predicate: #Predicate { event in
                event.eventDate >= startOfMonth && event.eventDate <= endOfMonth
            }
        )
        
        let monthAttacks = (try? modelContext.fetch(attackDescriptor)) ?? []
        let monthEvents = (try? modelContext.fetch(eventDescriptor)) ?? []
        
        let stats = DetailedMedicationStatistics.calculate(
            attacks: monthAttacks,
            healthEvents: monthEvents,
            dateRange: (startOfMonth, endOfMonth)
        )
        
        cachedMonthlyMedDays = stats.acuteMedicationDays
    }
    
    /// 急性用药频次等级
    private var mohRisk: MOHRiskLevel {
        let days = monthlyMedicationDays
        if days >= 15 {
            return .high
        } else if days >= 10 {
            return .medium
        } else if days >= 8 {
            return .low
        }
        return .none
    }
    
    /// 急性用药频次提示文字
    private var mohRiskMessage: String {
        switch mohRisk {
        case .none:
            return ""
        case .low:
            return Copy.text("profile.often")
        case .medium:
            return Copy.text("profile.ten")
        case .high:
            return Copy.text("profile.fifteen")
        }
    }
    
    /// 库存不足的药物数量
    private var lowInventoryCount: Int {
        medications.filter { $0.inventory > 0 && $0.inventory <= 5 }.count
    }
}

// MARK: - 通知名称

extension Notification.Name {
    /// 所有数据已被清空的通知
    static let allDataCleared = Notification.Name("com.migrainenote.allDataCleared")
}

// MARK: - Preview

#Preview {
    @Previewable @State var container: ModelContainer = {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try! ModelContainer(
            for: Medication.self, MedicationLog.self,
            configurations: config
        )
        
        let context = container.mainContext
        
        // 创建测试药物
        for i in 1...3 {
            let med = Medication(
                name: "测试药物\(i)",
                category: i == 1 ? .nsaid : .triptan,
                isAcute: true
            )
            med.inventory = i * 10
            context.insert(med)
        }
        
        return container
    }()
    
    ProfileView()
        .modelContainer(container)
}

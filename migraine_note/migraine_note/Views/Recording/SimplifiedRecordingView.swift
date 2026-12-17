//
//  SimplifiedRecordingView.swift
//  migraine_note
//
//  Created by AI Assistant on 2026/2/2.
//

import SwiftUI
import SwiftData

/// 简化的单页记录视图 - 所有模块在同一页面，无需分步
struct SimplifiedRecordingView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: RecordingViewModel
    @AppStorage("recording_comfort_mode") private var isComfortMode = false

    // 查询症状标签和诱因标签
    @Query(filter: #Predicate<CustomLabelConfig> {
        $0.category == "symptom" && $0.isHidden == false
    }, sort: \CustomLabelConfig.sortOrder)
    private var symptomLabels: [CustomLabelConfig]

    @Query(filter: #Predicate<CustomLabelConfig> {
        $0.category == "trigger" && $0.isHidden == false
    }, sort: \CustomLabelConfig.sortOrder)
    private var triggerLabels: [CustomLabelConfig]

    @Query(filter: #Predicate<CustomLabelConfig> {
        $0.category == "intervention" && $0.isHidden == false
    }, sort: \CustomLabelConfig.sortOrder)
    private var interventionLabels: [CustomLabelConfig]

    @Query(filter: #Predicate<CustomLabelConfig> {
        $0.category == "painQuality" && $0.isHidden == false
    }, sort: \CustomLabelConfig.sortOrder)
    private var painQualityLabels: [CustomLabelConfig]

    @Query(filter: #Predicate<CustomLabelConfig> {
        $0.category == "aura" && $0.isHidden == false
    }, sort: \CustomLabelConfig.sortOrder)
    private var auraLabels: [CustomLabelConfig]

    private var westernSymptoms: [CustomLabelConfig] {
        symptomLabels.filter { $0.subcategory == SymptomSubcategory.western.rawValue }
    }

    private var tcmSymptoms: [CustomLabelConfig] {
        symptomLabels.filter { $0.subcategory == SymptomSubcategory.tcm.rawValue }
    }

    let isEditMode: Bool
    let existingAttack: AttackRecord?

    @State private var initialized = false
    @State private var isSaving = false
    @State private var saveFailed = false

    init(draft: RecordingViewModel) {
        isEditMode = false
        existingAttack = nil
        _viewModel = State(initialValue: draft)
    }

    // 标签管理 Sheet 状态
    @State private var showPainQualityManager = false
    @State private var showSymptomManager = false

    // 天气管理状态
    @State private var showWeatherEditor = false

    init(modelContext: ModelContext, weatherManager: WeatherManager? = nil, existingAttack: AttackRecord? = nil) {
        self.isEditMode = existingAttack != nil
        self.existingAttack = existingAttack

        if let attack = existingAttack {
            let vm = RecordingViewModel(modelContext: modelContext, editingAttack: attack, weatherManager: weatherManager)
            _viewModel = State(initialValue: vm)
        } else {
            _viewModel = State(initialValue: RecordingViewModel(modelContext: modelContext, weatherManager: weatherManager))
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // 内容区域
            ScrollView {
                VStack(spacing: 16) {
                    RecordingComfortHeader(
                        isComfortMode: $isComfortMode,
                        hasIntensity: viewModel.selectedPainIntensity > 0,
                        hasLocation: !viewModel.selectedPainLocations.isEmpty
                    )

                    VStack(alignment: .leading, spacing: 12) {
                        HorizontalPainSlider(value: $viewModel.selectedPainIntensity)
                        Divider()
                        HeadMapView(selectedLocations: $viewModel.selectedPainLocations)
                    }
                    .journalPanel()

                    timeSection

                    CollapsibleSection(title: Copy.text("record.painQuality", in: .current), icon: "waveform.path.ecg", isExpandedByDefault: false) {
                        painAssessmentContent
                    }

                    // 症状记录（可折叠，默认收起）
                    CollapsibleSection(
                        title: symptomsSectionTitle,
                        icon: "heart.text.square",
                        isExpandedByDefault: false
                    ) {
                        symptomsContent
                    }

                    // 相关因素（可折叠，默认收起）
                    CollapsibleSection(
                        title: triggersSectionTitle,
                        icon: "sparkles",
                        isExpandedByDefault: false
                    ) {
                        triggersContent
                    }

                    // 用药记录（可折叠，默认收起）
                    CollapsibleSection(
                        title: medicationsSectionTitle,
                        icon: "pills.fill",
                        isExpandedByDefault: false
                    ) {
                        medicationsContent
                    }

                    // 非药物干预（可折叠，默认收起）
                    CollapsibleSection(
                        title: nonPharmSectionTitle,
                        icon: "figure.mind.and.body",
                        isExpandedByDefault: false
                    ) {
                        nonPharmContent
                    }

                    // 备注（可折叠，默认收起）
                    WeatherCard(
                        weather: viewModel.currentWeatherSnapshot,
                        isLoading: viewModel.isLoadingWeather,
                        showTimeChangedWarning: viewModel.hasStartTimeChanged && !viewModel.isWeatherManuallyEdited,
                        onRefresh: {
                            Task {
                                await viewModel.refreshWeather()
                            }
                        },
                        onEdit: {
                            showWeatherEditor = true
                        },
                        onFetch: {
                            Task {
                                await viewModel.fetchWeatherForCurrentTime()
                            }
                        }
                    )

                    CollapsibleSection(
                        title: notesSectionTitle,
                        icon: "note.text",
                        isExpandedByDefault: false
                    ) {
                        notesContent
                    }

                    Spacer(minLength: 16)
                }
                .padding(16)
            }

            // 底部保存按钮
            footerView
        }
        .background(Color.journalCanvas.ignoresSafeArea())
        .preferredColorScheme(isComfortMode ? .dark : nil)
        .navigationTitle(Copy.text(isEditMode ? "record.editTitle" : "home.log", in: .current))
        .navigationBarTitleDisplayMode(.inline)
        .interactiveDismissDisabled(true) // 禁用下滑关闭,强制使用取消按钮
        .onAppear {
            guard !initialized else { return }
            initialized = true
            if let attack = existingAttack {
                viewModel.loadExistingAttack(attack)
                // 编辑模式：使用记录中的天气，不自动获取
            } else {
                viewModel.startRecording()
                // 添加模式：自动获取天气
                Task {
                    await viewModel.fetchWeatherForCurrentTime()
                }
            }
        }
        .alert("record.saveFailed", isPresented: $saveFailed) {
            Button("record.continueEditing", role: .cancel) {}
        } message: {
            Text("record.storageRetry")
        }
        .sheet(isPresented: $showPainQualityManager) {
            NavigationStack {
                SettingsView()
                    .navigationBarTitleDisplayMode(.inline)
            }
        }
        .sheet(isPresented: $showSymptomManager) {
            NavigationStack {
                LabelManagementView()
                    .navigationBarTitleDisplayMode(.inline)
            }
        }
        .sheet(isPresented: $showWeatherEditor) {
            WeatherEditSheet(
                isPresented: $showWeatherEditor,
                originalWeather: viewModel.currentWeatherSnapshot,
                onSave: { weather in
                    viewModel.updateWeatherSnapshot(weather)
                }
            )
        }
    }

    // MARK: - Section Titles with Summary

    private var symptomsSectionTitle: String {
        let count = viewModel.selectedSymptomNames.count + (viewModel.hasAura ? viewModel.selectedAuraTypeNames.count : 0)
        return count > 0 ? Copy.format("record.symptomsCount", in: .current, count) : Copy.text("record.symptoms", in: .current)
    }

    private var triggersSectionTitle: String {
        let count = viewModel.selectedTriggers.count
        return count > 0 ? Copy.format("record.triggersCount", in: .current, count) : Copy.text("record.triggers", in: .current)
    }

    private var medicationsSectionTitle: String {
        let count = viewModel.selectedMedications.count
        return count > 0 ? Copy.format("record.medicationsCount", in: .current, count) : Copy.text("record.medications", in: .current)
    }

    private var nonPharmSectionTitle: String {
        let count = viewModel.selectedNonPharmacological.count
        return count > 0 ? Copy.format("record.interventionsCount", in: .current, count) : Copy.text("record.intervention", in: .current)
    }

    private var notesSectionTitle: String {
        return viewModel.notes.isEmpty ? Copy.text("record.notes", in: .current) : Copy.text("record.notesCompleted", in: .current)
    }

    // MARK: - Time Section

    private var timeSection: some View {
        EmotionalCard(style: .default) {
            VStack(alignment: .leading, spacing: 16) {
                // 开始时间
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Label { Text("record.startTime") } icon: { Image(systemName: "clock.fill") }
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.textPrimary)
                        .accessibilityHidden(true)
                    DatePicker(
                        "record.startTime",
                        selection: $viewModel.startTime,
                        in: ...(!viewModel.isOngoing ? min(viewModel.endTime ?? .now, .now) : .now),
                        displayedComponents: [.date, .hourAndMinute]
                    )
                    .labelsHidden()

                }

                Divider()

                Picker("record.attackStatus", selection: Binding(
                    get: { viewModel.isOngoing },
                    set: { ongoing in
                        viewModel.isOngoing = ongoing
                        if !ongoing && viewModel.endTime == nil {
                            viewModel.endTime = max(viewModel.startTime, Date())
                        }
                    }
                )) {
                    Text("record.ongoing").tag(true)
                    Text("record.ended").tag(false)
                }
                .pickerStyle(.segmented)

                // 结束时间（仅在已结束时显示）
                if !viewModel.isOngoing {
                    Divider()

                    VStack(alignment: .leading, spacing: Spacing.xs) {
                    Label { Text("record.endTime") } icon: { Image(systemName: "flag.checkered.circle.fill") }
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Color.textPrimary)
                            .accessibilityHidden(true)
                        DatePicker(
                            "record.endTime",
                            selection: Binding(
                                get: { viewModel.endTime ?? Date() },
                                set: { viewModel.endTime = $0 }
                            ),
                            in: viewModel.startTime...max(viewModel.startTime, .now),
                            displayedComponents: [.date, .hourAndMinute]
                        )
                        .labelsHidden()
                        if !viewModel.validTimeRange {
                            Text("record.invalidTime").foregroundStyle(.red)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Pain Assessment Content

    private var painAssessmentContent: some View {
        Group {
            VStack(alignment: .leading, spacing: 12) {
                FlowLayout(spacing: 8) {
                    ForEach(painQualityLabels, id: \.id) { label in
                        SelectableChip(
                            label: LabelDisplay.title(label),
                            isSelected: Binding(
                                get: { viewModel.selectedPainQualityNames.contains(label.displayName) },
                                set: { isSelected in
                                    if isSelected {
                                        viewModel.selectedPainQualityNames.insert(label.displayName)
                                    } else {
                                        viewModel.selectedPainQualityNames.remove(label.displayName)
                                    }
                                }
                            )
                        )
                    }

                    // 添加自定义疼痛性质
                    AddCustomLabelChip(
                        category: .painQuality,
                        subcategory: nil
                    ) { newLabel in
                        viewModel.selectedPainQualityNames.insert(newLabel)
                    }
                }
            }
        }
    }

    // MARK: - Symptoms Content

    private var symptomsContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            // 先兆
            VStack(alignment: .leading, spacing: 12) {
                Text("record.auraType")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.textSecondary)

                FlowLayout(spacing: 8) {
                    ForEach(auraLabels, id: \.id) { label in
                        SelectableChip(
                            label: LabelDisplay.title(label),
                            isSelected: Binding(
                                get: { viewModel.selectedAuraTypeNames.contains(label.displayName) },
                                set: { isSelected in
                                    if isSelected {
                                        viewModel.selectedAuraTypeNames.insert(label.displayName)
                                    } else {
                                        viewModel.selectedAuraTypeNames.remove(label.displayName)
                                    }
                                }
                            )
                        )
                    }

                    // 添加自定义先兆类型
                    AddCustomLabelChip(
                        category: .aura,
                        subcategory: nil
                    ) { newLabel in
                        viewModel.selectedAuraTypeNames.insert(newLabel)
                    }
                }
            }

            Divider()

            // 西医症状
            VStack(alignment: .leading, spacing: 12) {
                Text("record.associatedSymptoms")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.textSecondary)

                FlowLayout(spacing: 8) {
                    ForEach(westernSymptoms, id: \.id) { label in
                        SelectableChip(
                            label: LabelDisplay.title(label),
                            isSelected: Binding(
                                get: { viewModel.selectedSymptomNames.contains(label.displayName) },
                                set: { isSelected in
                                    if isSelected {
                                        viewModel.selectedSymptomNames.insert(label.displayName)
                                    } else {
                                        viewModel.selectedSymptomNames.remove(label.displayName)
                                    }
                                }
                            )
                        )
                    }

                    // 添加自定义症状
                    AddCustomLabelChip(
                        category: .symptom,
                        subcategory: SymptomSubcategory.western.rawValue
                    ) { newLabel in
                        viewModel.selectedSymptomNames.insert(newLabel)
                    }
                }
            }

            Divider()

            // 中医症状
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("record.tcmSymptoms")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.textSecondary)
                    Spacer()
                    Image(systemName: "leaf.fill")
                        .font(.caption)
                        .foregroundStyle(Color.statusSuccess)
                }

                FlowLayout(spacing: 8) {
                    ForEach(tcmSymptoms, id: \.id) { label in
                        SelectableChip(
                            label: LabelDisplay.title(label),
                            isSelected: Binding(
                                get: { viewModel.selectedSymptomNames.contains(label.displayName) },
                                set: { isSelected in
                                    if isSelected {
                                        viewModel.selectedSymptomNames.insert(label.displayName)
                                    } else {
                                        viewModel.selectedSymptomNames.remove(label.displayName)
                                    }
                                }
                            )
                        )
                    }

                    // 添加自定义中医症状
                    AddCustomLabelChip(
                        category: .symptom,
                        subcategory: SymptomSubcategory.tcm.rawValue
                    ) { newLabel in
                        viewModel.selectedSymptomNames.insert(newLabel)
                    }
                }
            }
        }
    }

    // MARK: - Triggers Content

    private var triggersContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(TriggerCategory.allCases, id: \.self) { category in
                let categoryTriggers = triggerLabels.filter { $0.subcategory == category.rawValue }

                // 始终显示该区块，即使没有标签（用户可以添加自定义标签）
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Image(systemName: category.systemImage)
                            .font(.body.weight(.medium))
                            .foregroundStyle(Color.journalTint)
                            .frame(width: 24)
                            .accessibilityHidden(true)
                        Text(category.localizedName)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Color.textSecondary)
                    }

                    FlowLayout(spacing: 8) {
                        ForEach(categoryTriggers, id: \.id) { label in
                            SelectableChip(
                                label: LabelDisplay.title(label),
                                isSelected: Binding(
                                    get: { viewModel.selectedTriggers.contains(label.displayName) },
                                    set: { isSelected in
                                        if isSelected {
                                            viewModel.selectedTriggers.append(label.displayName)
                                        } else {
                                            viewModel.selectedTriggers.removeAll { $0 == label.displayName }
                                        }
                                    }
                                )
                            )
                        }

                        // 添加自定义诱因
                        AddCustomLabelChip(
                            category: .trigger,
                            subcategory: category.rawValue
                        ) { newLabel in
                            viewModel.selectedTriggers.append(newLabel)
                        }
                    }
                }

                if category != TriggerCategory.allCases.last {
                    Divider()
                }
            }
        }
    }

    // MARK: - Medications Content

    @State private var showAddMedicationSheet = false

    private var medicationsContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            // 添加按钮
            Button {
                showAddMedicationSheet = true
            } label: {
                HStack {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(Color.accentPrimary)
                    Text("record.addMedication")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.accentPrimary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color.accentPrimary.opacity(0.1))
                .cornerRadius(8)
            }
            .buttonStyle(.plain)
            .sheet(isPresented: $showAddMedicationSheet) {
                UnifiedMedicationInputSheet(viewModel: viewModel, isPresented: $showAddMedicationSheet)
            }

            // 已添加的药物
            if !viewModel.selectedMedications.isEmpty {
                Divider()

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
                            Image(systemName: "trash")
                                .foregroundStyle(Color.statusDanger)
                        }
                    }
                    .padding(.vertical, 8)

                    if index < viewModel.selectedMedications.count - 1 {
                        Divider()
                    }
                }
            } else {
                Text("record.noMedication")
                    .font(.subheadline)
                    .foregroundStyle(Color.textTertiary)
            }
        }
    }

    // MARK: - Non-Pharm Content

    private var nonPharmContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            FlowLayout(spacing: 8) {
                ForEach(interventionLabels, id: \.id) { label in
                    SelectableChip(
                        label: LabelDisplay.title(label),
                        isSelected: Binding(
                            get: { viewModel.selectedNonPharmacological.contains(label.displayName) },
                            set: { isSelected in
                                if isSelected {
                                    viewModel.selectedNonPharmacological.insert(label.displayName)
                                } else {
                                    viewModel.selectedNonPharmacological.remove(label.displayName)
                                }
                            }
                        )
                    )
                }

                // 添加自定义非药物干预
                AddCustomLabelChip(
                    category: .intervention,
                    subcategory: nil
                ) { newLabel in
                    viewModel.selectedNonPharmacological.insert(newLabel)
                }
            }
        }
    }

    // MARK: - Notes Content

    private var notesContent: some View {
        TextEditor(text: $viewModel.notes)
            .frame(height: 100)
            .padding(8)
            .background(Color.backgroundTertiary)
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.divider, lineWidth: 1)
            )
    }

    // MARK: - Footer

    private var saveLabel: String {
        if isSaving { return Copy.text("record.saving", in: .current) }
        if viewModel.selectedPainIntensity == 0 && viewModel.selectedPainLocations.isEmpty { return Copy.text("record.chooseBoth", in: .current) }
        if viewModel.selectedPainIntensity == 0 { return Copy.text("record.chooseIntensity", in: .current) }
        if viewModel.selectedPainLocations.isEmpty { return Copy.text("record.chooseLocation", in: .current) }
        if !viewModel.validTimeRange { return Copy.text("record.checkTime", in: .current) }
        return Copy.text(isEditMode ? "record.edit" : "record.save", in: .current)
    }

    private var footerView: some View {
        VStack(spacing: 0) {
            Divider()

            PrimaryButton(
                title: saveLabel,
                action: {
                    saveAndDismiss()
                },
                isEnabled: viewModel.canSave && !isSaving,
                isLoading: isSaving
            )
            .multilineTextAlignment(.center)
            .accessibilityIdentifier("record.save")
            .padding(16)
        }
        .background(Color.backgroundSecondary)
    }

    // MARK: - Helpers

    // 带标签管理按钮的章节标题
    private func sectionTitleWithManageButton(
        title: String,
        showSheet: Binding<Bool>
    ) -> some View {
        HStack {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.textSecondary)

            Spacer()

            Button {
                showSheet.wrappedValue = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "gear")
                        .font(.caption)
                    Text("record.manage")
                        .font(.caption)
                }
                .foregroundStyle(Color.accentPrimary)
            }
        }
    }

    private func saveAndDismiss() {
        guard viewModel.canSave, !isSaving else { return }
        isSaving = true
        Task {
            defer { isSaving = false }
            do {
                try await viewModel.saveRecording()
                await MainActor.run {
                    let generator = UINotificationFeedbackGenerator()
                    generator.notificationOccurred(.success)
                    AppToastManager.shared.showSuccess(Copy.text(isEditMode ? "record.changesSaved" : "record.saved", in: .current))
                    dismiss()
                }
            } catch {
                saveFailed = true
            }
        }
    }
}

#Preview {
    struct PreviewContainer: View {
        @Query private var attacks: [AttackRecord]
        @Environment(\.modelContext) private var modelContext

        var body: some View {
            NavigationStack {
                SimplifiedRecordingView(modelContext: modelContext)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("record.cancel") {}
                        }
                    }
            }
        }
    }

    return PreviewContainer()
        .modelContainer(for: [AttackRecord.self], inMemory: true)
}

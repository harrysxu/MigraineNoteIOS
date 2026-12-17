//
//  AttackListView.swift
//  migraine_note
//
//  Created on 2026-02-01.
//  发作记录列表页面
//

import SwiftUI
import SwiftData
import CoreData
import Combine

struct AttackListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var typeSize
    
    @State private var viewModel = AttackListViewModel()
    @State private var showRecording = false
    @State private var weatherManager = WeatherManager()
    @State private var pendingDeletion: TimelineItemType?
    @State private var confirmDeletion = false
    @State private var showingFilterSheet = false
    @State private var selectedAttack: AttackRecord?
    @State private var selectedHealthEvent: HealthEvent?
    
    /// 数据版本号，用于监听 CloudKit 远程变化触发刷新
    @State private var dataVersion: Int = 0
    
    var body: some View {
        NavigationStack {
            Group {
                if viewModel.hasAnyData {
                    timelineListContent
                        .searchable(text: $viewModel.searchText, prompt: Copy.text("history.search"))
                } else {
                    ContentUnavailableView {
                        Label(Copy.text("history.empty"), systemImage: "list.bullet.clipboard")
                    } description: {
                        Text(Copy.text("history.addHint"))
                    } actions: {
                        Button(Copy.text("home.log")) { showRecording = true }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.large)
                            .tint(Color.actionTeal)
                            .accessibilityIdentifier("history.new")
                    }
                }
            }
            .background(Color.journalCanvas.ignoresSafeArea())
            .navigationTitle(Copy.text("nav.entries"))
            .toolbar {
                if viewModel.hasAnyData {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showingFilterSheet = true } label: {
                            Image(systemName: "line.3.horizontal.decrease.circle")
                        }
                        .accessibilityLabel(Copy.text("history.filters"))
                        .accessibilityIdentifier("history.filter")
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showRecording = true } label: {
                            Image(systemName: "plus")
                        }
                        .accessibilityLabel(Copy.text("history.new"))
                        .accessibilityIdentifier("history.new")
                    }
                }
            }
            .sheet(isPresented: $showRecording, onDismiss: { viewModel.loadData() }) {
                RecordingSheetView(modelContext: modelContext, weatherManager: weatherManager,
                                   isPresented: $showRecording, onDismiss: {})
            }
            .alert(Copy.text("history.remove"), isPresented: $confirmDeletion) {
                Button(Copy.text("record.cancel"), role: .cancel) { pendingDeletion = nil }
                Button(Copy.text("common.delete"), role: .destructive) {
                    guard let item = pendingDeletion else { return }
                    deleteTimelineItem(item)
                    pendingDeletion = nil
                    viewModel.loadData()
                }
            } message: {
                Text(Copy.text("history.permanent"))
            }
            .sheet(isPresented: $showingFilterSheet) {
                FilterSheetView(viewModel: viewModel)
            }
            .sheet(item: $selectedAttack, onDismiss: { viewModel.loadData() }) { attack in
                AttackDetailView(attack: attack)
            }
            .sheet(item: $selectedHealthEvent, onDismiss: { viewModel.loadData() }) { event in
                HealthEventDetailView(event: event)
            }
            .onAppear {
                viewModel.setup(modelContext: modelContext)
                viewModel.loadData()
            }
            // 日期筛选条件变化 → 需要重新从数据库查询（防抖，避免 resetFilters 时多次触发）
            .onChange(of: viewModel.filterOption) { _, _ in
                viewModel.scheduleLoadData()
            }
            .onChange(of: viewModel.selectedDateRange) { _, _ in
                viewModel.scheduleLoadData()
            }
            // 排序和类型筛选 → 数据已在内存中，只需重建时间轴
            .onChange(of: viewModel.sortOption) { _, _ in
                viewModel.updateTimelineItems()
            }
            .onChange(of: viewModel.recordTypeFilter) { _, _ in
                viewModel.updateTimelineItems()
            }
            // 搜索 → 防抖后重建时间轴
            .onChange(of: viewModel.searchText) { _, _ in
                viewModel.scheduleLoadData()
            }
            // 监听远程数据变化（CloudKit 同步）→ 防抖后重新加载
            .onReceive(
                NotificationCenter.default.publisher(for: .NSPersistentStoreRemoteChange)
                    .receive(on: DispatchQueue.main)
            ) { _ in
                dataVersion += 1
            }
            .onChange(of: dataVersion) { _, _ in
                viewModel.scheduleLoadData()
            }
        }
    }
    
    private var timelineListContent: some View {
        List {
            Section {
                Button { showingFilterSheet = true } label: {
                    let layout = typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout())
                    layout {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("\(timeLabel) · \(viewModel.recordTypeFilter.localizedName)")
                                .font(.headline).foregroundStyle(Color.textPrimary)
                            Text("\(viewModel.sortOption.localizedName) · \(Copy.counted("history.count", viewModel.cachedTimelineItems.count))")
                                .font(.subheadline).foregroundStyle(Color.journalMuted)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Text(Copy.text("history.filter")).font(.subheadline.weight(.semibold))
                    }
                    .multilineTextAlignment(.leading)
                    .frame(minHeight: 44)
                }
                .accessibilityIdentifier("history.options")
            }
            if viewModel.cachedTimelineItems.isEmpty {
                ContentUnavailableView {
                    Label(Copy.text("history.none"), systemImage: "magnifyingglass")
                } description: {
                    Text(Copy.text("history.tryAgain"))
                } actions: {
                    Button(Copy.text("history.clear")) {
                        viewModel.resetFilters()
                        viewModel.filterOption = .lastYear
                        viewModel.loadData()
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("history.clear")
                }
                .listRowBackground(Color.clear)
            } else {
                Section {
                    ForEach(viewModel.cachedTimelineItems) { item in
                        Button {
                            switch item {
                            case .attack(let attack): selectedAttack = attack
                            case .healthEvent(let event): selectedHealthEvent = event
                            }
                        } label: {
                            JournalRecordRow(item: item)
                                .padding(.vertical, 5)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("history.item")
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                pendingDeletion = item
                                confirmDeletion = true
                            } label: {
                                Label(Copy.text("common.delete"), systemImage: "trash")
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .padding(.bottom, typeSize.isAccessibilitySize ? Spacing.xs : 0)
        .scrollDismissesKeyboard(.interactively)
    }

    private var timeLabel: String {
        guard viewModel.filterOption == .custom, let range = viewModel.selectedDateRange else {
            return viewModel.filterOption.localizedName
        }
        return "\(range.start.fullDate()) – \(range.end.fullDate())"
    }

    private func deleteTimelineItem(_ item: TimelineItemType) {
        switch item {
        case .attack(let attack):
            viewModel.deleteAttack(attack, from: modelContext)
        case .healthEvent(let event):
            modelContext.delete(event)
            try? modelContext.save()
        }
    }
    
}

// MARK: - Filter Sheet View

struct FilterSheetView: View {
    @Bindable var viewModel: AttackListViewModel
    @Environment(\.dismiss) private var dismiss
    
    @State private var customStartDate = Calendar.current.date(byAdding: .month, value: -1, to: Date()) ?? Date()
    @State private var customEndDate = Date()
    
    var body: some View {
        NavigationStack {
            Form {
                // 记录类型
                Section(Copy.text("history.types")) {
                    Picker(Copy.text("history.type"), selection: $viewModel.recordTypeFilter) {
                        ForEach(AttackListViewModel.RecordTypeFilter.allCases, id: \.self) { filter in
                            Label(filter.localizedName, systemImage: filter.systemImage)
                                .tag(filter)
                        }
                    }
                    .pickerStyle(.inline)
                }
                
                // 时间范围
                Section(Copy.text("export.range")) {
                    Picker(Copy.text("history.filter"), selection: $viewModel.filterOption) {
                        ForEach(AttackListViewModel.FilterOption.allCases, id: \.self) { option in
                            Label(option.localizedName, systemImage: option.systemImage)
                                .tag(option)
                        }
                    }
                    .pickerStyle(.inline)
                    
                    // 自定义日期范围选择器
                    if viewModel.filterOption == .custom {
                        VStack(spacing: AppSpacing.small) {
                            DatePicker(Copy.text("history.from"),
                                       selection: $customStartDate, in: ...customEndDate,
                                       displayedComponents: .date)
                            DatePicker(Copy.text("history.to"),
                                       selection: $customEndDate, in: customStartDate...,
                                       displayedComponents: .date)
                        }
                        .padding(.vertical, AppSpacing.small)
                    }
                }
                
                // 排序方式
                Section(Copy.text("history.sortBy")) {
                    Picker(Copy.text("history.sort"), selection: $viewModel.sortOption) {
                        ForEach(AttackListViewModel.SortOption.allCases, id: \.self) { option in
                            Label(option.localizedName, systemImage: option.systemImage)
                                .tag(option)
                        }
                    }
                    .pickerStyle(.inline)
                }
                
                // 重置按钮
                Section {
                    Button(Copy.text("history.reset")) {
                        viewModel.resetFilters()
                    }
                    .foregroundStyle(AppColors.warning)
                }
            }
            .navigationTitle(Copy.text("history.filters"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(Copy.text("common.done")) {
                        dismiss()
                    }
                }
            }
            .onAppear {
                // 初始化自定义日期范围
                if let dateRange = viewModel.selectedDateRange {
                    customStartDate = dateRange.start
                    customEndDate = dateRange.end
                }
            }
            .onChange(of: customStartDate) { _, newValue in
                updateCustomDateRange()
            }
            .onChange(of: customEndDate) { _, newValue in
                updateCustomDateRange()
            }
            .onChange(of: viewModel.filterOption) { oldValue, newValue in
                // 当切换到自定义选项时，应用当前的自定义日期范围
                if newValue == .custom {
                    updateCustomDateRange()
                }
            }
        }
    }
    
    private func updateCustomDateRange() {
        if viewModel.filterOption == .custom {
            // 规范化日期范围，确保包含完整的结束日期
            let normalized = Date.normalizedDateRange(start: customStartDate, end: customEndDate)
            viewModel.selectedDateRange = AttackListViewModel.DateRange(
                start: normalized.start,
                end: normalized.end
            )
        }
    }
}

#Preview {
    AttackListView()
        .modelContainer(for: [AttackRecord.self, HealthEvent.self], inMemory: true)
}

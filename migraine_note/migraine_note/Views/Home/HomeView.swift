//
//  HomeView.swift
//  migraine_note
//
//  Created by AI Assistant on 2026/2/1.
//

import SwiftUI
import SwiftData
import CoreData
import Combine

struct HomeView: View {
    let openCalendar: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: HomeViewModel?
    @State private var weatherManager = WeatherManager()
    @State private var showRecordingView = false
    @State private var selectedAttackForDetail: AttackRecord?
    @State private var selectedAttackForEdit: AttackRecord?
    @State private var selectedHealthEventForDetail: HealthEvent?
    @State private var showAddHealthEventSheet = false
    @State private var itemToDelete: TimelineItemType?
    @State private var showDeleteConfirmation = false

    var body: some View {
        NavigationStack {
            ScrollView {
                if let vm = viewModel {
                    TodayView(
                        model: vm,
                        weatherManager: weatherManager,
                        openCalendar: openCalendar,
                        record: {
                            if let attack = vm.ongoingAttack {
                                selectedAttackForEdit = attack
                            } else {
                                showRecordingView = true
                            }
                        },
                        addEvent: { showAddHealthEventSheet = true },
                        openItem: { item in
                            switch item {
                            case .attack(let attack): selectedAttackForDetail = attack
                            case .healthEvent(let event): selectedHealthEventForDetail = event
                            }
                        },
                        requestDelete: { item in
                            itemToDelete = item
                            showDeleteConfirmation = true
                        }
                    )
                } else {
                    ProgressView().padding(48)
                }
            }
            .padding(.bottom, typeSize.isAccessibilitySize ? Spacing.xs : 0)
            .background(Color.journalCanvas.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showRecordingView) {
                RecordingSheetView(
                    modelContext: modelContext,
                    weatherManager: weatherManager,
                    isPresented: $showRecordingView,
                    onDismiss: {
                        viewModel?.refreshData()
                    }
                )
            }
            .sheet(item: $selectedAttackForDetail) { attack in
                AttackDetailView(attack: attack)
                    .onDisappear {
                        viewModel?.refreshData()
                    }
            }
            .sheet(item: $selectedAttackForEdit) { attack in
                NavigationStack {
                    SimplifiedRecordingView(
                        modelContext: modelContext,
                        weatherManager: weatherManager,
                        existingAttack: attack
                    )
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button(Copy.text("record.cancel")) {
                                selectedAttackForEdit = nil
                            }
                        }
                    }
                }
                .onDisappear {
                    viewModel?.refreshData()
                }
            }
            .sheet(isPresented: $showAddHealthEventSheet) {
                AddHealthEventView()
                    .onDisappear {
                        viewModel?.refreshData()
                    }
            }
            .sheet(item: $selectedHealthEventForDetail) { event in
                HealthEventDetailView(event: event)
                    .onDisappear {
                        viewModel?.refreshData()
                    }
            }
            .alert(Copy.text("home.confirmDelete"), isPresented: $showDeleteConfirmation) {
                Button(Copy.text("record.cancel"), role: .cancel) {
                    itemToDelete = nil
                }
                Button(Copy.text("common.delete"), role: .destructive) {
                    if let item = itemToDelete {
                        deleteTimelineItem(item)
                    }
                    itemToDelete = nil
                }
            } message: {
                if let item = itemToDelete {
                    switch item {
                    case .attack:
                        Text(Copy.text("home.deleteAttack"))
                    case .healthEvent:
                        Text(Copy.text("home.deleteEvent"))
                    }
                }
            }
        }
        .onAppear {
            if viewModel == nil {
                viewModel = HomeViewModel(modelContext: modelContext, weatherManager: weatherManager)
            } else {
                viewModel?.loadData()
            }
        }
        .onChange(of: weatherManager.authorizationVersion) {
            viewModel?.refreshWeather()
        }
        .onReceive(NotificationCenter.default.publisher(for: .allDataCleared)) { _ in
            // 清空所有选中状态，避免访问已删除的对象
            selectedAttackForDetail = nil
            selectedAttackForEdit = nil
            selectedHealthEventForDetail = nil
            // 刷新数据
            viewModel?.refreshData()
        }
        .onReceive(
            NotificationCenter.default.publisher(for: .NSPersistentStoreRemoteChange)
                .debounce(for: .seconds(2), scheduler: DispatchQueue.main)
        ) { _ in
            // iCloud 远程数据同步完成后，刷新首页数据（增大防抖时间避免频繁刷新）
            viewModel?.refreshData()
        }
    }

    // MARK: - Helper Methods

    private func deleteAttack(_ attack: AttackRecord) {
        modelContext.delete(attack)
        do {
            try modelContext.save()
            viewModel?.refreshData()
            AppToastManager.shared.showSuccess(Copy.text("home.deleted"))
        } catch {
            AppToastManager.shared.showError(Copy.text("home.deleteFailed"))
        }
    }

    private func deleteTimelineItem(_ item: TimelineItemType) {
        switch item {
        case .attack(let attack):
            modelContext.delete(attack)
        case .healthEvent(let event):
            modelContext.delete(event)
        }

        do {
            try modelContext.save()
            viewModel?.refreshData()
            AppToastManager.shared.showSuccess(Copy.text("home.deleted"))
        } catch {
            AppToastManager.shared.showError(Copy.text("home.deleteFailed"))
        }
    }
}

struct WeatherInsightCard: View {
    let weather: WeatherSnapshot?
    let error: String?
    var isRefreshing: Bool = false
    var isLocationDenied: Bool = false
    var onRequestLocation: (() -> Void)?
    var onRefresh: (() -> Void)?

    var body: some View {
        EmotionalCard(style: .default) {
            if let weather = weather {
                VStack(alignment: .leading, spacing: 16) {
                    // 标题行
                    HStack {
                        Image(systemName: weatherIcon(for: weather.condition))
                            .font(.system(size: 32))
                            .foregroundStyle(Color.accentPrimary)
                            .frame(width: 48, height: 48)
                            .background(Color.accentPrimary.opacity(0.15))
                            .clipShape(Circle())

                        VStack(alignment: .leading, spacing: 4) {
                            Text(Copy.text("home.weather"))
                                .font(.headline)
                                .foregroundStyle(Color.textPrimary)

                            if !weather.location.isEmpty {
                                Text(weather.location)
                                    .font(.caption)
                                    .foregroundStyle(Color.textSecondary)
                            }
                        }

                        Spacer()

                        // 温度显示
                        Text("\(Int(weather.temperature))°C")
                            .font(.system(size: 32, weight: .bold))
                            .foregroundStyle(Color.accentPrimary)

                        // 刷新按钮
                        if let onRefresh = onRefresh {
                            Button(action: onRefresh) {
                                Image(systemName: "arrow.clockwise")
                                    .font(.body)
                                    .foregroundStyle(Color.accentPrimary)
                                    .frame(width: 36, height: 36)
                                    .background(Color.accentPrimary.opacity(0.1))
                                    .clipShape(Circle())
                                    .rotationEffect(.degrees(isRefreshing ? 360 : 0))
                                    .animation(
                                        isRefreshing ? .linear(duration: 1).repeatForever(autoreverses: false) : .default,
                                        value: isRefreshing
                                    )
                            }
                            .disabled(isRefreshing)
                        }
                    }

                    // 详细信息网格
                    VStack(spacing: 8) {
                        HStack(spacing: 12) {
                            WeatherDetailItem(
                                icon: "gauge.high",
                                label: Copy.text("weather.pressure"),
                                value: String(format: "%.0f hPa", weather.pressure),
                                trend: weather.pressureTrend
                            )

                            WeatherDetailItem(
                                icon: "humidity",
                                label: Copy.text("weather.humidity"),
                                value: String(format: "%.0f%%", weather.humidity)
                            )
                        }

                        // 天气关注提示
                        if !weather.warnings.isEmpty {
                            Divider()

                            VStack(alignment: .leading, spacing: 6) {
                                ForEach(weather.warnings, id: \.self) { warning in
                                    HStack(spacing: 8) {
                                        Image(systemName: "exclamationmark.triangle.fill")
                                            .font(.caption)
                                            .foregroundStyle(Color.statusWarning)
                                        Text(warning)
                                            .font(.caption)
                                            .foregroundStyle(Color.textSecondary)
                                    }
                                }
                            }
                        }

                        // Apple Weather 归属信息
                        if !weather.warnings.isEmpty {
                            Divider()
                        }
                        WeatherAttribution(style: .compact)
                    }
                }
            } else if let onRequestLocation {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(Copy.text("home.localWeather"))
                        .font(.headline)
                    Text(Copy.text("weather.info"))
                        .font(.subheadline)
                        .foregroundStyle(Color.textSecondary)
                    Button(Copy.text("home.allowLocation"), action: onRequestLocation)
                        .frame(minHeight: 44)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else if isLocationDenied {
                // 定位权限被拒绝，提示用户开启
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 16) {
                        Image(systemName: "location.slash.fill")
                            .font(.system(size: 32))
                            .foregroundStyle(Color.statusWarning)
                            .frame(width: 48, height: 48)
                            .background(Color.statusWarning.opacity(0.15))
                            .clipShape(Circle())

                        VStack(alignment: .leading, spacing: 6) {
                            Text(Copy.text("weather.denied"))
                                .font(.headline)
                                .foregroundStyle(Color.textPrimary)
                            Text(Copy.text("weather.need"))
                                .font(.caption)
                                .foregroundStyle(Color.textSecondary)
                        }

                        Spacer()
                    }

                    // 开启定位按钮
                    Button(action: {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }) {
                        HStack {
                            Image(systemName: "location.fill")
                                .font(.body)
                            Text(Copy.text("home.openSettings"))
                                .font(.subheadline.weight(.medium))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.accentPrimary)
                        .cornerRadius(10)
                    }
                }
            } else if let error = error {
                // 错误状态 - 显示友好的提示信息
                HStack(spacing: 16) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 32))
                        .foregroundStyle(Color.statusWarning)
                        .frame(width: 48, height: 48)
                        .background(Color.statusWarning.opacity(0.15))
                        .clipShape(Circle())

                    VStack(alignment: .leading, spacing: 6) {
                        Text(Copy.text("weather.missing"))
                            .font(.headline)
                            .foregroundStyle(Color.textPrimary)
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(Color.textSecondary)
                            .lineLimit(2)
                    }

                    Spacer()

                    // 刷新按钮
                    if let onRefresh = onRefresh {
                        Button(action: onRefresh) {
                            Image(systemName: "arrow.clockwise")
                                .font(.body)
                                .foregroundStyle(Color.accentPrimary)
                                .frame(width: 36, height: 36)
                                .background(Color.accentPrimary.opacity(0.1))
                                .clipShape(Circle())
                        }
                    }
                }
            } else {
                // 加载状态
                HStack(spacing: 16) {
                    ProgressView()
                        .frame(width: 48, height: 48)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(Copy.text("weather.wait"))
                            .font(.headline)
                            .foregroundStyle(Color.textPrimary)
                        Text(Copy.text("common.wait"))
                            .font(.caption)
                            .foregroundStyle(Color.textSecondary)
                    }

                    Spacer()
                }
            }
        }
    }

    private func weatherIcon(for condition: String) -> String {
        // 根据天气状况返回对应图标
        let lowercased = condition.lowercased()
        if lowercased.contains("晴") || lowercased.contains("clear") {
            return "sun.max.fill"
        } else if lowercased.contains("云") || lowercased.contains("cloud") {
            return "cloud.fill"
        } else if lowercased.contains("雨") || lowercased.contains("rain") {
            return "cloud.rain.fill"
        } else if lowercased.contains("雪") || lowercased.contains("snow") {
            return "cloud.snow.fill"
        } else {
            return "cloud.sun.fill"
        }
    }
}

// MARK: - 天气详情项

struct WeatherDetailItem: View {
    let icon: String
    let label: String
    let value: String
    var trend: PressureTrend?

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(Color.accentPrimary)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.caption)
                    .foregroundStyle(Color.textTertiary)

                HStack(spacing: 4) {
                    Text(value)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.textPrimary)

                    if let trend = trend {
                        Image(systemName: trend.icon)
                            .font(.caption2)
                            .foregroundStyle(trendColor(for: trend))
                    }
                }
            }

            Spacer()
        }
        .padding(10)
        .background(Color.backgroundPrimary)
        .cornerRadius(8)
    }

    private func trendColor(for trend: PressureTrend) -> Color {
        switch trend {
        case .rising:
            return .statusSuccess
        case .falling:
            return .statusWarning
        case .steady:
            return .textSecondary
        }
    }
}


struct RecordingSheetView: View {
    @Binding var isPresented: Bool
    let onDismiss: () -> Void

    @State private var viewModel: RecordingViewModel
    @State private var showCancelAlert = false

    init(modelContext: ModelContext, weatherManager: WeatherManager, isPresented: Binding<Bool>, onDismiss: @escaping () -> Void) {
        self._isPresented = isPresented
        self.onDismiss = onDismiss
        self._viewModel = State(initialValue: RecordingViewModel(modelContext: modelContext, weatherManager: weatherManager))
    }

    var body: some View {
        NavigationStack {
            SimplifiedRecordingView(draft: viewModel)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(Copy.text("record.cancel")) {
                            showCancelAlert = true
                        }
                    }
                }
                .alert(Copy.text("record.cancelTitle"), isPresented: $showCancelAlert) {
                    Button(Copy.text("record.continueEditing"), role: .cancel) {}
                    Button(Copy.text("record.discard"), role: .destructive) {
                        handleCancel()
                    }
                } message: {
                    Text(Copy.text("record.unsaved"))
                }
        }
        .onDisappear {
            onDismiss()
        }
    }

    private func handleCancel() {
        viewModel.cancelRecording()
        isPresented = false
    }
}

#Preview {
    HomeView(openCalendar: {})
        .modelContainer(for: [AttackRecord.self], inMemory: true)
}

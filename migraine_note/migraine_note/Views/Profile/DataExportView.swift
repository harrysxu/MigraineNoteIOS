//
//  DataExportView.swift
//  migraine_note
//
//  Created by AI Assistant on 2026/2/3.
//

import SwiftUI
import SwiftData

// MARK: - 导出时间范围

enum ExportTimeRange: String, CaseIterable, Identifiable {
    case lastMonth = "last_month"
    case last3Months = "last_3_months"
    case last6Months = "last_6_months"
    case lastYear = "last_year"
    case custom = "custom"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .lastMonth: return Copy.text("export.lastMonth")
        case .last3Months: return Copy.text("history.last3Months")
        case .last6Months: return Copy.text("history.last6Months")
        case .lastYear: return Copy.text("history.lastYear")
        case .custom: return Copy.text("history.custom")
        }
    }

    func dateInterval(customStart: Date, customEnd: Date, now: Date = Date(), calendar: Calendar = .current) -> DateInterval {
        let startDate: Date
        let endDate: Date

        switch self {
        case .lastMonth:
            startDate = calendar.date(byAdding: .month, value: -1, to: now)!
            endDate = now
        case .last3Months:
            startDate = calendar.date(byAdding: .month, value: -3, to: now)!
            endDate = now
        case .last6Months:
            startDate = calendar.date(byAdding: .month, value: -6, to: now)!
            endDate = now
        case .lastYear:
            startDate = calendar.date(byAdding: .year, value: -1, to: now)!
            endDate = now
        case .custom:
            let first = min(customStart, customEnd)
            let last = max(customStart, customEnd)
            return DateInterval(start: calendar.startOfDay(for: first), end: last.endOfDay(calendar: calendar))
        }

        return DateInterval(start: startDate, end: endDate)
    }
}

/// 同一时间范围和记录快照用于个人预览与实际导出。
struct PersonalReportSelection {
    let dateRange: DateInterval
    let attacks: [AttackRecord]
    let healthEvents: [HealthEvent]

    init(dateRange: DateInterval, attacks: [AttackRecord], healthEvents: [HealthEvent]) {
        self.dateRange = dateRange
        self.attacks = attacks.filter { dateRange.contains($0.startTime) }
        self.healthEvents = healthEvents.filter { dateRange.contains($0.eventDate) }
    }

    var hasExportableData: Bool {
        !attacks.isEmpty || !healthEvents.isEmpty
    }
}

/// 数据导出视图 - 统一的数据和记录导出功能
struct DataExportView: View {
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \AttackRecord.startTime, order: .reverse) private var allAttacks: [AttackRecord]
    @Query(sort: \HealthEvent.eventDate, order: .reverse) private var allHealthEvents: [HealthEvent]
    @Query private var labels: [CustomLabelConfig]
    @Query private var profiles: [UserProfile]

    @State private var selectedTimeRange: ExportTimeRange = .last3Months
    @State private var customStartDate = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
    @State private var customEndDate = Date()
    @State private var selectedExportType: ExportType = .csv
    @State private var pdfLanguage = ReportLanguage.followApp
    @State private var csvLanguage: AppLanguage?
    @State private var activeExport: UUID?
    private var isGenerating: Bool { activeExport != nil }
    @State private var showShareSheet = false
    @State private var exportFileURL: URL?
    @State private var errorMessage: String?

    private var userProfile: UserProfile? {
        profiles.first
    }

    var body: some View {
        let selection = PersonalReportSelection(
            dateRange: selectedTimeRange.dateInterval(customStart: customStartDate, customEnd: customEndDate),
            attacks: allAttacks,
            healthEvents: allHealthEvents
        )
        let summary = ReportSummary(attacks: selection.attacks.map { ReportAttack(record: $0) })
        Group {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.lg) {

                    // 说明卡片
                    EmotionalCard(style: .default) {
                        VStack(alignment: .leading, spacing: Spacing.sm) {
                            HStack(spacing: 8) {
                                Image(systemName: "info.circle.fill")
                                    .font(.title3)
                                    .foregroundStyle(Color.journalTint)
                                Text(Copy.text("export.mine"))
                                    .font(.headline)
                                    .foregroundStyle(Color.textPrimary)
                            }

                            Text(Copy.text("export.info"))
                                .font(.body)
                                .foregroundStyle(Color.textPrimary.opacity(0.75))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    // 时间范围选择
                    VStack(alignment: .leading, spacing: Spacing.md) {
                        ReportOptionMenu(
                            title: Copy.text("export.range"),
                            value: selectedTimeRange.displayName,
                            selection: $selectedTimeRange
                        ) {
                            ForEach(ExportTimeRange.allCases) { range in
                                Text(range.displayName).tag(range)
                            }
                        }
                        .accessibilityIdentifier("personalExport.range")

                        if selectedTimeRange == .custom {
                            VStack(spacing: Spacing.sm) {
                                DatePicker(Copy.text("history.from"), selection: $customStartDate, in: ...customEndDate.endOfDay(), displayedComponents: .date)
                                    .datePickerStyle(.compact)
                                DatePicker(Copy.text("history.to"), selection: $customEndDate, in: customStartDate.startOfDay()..., displayedComponents: .date)
                                    .datePickerStyle(.compact)
                            }
                            .padding(Spacing.md)
                            .background(Color.backgroundSecondary)
                            .cornerRadius(Spacing.cornerRadiusMedium)
                        }
                    }

                    // 文件类型选择
                    VStack(alignment: .leading, spacing: Spacing.md) {
                        Text(Copy.text("export.type"))
                            .font(.headline)
                            .foregroundStyle(Color.textPrimary)

                        Picker(Copy.text("export.type"), selection: $selectedExportType) {
                            ForEach(ExportType.allCases) { type in
                                Label(type.displayName, systemImage: type.icon).tag(type)
                            }
                        }
                        .pickerStyle(.segmented)

                        if selectedExportType == .csv {
                            ReportOptionMenu(
                                title: Copy.text("export.csvLanguage"),
                                value: csvLanguage?.menuName ?? Copy.text("export.legacy"),
                                selection: $csvLanguage
                            ) {
                                Text(Copy.text("export.legacy")).tag(nil as AppLanguage?)
                                ForEach(AppLanguage.allCases, id: \.self) { language in
                                    Text(language.menuName).tag(Optional(language))
                                }
                            }
                            .accessibilityIdentifier("personalExport.csvLanguage")
                        } else {
                            ReportOptionMenu(
                                title: Copy.text("report.language"),
                                value: pdfLanguage.menuName,
                                selection: $pdfLanguage
                            ) {
                                ForEach(ReportLanguage.allCases, id: \.self) { language in
                                    Text(language.menuName).tag(language)
                                }
                            }
                            .accessibilityIdentifier("personalExport.pdfLanguage")
                        }

                        Text(Copy.text("report.original"))
                            .font(.footnote)
                            .foregroundStyle(Color.journalMuted)

                        // 文件类型说明
                        HStack(spacing: 8) {
                            Image(systemName: selectedExportType.icon)
                                .font(.caption)
                                .foregroundStyle(Color.journalTint)
                            Text(selectedExportType.description)
                                .font(.caption)
                                .foregroundStyle(Color.textPrimary.opacity(0.75))
                        }
                        .padding(Spacing.sm)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.journalTint.opacity(0.1))
                        .cornerRadius(Spacing.cornerRadiusSmall)
                    }

                    // 数据预览
                    VStack(alignment: .leading, spacing: Spacing.md) {
                        Text(Copy.text("export.preview"))
                            .font(.headline)
                            .foregroundStyle(Color.textPrimary)

                        EmotionalCard(style: .elevated) {
                            VStack(spacing: Spacing.sm) {
                                ReportMetricRow(label: Copy.text("report.attacks"), value: Copy.format("export.attacksValue", Int64(summary.attackCount)))
                                Divider()
                                ReportMetricRow(label: Copy.text("report.days"), value: Copy.format("export.daysValue", Int64(summary.attackDayCount)))
                                Divider()
                                ReportMetricRow(label: Copy.text("history.healthEventsOnly"), value: Copy.format("export.eventsValue", Int64(selection.healthEvents.count)))
                                Divider()
                                ReportMetricRow(label: Copy.text("home.averageIntensity"), value: summary.intensityText())
                                Divider()
                                ReportMetricRow(label: Copy.text("report.medicationDays"), value: Copy.format("export.daysValue", Int64(summary.medicationDayCount)))
                            }
                        }
                    }

                    if summary.ratedCount < summary.attackCount {
                        Text(Copy.format("export.ratings", Int64(summary.ratedCount)))
                            .font(.footnote)
                            .foregroundStyle(Color.journalMuted)
                    }
                    Text(Copy.text("report.method"))
                        .font(.footnote)
                        .foregroundStyle(Color.textPrimary.opacity(0.75))

                    // 错误提示
                    if let errorMessage = errorMessage {
                        EmotionalCard(style: .warning) {
                            VStack(alignment: .leading, spacing: Spacing.sm) {
                                HStack(spacing: 8) {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .font(.headline)
                                        .foregroundStyle(Color.statusError)
                                    Text(Copy.text("export.failed"))
                                        .font(.headline)
                                        .foregroundStyle(Color.textPrimary)
                                }
                                Text(errorMessage)
                                    .font(.body)
                                    .foregroundStyle(Color.textPrimary.opacity(0.75))
                            }
                        }
                    }

                    // 导出按钮
                    Button {
                        handleExport(selection)
                    } label: {
                        HStack(spacing: 12) {
                            if isGenerating {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Image(systemName: "square.and.arrow.up.fill")
                                    .font(.title3)
                            }
                            Text(isGenerating ? Copy.text("export.progress") : Copy.text("export.action"))
                                .font(.headline)
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(Spacing.md)
                        .background(
                            (!isGenerating && selection.hasExportableData) ?
                            Color.actionTeal : Color.gray
                        )
                        .cornerRadius(Spacing.cornerRadiusMedium)
                    }
                    .disabled(isGenerating || !selection.hasExportableData)
                    .accessibilityIdentifier("personalExport.share")

                    if !selection.hasExportableData {
                        Text(Copy.text("export.none"))
                            .font(.subheadline)
                            .foregroundStyle(Color.journalMuted)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                }
                .padding(Spacing.md)
                .padding(.bottom, Spacing.md)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            .background(Color.backgroundPrimary.ignoresSafeArea())
            .navigationTitle(Copy.text("premium.exports"))
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: selectedExportType) { cancelPendingExport() }
            .onChange(of: selectedTimeRange) { cancelPendingExport() }
            .onChange(of: customStartDate) { cancelPendingExport() }
            .onChange(of: customEndDate) { cancelPendingExport() }
            .onChange(of: pdfLanguage) { cancelPendingExport() }
            .onChange(of: csvLanguage) { cancelPendingExport() }
            .onDisappear { cancelPendingExport() }
            .sheet(isPresented: $showShareSheet, onDismiss: cleanupExportState) {
                if let fileURL = exportFileURL {
                    ShareSheet(activityItems: [fileURL]) {
                        showShareSheet = false
                    }
                }
            }
        }
    }

    // MARK: - 导出处理

    private func handleExport(_ selection: PersonalReportSelection) {
        guard selection.hasExportableData, !isGenerating,
              PremiumManager.shared.isFeatureAvailable(.dataExport) else { return }
        let request = UUID()
        let format = selectedExportType
        let languages = pdfLanguage.sections()
        let csv = csvLanguage
        let marker = format == .csv ? (csv?.rawValue ?? "legacy") : languages.map(\.rawValue).joined(separator: "_")
        let prefix = format == .csv ? "headache_butler_health_data" : "headache_butler_data_export"
        let range = selection.dateRange
        let filename = "\(prefix)_\(marker)_\(formatDate(range.start))_to_\(formatDate(range.end))_\(request.uuidString).\(format.rawValue)"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        activeExport = request
        errorMessage = nil

        Task { @MainActor in
            defer { if activeExport == request { activeExport = nil } }
            do {
                guard activeExport == request, PremiumManager.shared.isFeatureAvailable(.dataExport) else { return }
                let data: Data
                switch format {
                case .csv:
                    data = CSVExporter().exportCompleteHealthData(
                        selection.attacks, healthEvents: selection.healthEvents,
                        analytics: AnalyticsEngine(modelContext: modelContext),
                        dateRange: (range.start, range.end), userProfile: userProfile,
                        format: csv.map(CSVFormat.localized) ?? .legacySimplifiedChinese, labels: labels
                    )
                case .pdf:
                    let snapshot = ReportSnapshot(attacks: selection.attacks, userProfile: userProfile,
                                                  dateRange: range, healthEvents: selection.healthEvents, labels: labels)
                    data = try MedicalReportGenerator(modelContext: modelContext)
                        .generateReport(snapshot: snapshot, languages: languages)
                }
                guard !data.isEmpty else { throw CocoaError(.fileWriteUnknown) }
                try await Task.detached(priority: .userInitiated) {
                    try data.write(to: url, options: [.atomic, .completeFileProtection])
                }.value
                guard activeExport == request, PremiumManager.shared.isFeatureAvailable(.dataExport) else {
                    try? FileManager.default.removeItem(at: url)
                    return
                }
                exportFileURL = url
                showShareSheet = true
            } catch {
                try? FileManager.default.removeItem(at: url)
                if activeExport == request { errorMessage = Copy.text("export.retry") }
            }
        }
    }

    private func cancelPendingExport() {
        activeExport = nil
        errorMessage = nil
        if !showShareSheet { cleanupExportState() }
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date.displaySecond)
    }

    /// 清理导出状态，删除临时文件
    private func cleanupExportState() {
        if let fileURL = exportFileURL {
            try? FileManager.default.removeItem(at: fileURL)
        }
        exportFileURL = nil
    }
}

// MARK: - 支持类型

/// 导出类型
enum ExportType: String, CaseIterable, Identifiable {
    case csv = "csv"
    case pdf = "pdf"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .csv: return "CSV"
        case .pdf: return "PDF"
        }
    }

    var icon: String {
        switch self {
        case .csv: return "tablecells"
        case .pdf: return "doc.fill"
        }
    }

    var description: String {
        switch self {
        case .csv: return Copy.text("export.csv")
        case .pdf: return Copy.text("export.pdf")
        }
    }
}

// MARK: - Share Sheet

struct ShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]
    var onComplete: (() -> Void)?

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
        controller.completionWithItemsHandler = { _, _, _, _ in
            onComplete?()
        }
        return controller
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - Preview

#Preview("数据导出") {
    NavigationStack { DataExportView() }
        .modelContainer(for: [AttackRecord.self, HealthEvent.self, UserProfile.self], inMemory: true)
}

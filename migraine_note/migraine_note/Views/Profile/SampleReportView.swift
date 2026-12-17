import SwiftUI

struct SampleReportView: View {
    private let report = SampleReport.followUp
    @State private var selection = ReportLanguage.followApp

    private var primary: AppLanguage { selection.sections().first ?? .current }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                Text(Copy.text("sample.intro", in: primary))
                    .font(.body)
                    .foregroundStyle(Color.journalMuted)

                ReportOptionMenu(
                    title: Copy.text("sample.language", in: primary),
                    value: selection.menuName,
                    selection: $selection
                ) {
                    ForEach(ReportLanguage.allCases, id: \.self) { option in
                        Text(option.menuName).tag(option)
                    }
                }
                .accessibilityIdentifier("sampleReport.language")

                let languages = selection.sections()
                if languages.count > 1 {
                    Text(Copy.text("pdf.sameData", in: primary))
                        .font(.footnote)
                        .foregroundStyle(Color.journalMuted)
                }
                ForEach(languages, id: \.self) { language in
                    let first = language == primary
                    if languages.count > 1 {
                        Label(language.menuName + " · " + Copy.text("sample.badge", in: language), systemImage: "info.circle")
                            .font(.headline)
                            .accessibilityAddTraits(.isHeader)
                    }
                    SampleReportSection(report: report, language: language,
                                        prefix: first ? "sampleReport." : "sampleReport.second.")
                        .environment(\.locale, language.locale)
                }
            }
            .padding(Spacing.md)
            .frame(maxWidth: 620, alignment: .leading)
            .frame(maxWidth: .infinity)
            .foregroundStyle(Color.textPrimary)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            Label(Copy.text("sample.badge", in: primary), systemImage: "info.circle")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.textPrimary)
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.sm)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.journalTint.opacity(0.12), in: Rectangle())
                .background(Color.backgroundPrimary)
                .overlay(alignment: .bottom) { Divider() }
                .accessibilityAddTraits(.isHeader)
                .accessibilitySortPriority(100)
                .accessibilityIdentifier("sampleReport.badge")
        }
        .background(Color.journalCanvas.ignoresSafeArea())
        .toolbar(.hidden, for: .tabBar)
        .navigationTitle(Copy.text("sample.title", in: primary))
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct SampleReportSection: View {
    let report: SampleReport
    let language: AppLanguage
    let prefix: String

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                heading(copy("sample.period"))
                Text("\(report.dateRange.start.formatted(dateFormat)) \(copy("sample.to")) \(report.dateRange.end.formatted(dateFormat))")
                    .font(.body.weight(.medium))
                    .accessibilityIdentifier(prefix + "period")
            }
            .journalPanel()

            VStack(alignment: .leading, spacing: Spacing.sm) {
                heading(copy("sample.summary"))
                let summary = report.summary
                ReportMetricRow(label: copy("report.days"), value: "\(summary.attackDayCount)")
                    .accessibilityIdentifier(prefix + "attackDays")
                ReportMetricRow(label: copy("sample.attacks"), value: "\(summary.attackCount)")
                    .accessibilityIdentifier(prefix + "attacks")
                ReportMetricRow(
                    label: copy("sample.averagePain"),
                    value: summary.intensityText(language: language, locale: language.locale)
                )
                    .accessibilityIdentifier(prefix + "intensity")
                ReportMetricRow(label: copy("sample.medicationDays"), value: "\(summary.medicationDayCount)")
                    .accessibilityIdentifier(prefix + "medicationDays")

                Text(copy("sample.statMethod") + " " + copy("sample.ratedOnly"))
                    .font(.footnote)
                    .foregroundStyle(Color.journalMuted)
                    .padding(.top, Spacing.xs)
            }
            .journalPanel()

            VStack(alignment: .leading, spacing: Spacing.sm) {
                heading(copy("sample.attackExcerpt"))
                ForEach(report.attacks.reversed(), id: \.startedAt) { attack in
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(attack.startedAt.formatted(detailDateFormat))
                            .font(.body.weight(.medium))
                        let medication = attack.medicationCount > 0 ? copy("sample.withMedication") : copy("sample.withoutMedication")
                        Text("\(copy("sample.intensityLabel")) \(attack.painIntensity)/10 · \(medication)")
                            .font(.subheadline)
                            .foregroundStyle(Color.journalMuted)
                    }
                    .accessibilityElement(children: .combine)
                    .padding(.vertical, Spacing.xs)
                }
            }
            .journalPanel()

            Text(copy("sample.disclaimer"))
                .font(.footnote)
                .foregroundStyle(Color.journalMuted)
        }
    }

    private func copy(_ key: String) -> String {
        Copy.text(key, in: language)
    }

    private var reportCalendar: Calendar {
        var calendar = report.calendar
        calendar.locale = Locale(identifier: language.localeIdentifier)
        return calendar
    }

    private var dateFormat: Date.FormatStyle {
        Date.FormatStyle(date: .long, time: .omitted, locale: Locale(identifier: language.localeIdentifier),
                         calendar: reportCalendar, timeZone: report.calendar.timeZone)
    }

    private var detailDateFormat: Date.FormatStyle {
        Date.FormatStyle(date: .abbreviated, time: .shortened, locale: Locale(identifier: language.localeIdentifier),
                         calendar: reportCalendar, timeZone: report.calendar.timeZone)
    }

    private func heading(_ title: String) -> some View {
        Text(title)
            .font(.headline)
            .accessibilityAddTraits(.isHeader)
    }
}

struct ReportMetricRow: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let label: String
    let value: String

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Spacing.sm))

        layout {
            Text(label)
                .foregroundStyle(Color.journalMuted)
            if !typeSize.isAccessibilitySize {
                Spacer(minLength: 0)
            }
            Text(value)
                .fontWeight(.semibold)
                .foregroundStyle(Color.textPrimary)
        }
        .font(.body)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(value)
    }
}

#Preview {
    NavigationStack { SampleReportView() }
}

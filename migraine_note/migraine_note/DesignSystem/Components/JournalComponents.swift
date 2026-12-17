import SwiftUI

extension Color {
    static let journalTint = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.43, green: 0.85, blue: 0.78, alpha: 1)
            : UIColor(red: 0.02, green: 0.40, blue: 0.37, alpha: 1)
    })
    static let journalCanvas = Color(uiColor: .systemGroupedBackground)
    static let journalSurface = Color(uiColor: .secondarySystemGroupedBackground)
    static let journalMuted = Color.textPrimary.opacity(0.68)
}

extension View {
    func journalPanel() -> some View {
        padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.journalSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct JournalHeading: View {
    let title: String
    var detail: String? = nil

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.largeTitle.bold()).fixedSize()
                Spacer(minLength: 12)
                if let detail { Text(detail).font(.subheadline).foregroundStyle(Color.journalMuted).fixedSize() }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.largeTitle.bold())
                if let detail { Text(detail).font(.subheadline).foregroundStyle(Color.journalMuted) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

struct JournalMetric: View {
    let title: String
    let value: String
    var unit: String = ""
    var icon: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                if let icon {
                    Image(systemName: icon)
                        .foregroundStyle(Color.journalTint)
                        .accessibilityHidden(true)
                }
                Text(title).foregroundStyle(Color.journalMuted)
            }
            .font(.subheadline)
            .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.title2.bold()).monospacedDigit()
                if !unit.isEmpty && value != "—" {
                    Text(unit).font(.caption).foregroundStyle(Color.journalMuted)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(value == "—" ? Copy.text("common.noData", in: .current) : "\(value) \(unit)")
    }
}

struct JournalRecordRow: View {
    let item: TimelineItemType
    @Environment(\.dynamicTypeSize) private var typeSize

    private var title: String {
        switch item {
        case .attack(let attack):
            let locations = attack.painLocations.map { $0.localizedName() }.joined(separator: AppLanguage.current == .english ? ", " : "、")
            return locations.isEmpty ? Copy.text("record.attack") : locations
        case .healthEvent(let event): return event.localizedTitle
        }
    }

    private var detail: String {
        let style = Date.FormatStyle.dateTime.month().day().hour().minute().locale(AppLanguage.dateLocale)
        let sameYear = Calendar.current.isDate(item.eventDate, equalTo: .now, toGranularity: .year)
        let date = item.eventDate.formatted(sameYear ? style : style.year())
        switch item {
        case .attack(let attack):
            if attack.isOngoing { return "\(date) · \(Copy.text("record.ongoing"))" }
            if attack.painIntensity == 0 { return "\(date) · \(Copy.text("record.missingScore"))" }
            let minutes = max(0, Int((attack.duration ?? 0) / 60))
            let duration = minutes > 0 ? Copy.counted("unit.minutes", minutes) : Copy.text("home.lessThanMinute")
            return "\(date) · \(duration)"
        case .healthEvent(let event):
            return [date, event.localizedDetail].compactMap { $0 }.joined(separator: " · ")
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            Group {
                switch item {
                case .attack(let attack):
                    if attack.painIntensity > 0 {
                        Text("\(attack.painIntensity)").font(.title3.bold())
                            .accessibilityLabel(Copy.format("a11y.score", Int64(attack.painIntensity)))
                    } else {
                        Image(systemName: "timer").accessibilityLabel(Copy.text("record.timeOnly"))
                    }
                case .healthEvent(let event):
                    Image(systemName: event.eventType.icon).accessibilityHidden(true)
                }
            }
            .foregroundStyle(Color.journalTint)
            .frame(minWidth: 44, minHeight: 44)
            .background(Color.journalTint.opacity(0.1), in: RoundedRectangle(cornerRadius: 13))

            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.body.weight(.medium)).foregroundStyle(Color.textPrimary)
                Text(detail).font(.subheadline).foregroundStyle(Color.journalMuted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !typeSize.isAccessibilitySize {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.secondary)
                    .accessibilityHidden(true)
            }
        }
        .multilineTextAlignment(.leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

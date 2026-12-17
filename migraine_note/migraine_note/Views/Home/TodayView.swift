import SwiftUI

struct TodayView: View {
    let model: HomeViewModel
    let weatherManager: WeatherManager
    let openCalendar: () -> Void
    let record: () -> Void
    let addEvent: () -> Void
    let openItem: (TimelineItemType) -> Void
    let requestDelete: (TimelineItemType) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    private var ongoing: AttackRecord? { model.ongoingAttack }

    var body: some View {
        VStack(alignment: .leading, spacing: typeSize.isAccessibilitySize ? 14 : 20) {
            JournalHeading(
                title: Copy.text("home.today", in: .current),
                detail: Date.now.formatted(.dateTime.month().day()
                    .weekday(typeSize.isAccessibilitySize ? .abbreviated : .wide)
                    .locale(AppLanguage.dateLocale))
            )
            actions
            month
            if !model.recentTimelineItems.isEmpty { recent }
            weather
        }
        .padding(.horizontal, 18)
        .padding(.top, typeSize.isAccessibilitySize ? 4 : 12)
        .padding(.bottom, 28)
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity)
    }

    private var actions: some View {
        VStack(alignment: .leading, spacing: typeSize.isAccessibilitySize ? 12 : 16) {
            if !typeSize.isAccessibilitySize { attackStatus }
            Button(action: record) {
                HStack(spacing: 14) {
                    if !typeSize.isAccessibilitySize {
                        Image(systemName: ongoing == nil ? "plus.circle.fill" : "square.and.pencil")
                            .font(.title)
                            .accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(LocalizedStringKey(ongoing == nil ? "home.log" : "home.complete"))
                            .font(.title3.bold())
                        if ongoing == nil || !typeSize.isAccessibilitySize {
                            Text(LocalizedStringKey(ongoing == nil ? "home.recordHint" : "home.completeHint"))
                                .font(typeSize.isAccessibilitySize ? .footnote : .subheadline)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    if !typeSize.isAccessibilitySize {
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.subheadline.bold())
                            .accessibilityHidden(true)
                    }
                }
                .multilineTextAlignment(.leading)
                .padding(.horizontal, 18)
                .padding(.vertical, typeSize.isAccessibilitySize ? 12 : 18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .foregroundStyle(.white)
                .background(Color.actionTeal, in: RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(ongoing == nil ? "home.log" : "home.complete"))
            .accessibilityHint(Text("record.required"))
            .accessibilityIdentifier("home.record")

            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 12))
            layout {
                Button {
                    if let attack = ongoing {
                        model.quickEndRecording(attack)
                    } else {
                        model.quickStartRecording()
                    }
                } label: {
                    shortcut(ongoing == nil ? "home.start" : "home.stop", symbol: ongoing == nil ? "timer" : "stop.circle")
                }
                .accessibilityHint(Text(ongoing == nil ? "home.timerHint" : "home.timerEndHint"))
                .accessibilityIdentifier("home.quickRecord")

                // 大字号下先显示计时按钮，避免新增的多行状态把结束操作推到屏外。
                if typeSize.isAccessibilitySize { attackStatus }

                Button(action: addEvent) {
                    shortcut("home.healthEvent", symbol: "heart.text.square")
                }
                .accessibilityIdentifier("home.healthEvent")
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var attackStatus: some View {
        if let attack = ongoing {
            VStack(alignment: .leading, spacing: 8) {
                Label("home.attackOngoing", systemImage: "timer").font(.headline)
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    let minutes = max(Int(context.date.timeIntervalSince(attack.startTime) / 60), 0)
                    let start = attack.startTime.formatted(Date.FormatStyle(
                        date: Calendar.current.isDateInToday(attack.startTime) ? .omitted : .abbreviated,
                        time: .shortened, locale: AppLanguage.dateLocale
                    ))
                    let duration = minutes < 1
                        ? String(localized: "home.lessThanMinute", bundle: .main)
                        : Copy.counted("home.durationMinutes", minutes)
                    Text("\(start) · \(duration)")
                        .font(typeSize.isAccessibilitySize ? .subheadline : .body)
                        .monospacedDigit()
                        .foregroundStyle(Color.journalMuted)
                }
            }
        } else if model.streakDays > 0 {
            Label(Copy.counted("home.daysSinceAttack", model.streakDays), systemImage: "leaf")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.journalTint)
        }
    }

    private func shortcut(_ title: String, symbol: String) -> some View {
        HStack(spacing: 8) {
            if typeSize < .accessibility5 {
                Image(systemName: symbol).accessibilityHidden(true)
            }
            Text(LocalizedStringKey(title)).fixedSize(horizontal: false, vertical: true)
        }
        .font(.body.weight(.semibold))
        .foregroundStyle(Color.journalTint)
        .padding(.horizontal, typeSize.isAccessibilitySize ? 12 : 0)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, minHeight: 54)
        .background(Color.journalSurface, in: RoundedRectangle(cornerRadius: 14))
        .contentShape(Rectangle())
    }

    private var month: some View {
        let stats = model.monthlyMedicationStats ?? .empty
        let columns = [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 275 : 128), spacing: 12)]
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("home.monthOverview").font(.title3.bold()).accessibilityAddTraits(.isHeader)
                Spacer()
                if PremiumManager.shared.isFeatureAvailable(.advancedAnalytics) {
                    Button(action: openCalendar) {
                    Label("home.calendar", systemImage: "calendar").frame(minHeight: 44)
                    }
                    .accessibilityIdentifier("home.calendar")
                }
            }
            LazyVGrid(columns: columns, alignment: .leading, spacing: 20) {
                JournalMetric(title: Copy.text("report.days", in: .current), value: "\(model.monthlyAttackDays)", unit: Copy.counted("unit.days", model.monthlyAttackDays), icon: "calendar")
                JournalMetric(title: Copy.text("home.averageIntensity", in: .current), value: model.monthlyAverageIntensity == 0 ? "—" : String(format: "%.1f", model.monthlyAverageIntensity), unit: "/10", icon: "waveform.path.ecg")
                JournalMetric(title: Copy.text("home.acuteMedicationDays", in: .current), value: "\(stats.acuteMedicationDays)", unit: Copy.counted("unit.days", stats.acuteMedicationDays), icon: "pills")
                JournalMetric(title: Copy.text("home.acuteMedicationCount", in: .current), value: "\(stats.acuteMedicationCount)", unit: Copy.counted("unit.times", stats.acuteMedicationCount), icon: "cross.case")
                if stats.hasPreventiveMedication {
                    JournalMetric(title: Copy.text("home.preventiveMedicationDays", in: .current), value: "\(stats.preventiveMedicationDays)", unit: Copy.counted("unit.days", stats.preventiveMedicationDays))
                    JournalMetric(title: Copy.text("home.preventiveMedicationCount", in: .current), value: "\(stats.preventiveMedicationCount)", unit: Copy.counted("unit.times", stats.preventiveMedicationCount))
                }
                if stats.hasTCMTreatment {
                    JournalMetric(title: Copy.text("home.tcmTreatment", in: .current), value: "\(stats.tcmTreatmentCount)", unit: Copy.counted("unit.times", stats.tcmTreatmentCount))
                }
                if stats.hasSurgery {
                    JournalMetric(title: Copy.text("home.surgery", in: .current), value: "\(stats.surgeryCount)", unit: Copy.counted("unit.times", stats.surgeryCount))
                }
            }
            .journalPanel()
        }
    }

    private var recent: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("home.recent").font(.title3.bold()).accessibilityAddTraits(.isHeader)
                Spacer()
                Button {
                    NotificationCenter.default.post(name: NSNotification.Name("SwitchToRecordListTab"), object: nil)
                } label: {
                    Text("home.viewEntries").frame(minHeight: 44).contentShape(Rectangle())
                }
            }
            VStack(spacing: 0) {
                ForEach(model.recentTimelineItems.prefix(5)) { item in
                    if item.id != model.recentTimelineItems.first?.id { Divider().padding(.leading, 56) }
                    Button { openItem(item) } label: {
                        JournalRecordRow(item: item).padding(.vertical, 12)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("common.delete", systemImage: "trash", role: .destructive) { requestDelete(item) }
                    }
                }
            }
            .padding(.horizontal, 16)
            .background(Color.journalSurface, in: RoundedRectangle(cornerRadius: 18))
        }
    }

    @ViewBuilder private var weather: some View {
        if weatherManager.isLocationNotDetermined || model.isLocationDenied {
            Button {
                if weatherManager.isLocationNotDetermined {
                    weatherManager.requestLocationAuthorization()
                } else if let settings = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(settings)
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "cloud.sun").font(.title2).foregroundStyle(Color.journalTint)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("home.localWeather").font(.headline).foregroundStyle(Color.textPrimary)
                        Text(weatherManager.isLocationNotDetermined ? "home.allowLocation" : "home.openSettings")
                            .font(.subheadline).foregroundStyle(Color.journalMuted)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(Color.secondary)
                }
                .journalPanel()
            }
            .buttonStyle(.plain)
        } else {
            WeatherInsightCard(weather: model.currentWeather, error: model.weatherError,
                               isRefreshing: model.isRefreshingWeather, onRefresh: model.refreshWeather)
        }
    }
}

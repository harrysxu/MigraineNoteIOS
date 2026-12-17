import Foundation
import SwiftData
import UIKit

@MainActor
final class MedicalReportGenerator {
    enum ReportError: Error { case invalidLanguages }

    // Keep the existing entry point. Neither initializer retains a model context.
    init(modelContext: ModelContext) {}
    init() {}

    func generateReport(
        attacks: [AttackRecord],
        userProfile: UserProfile?,
        dateRange: DateInterval,
        healthEvents: [HealthEvent] = []
    ) throws -> Data {
        let snapshot = ReportSnapshot(attacks: attacks, userProfile: userProfile, dateRange: dateRange,
                                      healthEvents: healthEvents)
        return try generateReport(snapshot: snapshot, languages: [.simplified])
    }

    func generateReport(snapshot: ReportSnapshot, languages: [AppLanguage]) throws -> Data {
        guard let first = languages.first, languages.count == 1 ||
                languages == [.simplified, .english] || languages == [.traditional, .english] else {
            throw ReportError.invalidLanguages
        }
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [
            kCGPDFContextTitle as String: languages.map { Copy.text("pdf.title", in: $0) }.joined(separator: " / "),
            kCGPDFContextAuthor as String: Copy.text("app.name", in: first),
            kCGPDFContextSubject as String: Copy.text("report.summary", in: first),
            kCGPDFContextCreator as String: Copy.text("app.name", in: first)
        ]
        let renderer = UIGraphicsPDFRenderer(bounds: ReportPages.bounds, format: format)
        return renderer.pdfData { context in
            var page = 0
            for language in languages {
                let section = ReportPages(snapshot: snapshot, language: language, context: context, page: page)
                section.render(bilingual: languages.count == 2)
                page = section.page
            }
        }
    }

    func getMonthlyTrendData(attacks: [AttackRecord], dateRange: (Date, Date)) -> [MonthlyTrendItem] {
        guard dateRange.0 <= dateRange.1 else { return [] }
        let months = ReportCharts.months(
            dates: attacks.map(\.startTime), range: DateInterval(start: dateRange.0, end: dateRange.1), calendar: .current
        )
        let formatter = DateFormatter()
        formatter.locale = AppLanguage.simplified.locale
        formatter.calendar = .current
        formatter.dateFormat = "M月"
        return months.map { MonthlyTrendItem(monthName: formatter.string(from: $0.date), attackDays: $0.days) }
    }
}

struct MonthlyTrendItem {
    let monthName: String
    let attackDays: Int
}

/// A section is always rendered from an immutable selection and starts on a new page.
@MainActor
private final class ReportPages {
    static let bounds = CGRect(x: 0, y: 0, width: 595.2, height: 841.8)
    private let left: CGFloat = 42
    private let top: CGFloat = 57
    private let bottom: CGFloat = 768
    private var width: CGFloat { Self.bounds.width - 2 * left }
    private var y: CGFloat = 0
    private(set) var page: Int
    private let snapshot: ReportSnapshot
    private let language: AppLanguage
    private let context: UIGraphicsPDFRendererContext
    private var cg: CGContext { context.cgContext }
    private let longDate = DateFormatter()
    private let timestamp = DateFormatter()
    private let tableDate = DateFormatter()
    private let monthDate = DateFormatter()
    private let body = UIFont.systemFont(ofSize: 10.5)
    private let small = UIFont.systemFont(ofSize: 9)
    private let header = UIFont.systemFont(ofSize: 9, weight: .semibold)
    private let heading = UIFont.systemFont(ofSize: 14, weight: .semibold)
    // Fixed inks on white paper, including when the app uses the dark appearance.
    private let ink = UIColor(red: 0.08, green: 0.15, blue: 0.19, alpha: 1)
    private let muted = UIColor(red: 0.25, green: 0.32, blue: 0.36, alpha: 1)
    private let accent = UIColor(red: 0.06, green: 0.36, blue: 0.38, alpha: 1)
    private let rule = UIColor(red: 0.77, green: 0.83, blue: 0.84, alpha: 1)
    private let tint = UIColor(red: 0.91, green: 0.95, blue: 0.95, alpha: 1)

    init(snapshot: ReportSnapshot, language: AppLanguage, context: UIGraphicsPDFRendererContext, page: Int) {
        self.snapshot = snapshot
        self.language = language
        self.context = context
        self.page = page
        for formatter in [longDate, timestamp, tableDate, monthDate] {
            formatter.locale = language.locale
            formatter.calendar = snapshot.calendar
            formatter.timeZone = snapshot.calendar.timeZone
        }
        longDate.dateStyle = .long
        timestamp.dateFormat = "yyyy-MM-dd HH:mm"
        tableDate.dateFormat = "yyyy/MM/dd HH:mm"
        monthDate.dateFormat = "yyyy-MM"
    }

    func render(bilingual: Bool) {
        beginPage()
        paragraph(text("pdf.title"), font: .systemFont(ofSize: 22, weight: .bold), gap: 5)
        let range = snapshot.dateRange
        let from = longDate.string(from: range.start.displaySecond)
        let to = longDate.string(from: range.end.displaySecond)
        paragraph(pair("report.period", "\(from) \(text("sample.to")) \(to)"), font: body)
        paragraph(snapshot.timeZoneIdentifier + "   ·   " + text("report.original"), font: small, color: muted)
        if bilingual {
            paragraph(text("pdf.sameData"), font: small, color: accent)
        }
        drawSummary()
        if let profile = snapshot.profile { drawProfile(profile) }
        if !snapshot.attacks.isEmpty { drawStatistics() }
        if !snapshot.healthEvents.isEmpty { drawHealthStatistics() }
        if !snapshot.attacks.isEmpty { drawAttackRows() }
        if !snapshot.healthEvents.isEmpty { drawEventRows() }
    }

    private func text(_ key: String) -> String {
        Copy.text(key, in: language)
    }

    private func pair(_ key: String, _ value: String) -> String {
        text(key) + (language == .english ? ": " : "：") + value
    }

    private func days(_ value: Int) -> String {
        Copy.format("export.daysValue", in: language, Int64(value))
    }

    private func times(_ value: Int) -> String {
        Copy.format("export.attacksValue", in: language, Int64(value))
    }

    private func number(_ value: Double) -> String {
        String(format: "%.1f", locale: language.locale, value)
    }

    private func percentage(_ count: Int, total: Int) -> String {
        guard total > 0 else { return "—" }
        return number(100 * Double(count) / Double(total)) + "%"
    }

    private func duration(_ value: TimeInterval) -> String {
        guard value.isFinite, value >= 0 else { return "—" }
        return number(value / 60) + " " + text("pdf.minute")
    }

    private func label(_ raw: String, _ category: LabelCategory) -> String {
        snapshot.label(raw, category: category, language: language)
    }

    private func location(_ raw: String) -> String {
        PainLocation(rawValue: raw)?.localizedName(in: language) ?? raw
    }

    private func paint(_ string: String, _ rect: CGRect, font: UIFont, color: UIColor? = nil) {
        ReportTableLayout.draw(string, in: rect, font: font, color: color ?? ink, context: cg)
    }

    private func beginPage() {
        context.beginPage()
        page += 1
        cg.setFillColor(UIColor.white.cgColor)
        cg.fill(Self.bounds)
        cg.setFillColor(rule.cgColor)
        for line in [CGFloat(43), bottom + 9] {
            cg.fill(CGRect(x: left, y: line, width: width, height: 0.7))
        }
        paint(text("app.name"), CGRect(x: left, y: 25, width: width * 0.48, height: 16), font: header, color: accent)
        let languageLine = pair("report.language", language.menuName)
        let pageLine = Copy.format("pdf.page", in: language, Int64(page))
        let generated = pair("pdf.generated", timestamp.string(from: snapshot.generatedAt.displaySecond))
        let footerFont = UIFont.systemFont(ofSize: 8.5)
        paint(generated, CGRect(x: left, y: 784, width: width - 90, height: 15), font: footerFont, color: muted)
        paint(text("report.disclaimer"), CGRect(x: left, y: 800, width: width, height: 30),
              font: footerFont, color: muted)
        for (value, top) in [(languageLine, CGFloat(25)), (pageLine, CGFloat(784))] {
            let length = ceil(value.size(withAttributes: [.font: header]).width) + 3
            paint(value, CGRect(x: left + width - length, y: top, width: length, height: 16), font: header, color: muted)
        }
        y = self.top
    }

    private func ensure(_ height: CGFloat) {
        if y + height > bottom { beginPage() }
    }

    private func paragraph(_ value: String, font: UIFont, color: UIColor? = nil, gap: CGFloat = 4) {
        let lines = ReportTableLayout.visibleSlices(value, width: width, height: bottom - top, font: font, padding: 0)
        for line in lines {
            let height = ReportTableLayout.rowHeight(texts: [line], widths: [width], font: font, padding: 0)
            ensure(height)
            paint(line, CGRect(x: left, y: y, width: width, height: height), font: font, color: color)
            y += height + gap
        }
    }

    private func section(_ key: String, keep: CGFloat = 32) {
        ensure(keep + 37)
        if y > top { y += 10 }
        paragraph(text(key), font: heading, color: accent, gap: 7)
    }

    private func row(_ key: String, _ value: String) {
        paragraph(pair(key, value), font: body)
    }

    private func drawSummary() {
        let summary = snapshot.summary
        section("report.summary", keep: 100)
        row("pdf.total", times(summary.attackCount))
        row("report.days", days(summary.attackDayCount))
        row("report.intensity", summary.intensityText(language: language, locale: language.locale))
        if summary.ratedCount < summary.attackCount {
            paragraph(Copy.format("pdf.rated", in: language, Int64(summary.ratedCount)), font: small, color: muted)
        }
        row("pdf.attackMeds", days(summary.medicationDayCount))
        row("pdf.medsTotal", times(snapshot.attacks.reduce(0) { $0 + $1.medications.count }))
        paragraph(text("report.method"), font: small, color: muted)
        paragraph(text("sample.ratedOnly"), font: small, color: muted)
        let durations = snapshot.attacks.compactMap(\.duration)
        if let shortest = durations.min(), let longest = durations.max() {
            row("cal.avg", duration(durations.reduce(0, +) / Double(durations.count)))
            row("pdf.durationMin", duration(shortest))
            row("pdf.durationMax", duration(longest))
        }
    }

    private func drawProfile(_ profile: ReportProfileSnapshot) {
        section("pdf.profile")
        if let name = profile.name, !name.isEmpty { row("pdf.name", name) }
        if let age = profile.age { row("pdf.age", String(age)) }
        if let gender = profile.gender {
            let values = [Gender.male.rawValue: "pdf.male", Gender.female.rawValue: "pdf.female",
                          Gender.other.rawValue: "pdf.other"]
            row("pdf.gender", values[gender].map { text($0) } ?? gender)
        }
        if let blood = profile.bloodType {
            row("pdf.blood", language == .english ? blood.replacingOccurrences(of: "型", with: "") : blood)
        }
        if let height = profile.height { row("pdf.height", number(height) + " cm") }
        if let weight = profile.weight { row("pdf.weight", number(weight) + " kg") }
        if let bmi = profile.bmi { paragraph("BMI  " + number(bmi), font: body) }
        if let age = profile.onsetAge { row("pdf.onset", String(age)) }
        if let raw = profile.migraineType {
            let values = [MigraineType.withoutAura.rawValue: "pdf.withoutAura", MigraineType.withAura.rawValue: "pdf.withAura",
                          MigraineType.chronic.rawValue: "pdf.chronic", MigraineType.menstrual.rawValue: "pdf.menstrual",
                          MigraineType.other.rawValue: "pdf.other"]
            row("pdf.migraineType", values[raw].map { text($0) } ?? raw)
        }
        if profile.familyHistory { row("pdf.family", text("detail.yes")) }
        if let value = profile.allergies, !value.isEmpty { row("pdf.allergies", value) }
        if let value = profile.notes, !value.isEmpty { row("detail.notes", value) }
    }

    private func drawStatistics() {
        let attacks = snapshot.attacks
        let summary = snapshot.summary
        let charts = snapshot.charts
        let medications = attacks.flatMap(\.medications)
        if !medications.isEmpty {
            section("pdf.nsaid")
            var usage: [String: Set<Date>] = [:]
            for attack in attacks {
                let date = snapshot.calendar.startOfDay(for: attack.startedAt)
                for medication in attack.medications {
                    if let category = medication.category { usage[category, default: []].insert(date) }
                }
            }
            row("pdf.nsaidDays", days(usage[MedicationCategory.nsaid.rawValue]?.count ?? 0))
            row("pdf.triptanDays", days(usage[MedicationCategory.triptan.rawValue]?.count ?? 0))
            row("pdf.opioidDays", days(usage[MedicationCategory.opioid.rawValue]?.count ?? 0))
        }
        if summary.ratedCount > 0 {
            let labels = [text("pdf.mild") + " (1–3)", text("pdf.moderate") + " (4–6)", text("pdf.severe") + " (7–10)"]
            chart("pdf.intensity", labels: labels, values: charts.intensity, unit: text("report.attacks"))
        }
        chart("pdf.monthly", labels: charts.months.map { monthDate.string(from: $0.date) },
              values: charts.months.map(\.days), unit: text("report.days"))
        chart("pdf.hours", labels: (0..<24).map { String($0) }, values: charts.hours, unit: text("report.attacks"))
        let order = (0..<7).map { (snapshot.calendar.firstWeekday - 1 + $0) % 7 }
        let weekdays = longDate.shortWeekdaySymbols ?? []
        chart("pdf.weekday", labels: order.map { weekdays.indices.contains($0) ? weekdays[$0] : String($0 + 1) },
              values: order.map { charts.weekdays[$0] }, unit: text("report.attacks"))

        frequencies("record.location", values: attacks.flatMap(\.locations), limit: 5) { location($0) }
        frequencies("detail.quality", values: attacks.flatMap(\.qualities)) { label($0, .painQuality) }
        frequencies("record.triggers", values: attacks.flatMap(\.triggers), total: attacks.count, limit: 10) { label($0, .trigger) }
        frequencies("record.symptoms", values: attacks.flatMap(\.symptoms), total: attacks.count) { label($0, .symptom) }
        let aura = attacks.filter(\.hasAura)
        section("record.aura")
        row("pdf.aura", times(aura.count) + "  (" + percentage(aura.count, total: attacks.count) + ")")
        frequencies("detail.hasAura", values: aura.flatMap(\.auraTypes), total: aura.count) { label($0, .aura) }
        frequencies("pdf.medGroups", values: medications.compactMap(\.category), total: medications.count) { raw in
            guard let category = MedicationCategory(rawValue: raw) else { return raw }
            return text("medicine.\(category)")
        }
        frequencies("pdf.commonMeds", values: medications.compactMap(\.name), total: medications.count, limit: 5) { $0 }
    }

    private func frequencies(
        _ key: String, values: [String], total: Int? = nil, limit: Int = .max, display: (String) -> String
    ) {
        guard !values.isEmpty else { return }
        var counts: [String: Int] = [:]
        for value in values { counts[value, default: 0] += 1 }
        let ordered = counts.sorted {
            if $0.value == $1.value { return $0.key < $1.key }
            return $0.value > $1.value
        }
        for (index, entry) in ordered.prefix(limit).enumerated() {
            let percent = percentage(entry.value, total: total ?? values.count)
            let line = "\(display(entry.key))   ·   \(times(entry.value))  (\(percent))"
            if index == 0 {
                let height = ReportTableLayout.rowHeight(texts: [line], widths: [width], font: body, padding: 0)
                section(key, keep: min(height, bottom - top - 37))
            }
            paragraph(line, font: body)
        }
    }

    private func drawHealthStatistics() {
        let events = snapshot.healthEvents
        let range = snapshot.dateRange
        let total = ReportSummary.inclusiveDays(from: range.start, to: range.end, calendar: snapshot.calendar)
        let medications = events.filter { $0.type == HealthEventType.medication.rawValue }
        let count = Set(medications.map { snapshot.calendar.startOfDay(for: $0.date) }).count
        section("pdf.eventsMeds", keep: 88)
        row("pdf.totalDays", days(total))
        row("report.medicationDays", days(count))
        row("pdf.noMedication", days(max(0, total - count)))
        row("pdf.medPercent", percentage(count, total: total))
        let treatments = events.filter { $0.type == HealthEventType.tcmTreatment.rawValue }
        if !treatments.isEmpty {
            section("pdf.tcm")
            row("pdf.times", times(treatments.count))
            let durations = treatments.compactMap(\.duration)
            if !durations.isEmpty { row("cal.avg", duration(durations.reduce(0, +) / Double(durations.count))) }
            for (name, group) in Dictionary(grouping: treatments, by: { $0.treatment ?? "—" }).sorted(by: { $0.key < $1.key }) {
                paragraph("\(name)   ·   \(times(group.count))  (\(percentage(group.count, total: treatments.count)))", font: body)
            }
        }
    }

    /// Vector bars keep labels searchable and legible on paper in every supported language.
    private func chart(_ title: String, labels: [String], values: [Int], unit: String) {
        guard !values.isEmpty, labels.count == values.count else { return }
        section(title, keep: 134)
        paragraph(unit, font: small, color: muted)
        let column = width / CGFloat(values.count)
        let barWidth = min(column * 0.62, 65)
        let maxValue = CGFloat(max(1, values.max() ?? 0))
        let baseline = y + 87
        cg.setFillColor(rule.cgColor)
        cg.fill(CGRect(x: left, y: baseline, width: width, height: 0.6))
        for index in values.indices {
            let center = left + (CGFloat(index) + 0.5) * column
            let height = 68 * CGFloat(values[index]) / maxValue
            if height > 0 {
                cg.setFillColor(accent.cgColor)
                cg.fill(CGRect(x: center - barWidth / 2, y: baseline - height, width: barWidth, height: height))
            }
            for (label, line) in [(String(values[index]), baseline - height - 14), (labels[index], baseline + 5)] {
                let font = UIFont.systemFont(ofSize: values.count > 16 ? 8 : 9)
                let length = ceil(label.size(withAttributes: [.font: font]).width) + 2
                paint(label, CGRect(x: center - length / 2, y: line, width: length, height: 15), font: font)
            }
        }
        y = baseline + 26
    }

    private func medication(_ entry: ReportMedicationSnapshot, includeResponse: Bool) -> String {
        let name = entry.name ?? text("med.unknown")
        let dose = entry.dosage > 0 && entry.dosage.isFinite
            ? DoseText.string(entry.dosage, locale: language.locale) + "\u{00A0}" + entry.unit
            : text("pdf.doseMissing")
        var description = name + "  ·  " + dose
        if includeResponse {
            let effects = [MedicationEfficacy.complete.rawValue: "effect.excellent",
                           MedicationEfficacy.partial.rawValue: "effect.moderate",
                           MedicationEfficacy.noEffect.rawValue: "effect.none",
                           MedicationEfficacy.notEvaluated.rawValue: "pdf.noEffectRating"]
            let response = effects[entry.efficacy].map { text($0) } ?? entry.efficacy
            description += "  ·  " + response
        }
        return description
    }

    private func drawAttackRows() {
        let headings = ["pdf.date", "detail.duration", "record.score", "detail.location",
                        "detail.triggers", "pdf.medicines"].map { text($0) }
        let widths: [CGFloat] = [96, 55, 56, 76, 85, width - 368]
        let rows = snapshot.attacks.map { entry -> [String] in
            let time = tableDate.string(from: entry.startedAt.displaySecond)
            let span = entry.duration.map { duration($0) } ?? text("pdf.ongoing")
            let score = (1...10).contains(entry.painIntensity) ? String(entry.painIntensity) : text("record.notRated")
            let locations = entry.locations.map { location($0) }.joined(separator: "\n")
            let triggers = entry.triggers.map { label($0, .trigger) }.joined(separator: "\n")
            let medications = entry.medications.map { medication($0, includeResponse: true) }.joined(separator: "\n")
            return [time, span, score, locations, triggers, medications]
        }
        table("pdf.attacks", headings: headings, widths: widths, rows: rows)
    }

    private func drawEventRows() {
        let headings = ["pdf.date", "history.type", "pdf.details", "detail.notes"].map { text($0) }
        let widths: [CGFloat] = [96, 91, 190, width - 377]
        let rows = snapshot.healthEvents.map { event -> [String] in
            let type: String
            let details: String
            switch HealthEventType(rawValue: event.type) {
            case .medication:
                type = text("record.medications")
                details = event.medications.map { medication($0, includeResponse: false) }.joined(separator: "\n")
            case .tcmTreatment:
                type = text("pdf.tcm")
                let minutes = event.duration.map { duration($0) }
                details = [event.treatment, minutes].compactMap { $0 }.joined(separator: "  ·  ")
            case .surgery:
                type = text("pdf.surgery")
                details = [event.surgery, event.hospital, event.doctor].compactMap { $0 }.joined(separator: "  ·  ")
            case nil:
                type = event.type
                details = ""
            }
            return [tableDate.string(from: event.date.displaySecond), type, details, event.notes ?? ""]
        }
        table("pdf.events", headings: headings, widths: widths, rows: rows)
    }

    private func table(_ key: String, headings: [String], widths: [CGFloat], rows: [[String]]) {
        let headerHeight = ReportTableLayout.rowHeight(texts: headings, widths: widths, font: header)
        let maxRow = bottom - top - headerHeight - 42
        func headingRow(continued: Bool) {
            let title = text(key) + (continued ? "  (\(text("pdf.continued")))" : "")
            if y > top { y += 10 }
            paragraph(title, font: heading, color: accent, gap: 7)
            tableRow(headings, widths: widths, height: headerHeight, isHeader: true)
        }

        for (index, row) in rows.enumerated() {
            let texts = row.map { $0.isEmpty ? "—" : $0 }
            let height = ReportTableLayout.rowHeight(texts: texts, widths: widths, font: small)
            let slices = zip(texts, widths).map { value, width in
                height > maxRow
                    ? ReportTableLayout.visibleSlices(value, width: width, height: maxRow, font: small)
                    : [value]
            }
            let sliceCount = slices.map(\.count).max() ?? 1
            for part in 0..<sliceCount {
                var cells = slices.map { $0.indices.contains(part) ? $0[part] : "" }
                // The local row number ties together fragments even if multiple attacks share a minute.
                cells[0] = "#\(index + 1)\n" + (part == 0 ? cells[0] : text("pdf.continued"))
                let rowHeight = ReportTableLayout.rowHeight(texts: cells, widths: widths, font: small)
                if index == 0 && part == 0 {
                    ensure(42 + headerHeight + rowHeight)
                    headingRow(continued: false)
                } else if y + rowHeight > bottom || part > 0 {
                    beginPage()
                    headingRow(continued: true)
                }
                tableRow(cells, widths: widths, height: rowHeight, isHeader: false)
            }
        }
    }

    private func tableRow(_ cells: [String], widths: [CGFloat], height: CGFloat, isHeader: Bool) {
        var x = left
        for (value, width) in zip(cells, widths) {
            let rect = CGRect(x: x, y: y, width: width, height: height)
            if isHeader {
                cg.setFillColor(tint.cgColor)
                cg.fill(rect)
            }
            cg.setStrokeColor(rule.cgColor)
            cg.setLineWidth(0.55)
            cg.stroke(rect)
            paint(value, rect.insetBy(dx: 4, dy: 4), font: isHeader ? header : small)
            x += width
        }
        y += height
    }
}

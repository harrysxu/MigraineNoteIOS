import Foundation

/// Copy the fields used by the report once. Rendering never retains a model or fetches more rows.
struct ReportMedicationSnapshot: Equatable {
    let name: String?
    let dosage: Double
    let unit: String
    let takenAt: Date
    let efficacy: String
    let category: String?

    init(log: MedicationLog) {
        name = log.medication?.name ?? log.medicationName
        dosage = log.dosage
        unit = log.unit ?? log.medication?.unit ?? "mg"
        takenAt = log.timeTaken
        efficacy = log.efficacyRawValue
        category = log.medication?.categoryRawValue
    }

    static func capture(_ logs: [MedicationLog]) -> [Self] {
        logs.sorted {
            if $0.timeTaken == $1.timeTaken { return $0.id.uuidString < $1.id.uuidString }
            return $0.timeTaken < $1.timeTaken
        }.map { Self(log: $0) }
    }
}

struct ReportAttackSnapshot: Equatable {
    let id: UUID
    let startedAt: Date
    let endedAt: Date?
    let painIntensity: Int
    let locations: [String]
    let qualities: [String]
    let hasAura: Bool
    let auraTypes: [String]
    let symptoms: [String]
    let triggers: [String]
    let medications: [ReportMedicationSnapshot]

    init(record: AttackRecord) {
        id = record.id
        startedAt = record.startTime
        endedAt = record.endTime
        painIntensity = record.painIntensity
        locations = record.painLocation
        qualities = record.painQuality
        hasAura = record.hasAura
        auraTypes = record.auraTypes
        symptoms = record.symptoms.map(\.name)
        triggers = record.triggers.map(\.name)
        medications = ReportMedicationSnapshot.capture(record.medications)
    }

    var duration: TimeInterval? {
        guard let endedAt, endedAt >= startedAt else { return nil }
        return endedAt.timeIntervalSince(startedAt)
    }
}

struct ReportHealthEventSnapshot: Equatable {
    let id: UUID
    let date: Date
    let type: String
    let medications: [ReportMedicationSnapshot]
    let treatment: String?
    let duration: TimeInterval?
    let surgery: String?
    let hospital: String?
    let doctor: String?
    let notes: String?

    init(event: HealthEvent) {
        id = event.id
        date = event.eventDate
        type = event.eventTypeRawValue
        medications = ReportMedicationSnapshot.capture(event.medicationLogs)
        treatment = event.tcmTreatmentType
        duration = event.tcmDuration
        surgery = event.surgeryName
        hospital = event.hospitalName
        doctor = event.doctorName
        notes = event.notes
    }
}

struct ReportProfileSnapshot: Equatable {
    let name: String?
    let age: Int?
    let gender: String?
    let bloodType: String?
    let height: Double?
    let weight: Double?
    let bmi: Double?
    let onsetAge: Int?
    let migraineType: String?
    let familyHistory: Bool
    let allergies: String?
    let notes: String?

    init(profile: UserProfile, at date: Date, calendar: Calendar) {
        name = profile.name
        if let birthDate = profile.birthDate {
            age = calendar.dateComponents([.year], from: birthDate, to: date).year
        } else {
            age = profile.age
        }
        gender = profile.genderRawValue
        bloodType = profile.bloodTypeRawValue
        height = profile.height
        weight = profile.weight
        bmi = profile.bmi
        onsetAge = profile.migraineOnsetAge
        migraineType = profile.migraineTypeRawValue
        familyHistory = profile.familyHistory
        allergies = profile.allergies
        notes = profile.medicalNotes
    }
}

struct ReportCharts: Equatable {
    struct Month: Equatable {
        let date: Date
        let days: Int
    }

    let intensity: [Int]
    let hours: [Int]
    let weekdays: [Int]
    let months: [Month]

    init(_ attacks: [ReportAttackSnapshot], range: DateInterval, calendar: Calendar) {
        var intensity = [0, 0, 0]
        var hours = Array(repeating: 0, count: 24)
        var weekdays = Array(repeating: 0, count: 7)
        for record in attacks {
            switch record.painIntensity {
            case 1...3: intensity[0] += 1
            case 4...6: intensity[1] += 1
            case 7...10: intensity[2] += 1
            default: break
            }
            hours[calendar.component(.hour, from: record.startedAt)] += 1
            weekdays[calendar.component(.weekday, from: record.startedAt) - 1] += 1
        }
        self.intensity = intensity
        self.hours = hours
        self.weekdays = weekdays
        months = Self.months(dates: attacks.map(\.startedAt), range: range, calendar: calendar)
    }

    /// Chart the latest twelve calendar months including both partial endpoints.
    static func months(dates: [Date], range: DateInterval, calendar: Calendar) -> [Month] {
        let days = Set(dates.filter { range.contains($0) }.map { calendar.startOfDay(for: $0) })
        var result: [Month] = []
        var cursor = range.end
        while result.count < 12, let month = calendar.dateInterval(of: .month, for: cursor) {
            let count = days.filter { $0 >= month.start && $0 < month.end }.count
            result.append(Month(date: month.start, days: count))
            if month.start <= range.start { break }
            cursor = month.start.addingTimeInterval(-1)
        }
        return result.reversed()
    }
}

struct ReportSnapshot: Equatable {
    let dateRange: DateInterval
    let calendar: Calendar
    let generatedAt: Date
    let attacks: [ReportAttackSnapshot]
    let healthEvents: [ReportHealthEventSnapshot]
    let profile: ReportProfileSnapshot?
    let summary: ReportSummary
    let charts: ReportCharts
    private let translations: [AppLanguage: [String: [String: String]]]

    var timeZoneIdentifier: String { calendar.timeZone.identifier }

    init(
        attacks: [AttackRecord],
        userProfile: UserProfile?,
        dateRange: DateInterval,
        healthEvents: [HealthEvent] = [],
        calendar: Calendar = .current,
        generatedAt: Date = Date(),
        labels: [CustomLabelConfig] = []
    ) {
        self.dateRange = dateRange
        self.calendar = calendar
        self.generatedAt = generatedAt
        let entries = attacks.filter { dateRange.contains($0.startTime) }.sorted {
            if $0.startTime == $1.startTime { return $0.id.uuidString < $1.id.uuidString }
            return $0.startTime > $1.startTime
        }.map { ReportAttackSnapshot(record: $0) }
        self.attacks = entries
        self.healthEvents = healthEvents.filter { dateRange.contains($0.eventDate) }.sorted {
            if $0.eventDate == $1.eventDate { return $0.id.uuidString < $1.id.uuidString }
            return $0.eventDate > $1.eventDate
        }.map { ReportHealthEventSnapshot(event: $0) }
        profile = userProfile.map { ReportProfileSnapshot(profile: $0, at: generatedAt, calendar: calendar) }
        summary = ReportSummary(attacks: entries.map {
            ReportAttack(startedAt: $0.startedAt, painIntensity: $0.painIntensity, medicationCount: $0.medications.count)
        }, calendar: calendar)
        charts = ReportCharts(entries, range: dateRange, calendar: calendar)

        // Only known unambiguous built-in labels may be translated. Never guess from free text.
        var translations: [AppLanguage: [String: [String: String]]] = [:]
        if !labels.isEmpty {
            for language in AppLanguage.allCases {
                let display = LabelDisplay(labels, language: language)
                var names: [String: [String: String]] = [:]
                for label in labels where label.isDefault {
                    guard let category = LabelCategory(rawValue: label.category) else { continue }
                    let name = display.name(label.displayName, in: category)
                    if name != label.displayName {
                        names[label.category, default: [:]][label.displayName] = name
                    }
                }
                translations[language] = names
            }
        }
        self.translations = translations
    }

    func label(_ value: String, category: LabelCategory, language: AppLanguage) -> String {
        translations[language]?[category.rawValue]?[value] ?? value
    }
}

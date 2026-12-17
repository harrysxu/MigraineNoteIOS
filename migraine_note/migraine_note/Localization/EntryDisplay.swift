import Foundation

extension AttackListViewModel.FilterOption {
    var localizedName: String {
        switch self {
        case .thisMonth: Copy.text("history.thisMonth")
        case .last3Months: Copy.text("history.last3Months")
        case .last6Months: Copy.text("history.last6Months")
        case .lastYear: Copy.text("history.lastYear")
        case .custom: Copy.text("history.custom")
        }
    }
}

extension AttackListViewModel.SortOption {
    var localizedName: String {
        switch self {
        case .dateDescending: Copy.text("history.dateDescending")
        case .dateAscending: Copy.text("history.dateAscending")
        case .intensityDescending: Copy.text("history.intensityDescending")
        case .durationDescending: Copy.text("history.durationDescending")
        }
    }
}

extension AttackListViewModel.RecordTypeFilter {
    var localizedName: String {
        switch self {
        case .all: Copy.text("history.all")
        case .attacksOnly: Copy.text("history.attacksOnly")
        case .healthEventsOnly: Copy.text("history.healthEventsOnly")
        case .medicationOnly: Copy.text("history.medicationOnly")
        case .tcmOnly: Copy.text("history.tcmOnly")
        case .surgeryOnly: Copy.text("history.surgeryOnly")
        }
    }
}

extension MedicationCategory {
    var localizedName: String {
        switch self {
        case .nsaid: Copy.text("medicine.nsaid")
        case .triptan: Copy.text("medicine.triptan")
        case .opioid: Copy.text("medicine.opioid")
        case .ergotamine: Copy.text("medicine.ergotamine")
        case .preventive: Copy.text("medicine.preventive")
        case .tcmHerbal: Copy.text("medicine.tcmHerbal")
        case .other: Copy.text("medicine.other")
        }
    }
}

extension MedicationLog.Effectiveness {
    var localizedName: String {
        switch self {
        case .excellent: Copy.text("effect.excellent")
        case .good: Copy.text("effect.good")
        case .moderate: Copy.text("effect.moderate")
        case .poor: Copy.text("effect.poor")
        case .none: Copy.text("effect.none")
        }
    }
}

extension Symptom.Category {
    var localizedName: String {
        switch self {
        case .ihs: Copy.text("detail.ihs")
        case .tcm: Copy.text("detail.tcm")
        case .unknown: Copy.text("detail.unknown")
        }
    }
}

extension HealthEventType {
    var localizedName: String {
        switch self {
        case .medication: Copy.text("profile.med")
        case .surgery: Copy.text("stats.surgery")
        case .tcmTreatment: Copy.text("stats.tcm")
        }
    }
}

extension TCMTreatmentType {
    var localizedName: String {
        switch self {
        case .acupuncture: Copy.text("intervention.acupuncture")
        case .massage: Copy.text("event.tuina")
        case .cupping: Copy.text("intervention.cupping")
        case .guasha: Copy.text("event.guasha")
        case .moxibustion: Copy.text("intervention.moxibustion")
        case .herbalMedicine: Copy.text("event.decoction")
        case .other: Copy.text("medicine.other")
        }
    }
}

extension MedicationLog {
    func localizedName(in language: AppLanguage = .current) -> String {
        medication?.name ?? medicationName ?? Copy.text("med.unknown", in: language)
    }
}

extension HealthEvent {
    var localizedTitle: String {
        switch eventType {
        case .medication: medicationLogs.first?.localizedName() ?? Copy.text("record.medications")
        case .surgery: surgeryName ?? Copy.text("stats.surgeries")
        case .tcmTreatment: tcmTreatmentType ?? eventType.localizedName
        }
    }

    var localizedDetail: String? {
        switch eventType {
        case .medication:
            if medicationLogs.count > 1 { return Copy.format("med.total", Int64(medicationLogs.count)) }
            return medicationLogs.first?.localizedDosageString
        case .tcmTreatment:
            guard let duration = tcmDuration, duration > 0 else { return nil }
            return Copy.counted("unit.minutes", Int(duration / 60))
        case .surgery: return displayDetail
        }
    }
}

extension Gender {
    var localizedName: String {
        switch self {
        case .male: Copy.text("person.male")
        case .female: Copy.text("person.female")
        case .other: Copy.text("medicine.other")
        }
    }
}

extension MigraineType {
    var localizedName: String {
        switch self {
        case .withoutAura: Copy.text("person.withoutAura")
        case .withAura: Copy.text("person.withAura")
        case .chronic: Copy.text("person.chronic")
        case .menstrual: Copy.text("person.menstrual")
        case .other: Copy.text("person.other")
        }
    }
}

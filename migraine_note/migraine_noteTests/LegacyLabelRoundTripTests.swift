import XCTest
import SwiftData
@testable import migraine_note

final class LegacyLabelRoundTripTests: XCTestCase {
    func testUnknownSymptomKeepsStoredNameAndDoesNotBecomeNausea() {
        let symptom = Symptom(type: .nausea, severity: 4)
        symptom.typeRawValue = "颈部僵硬"

        XCTAssertEqual(symptom.name, "颈部僵硬")
        XCTAssertNil(symptom.knownType)
        XCTAssertEqual(symptom.category, .unknown)
        XCTAssertEqual(symptom.severity, 4)
    }

    func testKnownSymptomStillUsesTypedCategory() {
        let symptom = Symptom(type: .photophobia)

        XCTAssertEqual(symptom.name, "畏光")
        XCTAssertEqual(symptom.knownType, .photophobia)
        XCTAssertEqual(symptom.category, .ihs)
    }

    @MainActor
    func testEditingNotesPreservesOriginalValuesAndRelationships() async throws {
        let context = try makeTestModelContext()
        let date = makeDate(year: 2026, month: 6, day: 3)
        let attack = createAttack(in: context, startTime: date, painLocations: [.forehead])
        attack.painLocation.append("unknown_vertex")
        let symptom = Symptom(storedName: "颈部僵硬")
        symptom.severity = 4
        context.insert(symptom)
        attack.symptomsData = [symptom]
        symptom.notes = "Fixture S"
        symptom.onset = date
        let trigger = Trigger(category: .sleep, specificType: "虚构项甲")
        context.insert(trigger)
        attack.triggersData = [trigger]
        trigger.notes = "Fixture T"
        let log = MedicationLog(dosage: 1.25, timeTaken: date)
        context.insert(log)
        attack.medicationsData = [log]
        log.unit = "mL"
        log.medicationName = "Fixture-A"
        log.efficacy = .partial
        log.sideEffects = ["Fixture-E"]
        try context.save()
        let ids = [attack.id, symptom.id, trigger.id, log.id]

        let editor = RecordingViewModel(modelContext: context)
        editor.loadExistingAttack(attack)
        XCTAssertEqual(editor.selectedSymptomNames, ["颈部僵硬"])
        editor.notes = "Edited"
        try await editor.saveRecording()

        let reader = ModelContext(context.container)
        let saved = try XCTUnwrap(reader.fetch(FetchDescriptor<AttackRecord>()).first)
        let oldSymptom = try XCTUnwrap(saved.symptoms.first)
        let oldTrigger = try XCTUnwrap(saved.triggers.first)
        let oldLog = try XCTUnwrap(saved.medications.first)
        XCTAssertEqual([saved.id, oldSymptom.id, oldTrigger.id, oldLog.id], ids)
        XCTAssertEqual(saved.notes, "Edited")
        XCTAssertEqual(saved.painLocation, ["forehead", "unknown_vertex"])
        XCTAssertEqual(oldSymptom.typeRawValue, "颈部僵硬")
        XCTAssertEqual(oldSymptom.notes, "Fixture S")
        XCTAssertEqual(oldSymptom.severity, 4)
        XCTAssertEqual(oldSymptom.onset, date)
        XCTAssertEqual(oldTrigger.notes, "Fixture T")
        XCTAssertEqual(oldTrigger.category, .sleep)
        XCTAssertEqual(oldLog.medicationName, "Fixture-A")
        XCTAssertEqual(oldLog.efficacy, .partial)
        XCTAssertEqual(oldLog.sideEffects, ["Fixture-E"])
        XCTAssertEqual(oldLog.dosage, 1.25)
        XCTAssertEqual(oldLog.unit, "mL")
        XCTAssertEqual(saved.medicationCount, 1)
    }

    @MainActor
    func testUnrelatedEditDoesNotWriteDisplayDefaultsToMedicationLog() async throws {
        let context = try makeTestModelContext()
        let date = makeDate(year: 2026, month: 6, day: 3)
        let attack = createAttack(in: context, startTime: date, painLocations: [.forehead])
        let drug = createMedication(in: context, name: "Fixture A")
        drug.unit = "mL"
        let log = createMedicationLog(in: context, medication: drug, dosage: 0.125, timeTaken: date, attack: attack)
        log.medicationName = "Original fixture"
        log.unit = nil
        try context.save()

        let editor = RecordingViewModel(modelContext: context)
        editor.loadExistingAttack(attack)
        XCTAssertEqual(editor.selectedMedications.first?.unit, "mL")
        editor.notes = "Edited"
        try await editor.saveRecording()

        let reader = ModelContext(context.container)
        let saved = try XCTUnwrap(reader.fetch(FetchDescriptor<MedicationLog>()).first)
        XCTAssertEqual(saved.medication?.id, drug.id)
        XCTAssertEqual(saved.medicationName, "Original fixture")
        XCTAssertNil(saved.unit)
        XCTAssertEqual(saved.dosage, 0.125)
    }

    @MainActor
    func testEditingMedicationUpdatesExistingLogWithoutReplacingItsIdentity() async throws {
        let context = try makeTestModelContext()
        let originalTime = makeDate(year: 2026, month: 6, day: 3, hour: 9)
        let updatedTime = makeDate(year: 2026, month: 6, day: 3, hour: 10)
        let attack = createAttack(in: context, startTime: originalTime, painLocations: [.forehead])
        let log = MedicationLog(dosage: 1.25, timeTaken: originalTime)
        log.medicationName = "Fixture-A"
        log.unit = "mL"
        context.insert(log)
        attack.medications = [log]
        try context.save()

        let editor = RecordingViewModel(modelContext: context)
        editor.loadExistingAttack(attack)
        editor.selectedMedications[0].dosage = 0.5
        editor.selectedMedications[0].unit = "tablet"
        editor.selectedMedications[0].timeTaken = updatedTime
        try await editor.saveRecording()

        let reader = ModelContext(context.container)
        let saved = try XCTUnwrap(reader.fetch(FetchDescriptor<AttackRecord>()).first)
        let updatedLog = try XCTUnwrap(saved.medications.first)
        XCTAssertEqual(updatedLog.id, log.id)
        XCTAssertEqual(updatedLog.dosage, 0.5)
        XCTAssertEqual(updatedLog.unit, "tablet")
        XCTAssertEqual(updatedLog.timeTaken, updatedTime)
        XCTAssertEqual(saved.medicationCount, 1)
    }

    @MainActor
    func testMedicationFallbackNeverTranslatesUserText() {
        let log = MedicationLog(dosage: 0.125)
        XCTAssertEqual(log.localizedName(in: .english), "Unknown medication")
        log.medicationName = "未知药物"
        XCTAssertEqual(log.localizedName(in: .english), "未知药物")
    }

    func testInvalidDoseInputIsNeverSilentlyConverted() {
        for invalid in ["1,25", "1.2.3", "3.", ".", "0", "-0.5", "nan", "1e6", "1 000", ""] {
            XCTAssertNil(DoseText.parse(invalid, locale: Locale(identifier: "en_US")))
        }
        XCTAssertEqual(DoseText.parse("1,25", locale: Locale(identifier: "de_DE")), 1.25)
        let precise = 0.000000125
        XCTAssertEqual(DoseText.parse(DoseText.string(precise)), precise)
    }

    func testDoseTextPreservesPrecisionAcrossLocales() {
        for identifier in ["en_US", "zh_CN", "zh_TW", "ja_JP", "de_DE"] {
            let locale = Locale(identifier: identifier)
            for dose in [0.5, 1.25, 0.125] {
                let text = DoseText.string(dose, locale: locale)
                XCTAssertEqual(DoseText.parse(text, locale: locale), dose, "\(identifier) \(dose)")
            }
        }
        XCTAssertNil(DoseText.parse("1,25", locale: Locale(identifier: "en_US")))
    }
}

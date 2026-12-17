//
//  Symptom.swift
//  migraine_note
//
//  Created by AI Assistant on 2026/2/1.
//

import SwiftData
import Foundation

@Model
final class Symptom {
    var id: UUID = UUID()
    var typeRawValue: String = ""
    var severity: Int = 3
    var onset: Date = Date()
    var notes: String?
    
    // 反向关系：指向所属的发作记录
    @Relationship(inverse: \AttackRecord.symptomsData) var attackRecord: AttackRecord?
    
    init(type: SymptomType, severity: Int = 3) {
        self.typeRawValue = type.rawValue
        self.severity = severity
    }
    
    init(storedName: String) {
        typeRawValue = storedName
    }

    var type: SymptomType? {
        get { knownType }
        set {
            if let newValue { typeRawValue = newValue.rawValue }
        }
    }

    var knownType: SymptomType? {
        SymptomType(rawValue: typeRawValue)
    }
    
    // 便捷属性：名称（兼容）
    var name: String {
        typeRawValue
    }
    
    // 便捷属性：分类（兼容）
    enum Category: String {
        case ihs = "IHS标准"
        case tcm = "中医"
        case unknown = "未分类"
    }
    
    var category: Category {
        guard let knownType else { return .unknown }
        return knownType.isWesternMedicine ? .ihs : .tcm
    }
    
    // 便捷属性：描述
    var symptomDescription: String? {
        notes
    }
}

enum SymptomType: String, Codable, CaseIterable {
    // IHS标准症状
    case nausea = "恶心"
    case vomiting = "呕吐"
    case photophobia = "畏光"
    case phonophobia = "畏声"
    case osmophobia = "气味敏感"
    case allodynia = "头皮触痛"
    
    // 中医特有症状
    case bitterTaste = "口苦"
    case facialFlushing = "面红目赤"
    case coldExtremities = "手脚冰凉"
    case heavyHeadedness = "头重如裹"
    case dizziness = "眩晕"
    case palpitation = "心悸"
    
    var isWesternMedicine: Bool {
        switch self {
        case .nausea, .vomiting, .photophobia, .phonophobia, .osmophobia, .allodynia:
            return true
        default:
            return false
        }
    }
    
    var isTCM: Bool {
        !isWesternMedicine
    }
}

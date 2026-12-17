import Foundation

/// Records predate label IDs. Translate only uniquely identifiable, unmodified defaults.
/// Hidden labels still participate in history, including ambiguity checks.
struct LabelDisplay {
    private struct Identity: Hashable {
        let category: String
        let name: String
    }

    private var translations: [Identity: String] = [:]

    init(_ labels: [CustomLabelConfig], language: AppLanguage = .current) {
        let groups = Dictionary(grouping: labels) { Identity(category: $0.category, name: $0.displayName) }
        for (identity, matches) in groups {
            guard matches.count == 1, let label = matches.first, let key = Self.resource(for: label) else { continue }
            translations[identity] = Copy.text(key, in: language)
        }
    }

    func name(_ raw: String, in category: LabelCategory) -> String {
        translations[Identity(category: category.rawValue, name: raw)] ?? raw
    }

    func matches(_ raw: String, in category: LabelCategory, query: String) -> Bool {
        Self.contains(raw, query) || Self.contains(name(raw, in: category), query)
    }

    static func contains(_ text: String?, _ query: String) -> Bool {
        text?.range(of: query, options: [.caseInsensitive, .widthInsensitive], locale: .current) != nil
    }

    static func title(_ label: CustomLabelConfig, language: AppLanguage = .current) -> String {
        guard let key = resource(for: label) else { return label.displayName }
        return Copy.text(key, in: language)
    }

    private static func resource(for label: CustomLabelConfig) -> String? {
        guard label.isDefault, let category = LabelCategory(rawValue: label.category) else { return nil }
        let options: [(key: String, name: String)]
        switch (category, label.subcategory) {
        case (.symptom, "western"): options = DefaultLabels.westernSymptoms
        case (.symptom, "tcm"): options = DefaultLabels.tcmSymptoms
        case (.painQuality, nil): options = DefaultLabels.painQualities
        case (.intervention, nil): options = DefaultLabels.interventions
        case (.aura, nil): options = DefaultLabels.auras
        case (.trigger, let group?):
            guard label.labelKey == label.displayName,
                  DefaultLabels.triggerData.contains(where: {
                      $0.category == group && $0.triggers.contains(label.labelKey)
                  }) else { return nil }
            return triggerKeys[label.labelKey]
        default: return nil
        }
        guard options.contains(where: { $0.key == label.labelKey && $0.name == label.displayName }) else { return nil }
        return "\(label.category).\(label.labelKey)"
    }

    private static let triggerKeys: [String: String] = [
        "味精(MSG)": "trigger.msg",
        "巧克力": "trigger.chocolate",
        "奶酪": "trigger.cheese",
        "红酒": "trigger.redWine",
        "咖啡因": "trigger.caffeine",
        "老火汤/高汤": "trigger.broth",
        "腌制/腊肉": "trigger.cured",
        "冰饮/冷食": "trigger.coldFood",
        "辛辣食物": "trigger.spicy",
        "柑橘类": "trigger.citrus",
        "人工甜味剂": "trigger.sweetener",
        "酒精(啤酒/白酒)": "trigger.alcohol",
        "闷热/雷雨前": "trigger.muggy",
        "冷风直吹": "trigger.wind",
        "强光": "trigger.bright",
        "异味": "trigger.odors",
        "高海拔": "trigger.altitude",
        "气压骤降": "trigger.pressure",
        "高温": "trigger.heat",
        "高湿度": "trigger.humidity",
        "噪音": "trigger.noise",
        "闪烁灯光": "trigger.flashing",
        "香水/化学品气味": "trigger.perfume",
        "睡过头": "trigger.oversleep",
        "失眠/熬夜": "trigger.late",
        "睡眠不足": "trigger.lack",
        "睡眠质量差": "trigger.poorSleep",
        "工作压力": "trigger.work",
        "情绪激动": "trigger.excited",
        "焦虑": "trigger.anxiety",
        "周末放松(Let-down)": "trigger.letdown",
        "生气": "trigger.anger",
        "月经期": "trigger.period",
        "排卵期": "trigger.ovulation",
        "怀孕": "trigger.pregnancy",
        "更年期": "trigger.menopause",
        "漏餐": "trigger.meals",
        "脱水": "trigger.dehydration",
        "运动过度": "trigger.exercise",
        "长时间屏幕": "trigger.screens",
        "姿势不良": "trigger.posture",
        "旅行/时差": "trigger.travel",
        "遇风加重": "trigger.windWorse",
        "阴雨天": "trigger.rain",
        "情志不遂": "trigger.frustration",
        "饮食不节": "trigger.diet",
        "劳累过度": "trigger.overwork"
    ]
}

extension TriggerCategory {
    var localizedName: String { localizedName(in: .current) }

    func localizedName(in language: AppLanguage) -> String {
        switch self {
        case .food: Copy.text("group.food", in: language)
        case .environment: Copy.text("group.environment", in: language)
        case .sleep: Copy.text("group.sleep", in: language)
        case .stress: Copy.text("group.stress", in: language)
        case .hormone: Copy.text("group.hormone", in: language)
        case .lifestyle: Copy.text("group.lifestyle", in: language)
        case .tcm: Copy.text("group.tcm", in: language)
        }
    }
}

/// Stable persisted names shared by the seed service and presentation lookup.
/// The language of the UI never changes these values.
enum DefaultLabels {
    static let westernSymptoms: [(key: String, name: String)] = [
        ("nausea", "恶心"), ("vomiting", "呕吐"), ("photophobia", "畏光"),
        ("phonophobia", "畏声"), ("osmophobia", "气味敏感"), ("allodynia", "头皮触痛"),
        ("neckStiffness", "颈部僵硬"), ("fatigue", "疲乏"), ("blurredVision", "视物模糊"),
        ("pallor", "面色苍白"), ("nasalCongestion", "鼻塞/流涕")
    ]

    static let tcmSymptoms: [(key: String, name: String)] = [
        ("bitterTaste", "口苦"), ("facialFlushing", "面红目赤"), ("coldExtremities", "手脚冰凉"),
        ("heavyHeadedness", "头重如裹"), ("dizziness", "眩晕"), ("palpitation", "心悸"),
        ("greasyTongue", "舌苔厚腻"), ("hypochondriacPain", "胁痛"), ("constipation", "大便干结")
    ]

    static let triggerData: [(category: String, triggers: [String])] = [
        ("饮食", [
            "味精(MSG)", "巧克力", "奶酪", "红酒", "咖啡因",
            "老火汤/高汤", "腌制/腊肉", "冰饮/冷食", "辛辣食物", "柑橘类",
            "人工甜味剂", "酒精(啤酒/白酒)"
        ]),
        ("环境", [
            "闷热/雷雨前", "冷风直吹", "强光", "异味", "高海拔",
            "气压骤降", "高温", "高湿度", "噪音",
            "闪烁灯光", "香水/化学品气味"
        ]),
        ("睡眠", ["睡过头", "失眠/熬夜", "睡眠不足", "睡眠质量差"]),
        ("压力", ["工作压力", "情绪激动", "焦虑", "周末放松(Let-down)", "生气"]),
        ("激素", ["月经期", "排卵期", "怀孕", "更年期"]),
        ("生活方式", ["漏餐", "脱水", "运动过度", "长时间屏幕", "姿势不良", "旅行/时差"]),
        ("中医诱因", ["遇风加重", "阴雨天", "情志不遂", "饮食不节", "劳累过度"])
    ]

    static let painQualities: [(key: String, name: String)] = [
        ("pulsating", "搏动性"),
        ("pressing", "压迫感"),
        ("stabbing", "刺痛"),
        ("dull", "钝痛"),
        ("distending", "胀痛"),
        ("tightening", "紧缩感"),
        ("burning", "灼烧感"),
        ("tearing", "撕裂样")
    ]

    static let interventions: [(key: String, name: String)] = [
        ("sleep", "睡眠"),
        ("coldCompress", "冷敷"),
        ("hotCompress", "热敷"),
        ("massage", "按摩"),
        ("acupuncture", "针灸"),
        ("darkRoom", "暗室休息"),
        ("deepBreathing", "深呼吸"),
        ("meditation", "冥想"),
        ("yoga", "瑜伽"),
        ("relaxationTraining", "放松训练"),
        ("biofeedback", "生物反馈"),
        ("lightExercise", "散步/轻度运动"),
        ("acupressure", "按压穴位"),
        ("cupping", "拔罐"),
        ("moxibustion", "艾灸")
    ]

    static let auras: [(key: String, name: String)] = [
        ("visual", "视觉闪光"),
        ("scotoma", "视野暗点"),
        ("numbness", "肢体麻木"),
        ("speechDifficulty", "言语障碍"),
        ("zigzagLines", "闪光锯齿线"),
        ("blurredVision", "视物模糊"),
        ("hemiparesis", "偏身无力"),
        ("vertigo", "眩晕"),
        ("tinnitus", "耳鸣")
    ]
}

import Foundation

enum CSVFormat: Equatable {
    case legacySimplifiedChinese
    case localized(AppLanguage)

    var language: AppLanguage? {
        if case .localized(let language) = self { return language }
        return nil
    }
}

enum ExportLocalization {
    static func text(_ key: String, language: AppLanguage) -> String {
        language.text(key, table: "Export")
    }

    static func localizedCSV(_ csv: String, language: AppLanguage, labels: LabelDisplay? = nil) -> String {
        let hasBOM = csv.hasPrefix("\u{FEFF}")
        let source = hasBOM ? String(csv.dropFirst()) : csv
        let hasTrailingLineBreak = source.hasSuffix("\n") || source.hasSuffix("\r")
        let records = parseCSV(source)
        let singleCellReplacements: [String: String] = [
            "完整健康记录摘要": text("title", language: language),
            "【用户档案】": text("profile", language: language),
            "【第一部分：偏头痛发作统计】": text("attackSummary", language: language),
            "【第二部分：健康事件统计】": text("healthSummary", language: language),
            "【第三部分：偏头痛发作详细记录】": text("attackDetails", language: language),
            "【第四部分：健康事件详细记录】": text("healthDetails", language: language)
        ]
        let headerReplacements: [String: [String]] = [
            "记录ID,发作日期,发作时间,结束日期,结束时间,持续时长(小时),疼痛强度(0-10),疼痛部位,疼痛性质,有先兆,先兆类型,先兆持续时间(分钟),伴随症状,症状严重程度,诱因,诱因类别,用药,用药剂量,用药疗效,副作用,非药物干预,天气情况,中医证候,备注,创建时间": parseCSV(text("attackHeaders", language: language)).first ?? [],
            "事件ID,事件类型,日期,时间,药物名称,剂量,中医治疗类型,治疗时长(分钟),手术名称,医院,医生,备注,创建时间": parseCSV(text("eventHeaders", language: language)).first ?? []
        ]

        func localized(_ key: String) -> String { Copy.text(key, in: language) }
        let headings = [
            "整体概况": "stats.overview", "疼痛强度分布": "stats.intensity",
            "疼痛部位统计(Top 5)": "spreadsheet.topLocations", "诱因统计(Top 5)": "spreadsheet.topTriggers",
            "伴随症状统计": "spreadsheet.symptoms", "用药统计": "stats.meds",
            "先兆统计": "stats.aura", "先兆类型统计": "spreadsheet.auraTypes",
            "健康事件中的用药记录": "pdf.eventsMeds", "中医治疗统计": "stats.tcmStats",
            "治疗类型分布": "stats.distribution"
        ]
        let columnKeys = [
            "项目": "spreadsheet.item", "内容": "spreadsheet.content", "指标": "spreadsheet.metric",
            "数值": "spreadsheet.number", "强度级别": "spreadsheet.level", "次数": "stats.count",
            "占比": "spreadsheet.share", "部位": "detail.location", "诱因": "label.trigger",
            "症状": "record.symptoms", "药物": "spreadsheet.drug", "先兆类型": "record.auraType", "类型": "history.type"
        ]
        let metricKeys = [
            "姓名": "person.name", "年龄": "pdf.age", "性别": "person.gender", "出生日期": "person.birth",
            "血型": "person.blood", "身高": "person.height", "体重": "person.weight", "偏头痛首发年龄": "person.onset",
            "个人记录类型": "person.type", "家族偏头痛史": "person.family", "药物过敏史": "person.allergies",
            "医疗备注": "person.notes", "发作次数": "report.attacks", "发作天数": "report.days",
            "平均疼痛强度": "report.intensity", "已评分发作次数": "spreadsheet.rated",
            "发作用药天数": "pdf.attackMeds", "总用药次数": "pdf.medsTotal", "平均持续时长(小时)": "spreadsheet.duration",
            "总发作次数": "pdf.total", "有先兆次数": "pdf.aura", "有先兆占比": "spreadsheet.auraRate",
            "统计天数": "pdf.totalDays", "用药天数": "report.medicationDays", "未记用药天数": "pdf.noMedication",
            "用药记录天数占比": "pdf.medPercent", "总治疗次数": "stats.sessions", "平均治疗时长(分钟)": "spreadsheet.treatment"
        ]
        var section = ""
        let localizedRecords = records.map { original -> [String] in
            guard let name = original.first else { return original }
            var row = original
            if row.count == 1 {
                if let replacement = singleCellReplacements[name] {
                    section = name
                    row[0] = replacement
                } else if let key = headings[name] {
                    section = name
                    row[0] = localized(key)
                } else if name.hasPrefix("统计时间范围: ") {
                    row[0] = text("dateRange", language: language) + ": " +
                        name.dropFirst("统计时间范围: ".count).replacingOccurrences(of: " 至 ", with: " – ")
                } else if name.hasPrefix("生成时间: ") {
                    row[0] = text("generatedAt", language: language) + ": " + name.dropFirst("生成时间: ".count)
                }
            } else if let header = headerReplacements[row.joined(separator: ",")], header.count == row.count {
                return header
            } else if row == ["项目", "内容"] || row == ["指标", "数值"] ||
                        (row.count == 3 && row[1] == "次数" && row[2] == "占比") {
                return row.map { field in columnKeys[field].map(localized) ?? field }
            } else if row.count == 2, let key = metricKeys[name] {
                row[0] = localized(key)
                if name == "性别" {
                    let gender = ["男": "person.male", "女": "person.female", "其他": "medicine.other"]
                    row[1] = gender[row[1]].map(localized) ?? row[1]
                } else if name == "个人记录类型" {
                    let types = ["无先兆偏头痛": "person.withoutAura", "有先兆偏头痛": "person.withAura",
                                 "慢性偏头痛": "person.chronic", "月经性偏头痛": "person.menstrual", "其他类型": "person.other"]
                    row[1] = types[row[1]].map(localized) ?? row[1]
                } else if name == "家族偏头痛史" {
                    row[1] = localized(row[1] == "有" ? "detail.yes" : "detail.no")
                } else if (name == "年龄" || name == "偏头痛首发年龄"), row[1].hasSuffix("岁") {
                    row[1].removeLast()
                }
            } else if row.count == 3 && section == "疼痛部位统计(Top 5)" {
                if let location = PainLocation.allCases.first(where: { $0.displayName == name }) {
                    row[0] = location.localizedName(in: language)
                }
            } else if row.count == 3 && section == "诱因统计(Top 5)" {
                row[0] = labels?.name(name, in: .trigger) ?? name
            } else if row.count == 3 && section == "伴随症状统计" {
                row[0] = labels?.name(name, in: .symptom) ?? name
            } else if row.count == 3 && section == "先兆类型统计" {
                row[0] = labels?.name(name, in: .aura) ?? name
            } else if section == "疼痛强度分布", row.count == 3 {
                let levels = ["轻度(1-3)": "stats.mild", "中度(4-6)": "stats.moderate", "重度(7-10)": "stats.severe"]
                row[0] = levels[name].map(localized) ?? name
            } else if section == "【第三部分：偏头痛发作详细记录】", row.count == 25 {
                row[9] = localized(row[9] == "是" ? "detail.yes" : "detail.no")
            } else if section == "【第四部分：健康事件详细记录】", row.count == 13 {
                let types = ["用药": "profile.med", "中医治疗": "stats.tcm", "手术": "stats.surgery"]
                row[1] = types[row[1]].map(localized) ?? row[1]
            }
            return row
        }
        let serialized = localizedRecords.map(serializeCSVRecord).joined(separator: "\n")
        let trailingLineBreak = hasTrailingLineBreak && !localizedRecords.isEmpty ? "\n" : ""
        return (hasBOM ? "\u{FEFF}" : "") + serialized + trailingLineBreak
    }

    static func parseCSV(_ csv: String) -> [[String]] {
        var records: [[String]] = []
        var record: [String] = []
        var field = ""
        var isQuoted = false
        let characters = Array(csv)
        var index = 0

        while index < characters.count {
            let character = characters[index]
            if isQuoted {
                if character == "\"" {
                    if index + 1 < characters.count, characters[index + 1] == "\"" {
                        field.append("\"")
                        index += 1
                    } else {
                        isQuoted = false
                    }
                } else {
                    field.append(character)
                }
            } else {
                switch character {
                case "\"" where field.isEmpty:
                    isQuoted = true
                case ",":
                    record.append(field)
                    field = ""
                case "\n", "\r\n":
                    record.append(field)
                    records.append(record)
                    record = []
                    field = ""
                case "\r":
                    if index + 1 < characters.count, characters[index + 1] == "\n" { index += 1 }
                    record.append(field)
                    records.append(record)
                    record = []
                    field = ""
                default:
                    field.append(character)
                }
            }
            index += 1
        }

        if !record.isEmpty || !field.isEmpty {
            record.append(field)
            records.append(record)
        }
        return records
    }

    nonisolated private static func serializeCSVRecord(_ fields: [String]) -> String {
        fields.map { field in
            guard field.contains(",") || field.contains(where: \.isNewline) || field.contains("\"") else {
                return field
            }
            return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }.joined(separator: ",")
    }
}

import Foundation

/// Keep the shortest round-trippable value. Grouping is unsafe in editable doses.
enum DoseText {
    static func string(_ dose: Double, locale: Locale = .current) -> String {
        guard dose.isFinite else { return "—" }
        let raw = String(dose)
        var value = raw.hasSuffix(".0") ? String(raw.dropLast(2)) : raw
        if let e = raw.firstIndex(of: "e"), let exponent = Int(raw[raw.index(after: e)...]) {
            let parts = raw[..<e].drop(while: { $0 == "-" }).split(separator: ".")
            let digits = parts.joined()
            let offset = parts[0].count + exponent
            if offset <= 0 {
                value = "0." + String(repeating: "0", count: -offset) + digits
            } else if offset >= digits.count {
                value = digits + String(repeating: "0", count: offset - digits.count)
            } else {
                value = String(digits.prefix(offset)) + "." + String(digits.dropFirst(offset))
            }
            if dose < 0 { value = "-" + value }
        }
        return value.replacingOccurrences(of: ".", with: locale.decimalSeparator ?? ".")
    }

    static func parse(_ text: String, locale: Locale = .current) -> Double? {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = value.components(separatedBy: locale.decimalSeparator ?? ".")
        guard parts.count <= 2, parts.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy { (48...57).contains($0) } }),
              let number = Double(parts.joined(separator: ".")), number.isFinite, number > 0 else { return nil }
        return number
    }

    static func optionalDose(_ text: String, locale: Locale = .current) -> Double? {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty || value == "0" ? 0 : parse(value, locale: locale)
    }
}

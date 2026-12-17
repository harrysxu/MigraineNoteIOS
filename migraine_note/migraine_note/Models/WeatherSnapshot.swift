//
//  WeatherSnapshot.swift
//  migraine_note
//
//  Created by AI Assistant on 2026/2/1.
//

import SwiftData
import Foundation

@Model
final class WeatherSnapshot {
    var id: UUID = UUID()
    var timestamp: Date = Date()
    var pressure: Double = 0
    var pressureTrendRawValue: String = PressureTrend.steady.rawValue
    var temperature: Double = 0
    var humidity: Double = 0
    var windSpeed: Double = 0
    var condition: String = ""
    var location: String = ""
    var isManuallyEdited: Bool = false  // 标记是否手动编辑过
    
    @Relationship(inverse: \AttackRecord.weatherSnapshot) var attackRecord: AttackRecord?
    
    init(timestamp: Date = Date()) {
        self.timestamp = timestamp
    }
    
    // 计算属性
    func detachedCopy() -> WeatherSnapshot {
        let snapshot = WeatherSnapshot(timestamp: timestamp)
        snapshot.pressure = pressure
        snapshot.pressureTrendRawValue = pressureTrendRawValue
        snapshot.temperature = temperature
        snapshot.humidity = humidity
        snapshot.windSpeed = windSpeed
        snapshot.condition = condition
        snapshot.location = location
        snapshot.isManuallyEdited = isManuallyEdited
        return snapshot
    }

    var pressureTrend: PressureTrend {
        get { PressureTrend(rawValue: pressureTrendRawValue) ?? .steady }
        set { pressureTrendRawValue = newValue.rawValue }
    }
    
    // 是否存在需要关注的天气条件
    var isHighRisk: Bool {
        // 气压骤降
        if pressureTrend == .falling && pressure < 1010 {
            return true
        }
        // 高湿度
        if humidity > 80 {
            return true
        }
        // 极端温度
        if temperature > 35 || temperature < 0 {
            return true
        }
        return false
    }
    
    var riskWarning: String? { warnings.first }

    var warnings: [String] {
        var result: [String] = []
        if pressureTrend == .falling && pressure < 1010 {
            result.append(Copy.text("weather.pressureNote"))
        }
        if humidity > 80 { result.append(Copy.text("weather.humidityNote")) }
        if temperature > 35 {
            result.append(Copy.text("weather.heatNote"))
        } else if temperature < 0 {
            result.append(Copy.text("weather.coldNote"))
        }
        return result
    }

    static func conditionName(_ raw: String, in language: AppLanguage = .current) -> String {
        switch raw {
        case "晴天": Copy.text("sky.clear", in: language)
        case "多云": Copy.text("sky.cloudy", in: language)
        case "阴天": Copy.text("sky.overcast", in: language)
        case "雨": Copy.text("sky.rain", in: language)
        case "小雨": Copy.text("sky.drizzle", in: language)
        case "中雨": Copy.text("sky.moderate", in: language)
        case "大雨": Copy.text("sky.heavy", in: language)
        case "雷阵雨": Copy.text("sky.thunder", in: language)
        case "雪": Copy.text("sky.snow", in: language)
        case "雨夹雪": Copy.text("sky.sleet", in: language)
        case "雾": Copy.text("sky.fog", in: language)
        case "霾": Copy.text("sky.haze", in: language)
        case "沙尘": Copy.text("sky.dust", in: language)
        case "沙尘暴": Copy.text("sky.sandstorm", in: language)
        case "大风": Copy.text("sky.wind", in: language)
        case "炎热": Copy.text("sky.hot", in: language)
        case "寒冷": Copy.text("sky.cold", in: language)
        case "极寒": Copy.text("sky.freezing", in: language)
        case "热带风暴": Copy.text("sky.tropical", in: language)
        case "飓风": Copy.text("sky.hurricane", in: language)
        case "龙卷风": Copy.text("sky.tornado", in: language)
        case "暴风雪": Copy.text("sky.blizzard", in: language)
        default: raw
        }
    }
}

enum PressureTrend: String, Codable, CaseIterable {
    case rising = "上升"
    case falling = "下降"
    case steady = "稳定"
    
    func localizedName(in language: AppLanguage = .current) -> String {
        switch self {
        case .rising: Copy.text("weather.rising", in: language)
        case .falling: Copy.text("weather.falling", in: language)
        case .steady: Copy.text("weather.steady", in: language)
        }
    }

    var icon: String {
        switch self {
        case .rising:
            return "arrow.up"
        case .falling:
            return "arrow.down"
        case .steady:
            return "minus"
        }
    }
}

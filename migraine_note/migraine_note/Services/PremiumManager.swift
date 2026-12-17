//
//  PremiumManager.swift
//  migraine_note
//
//  高级版状态管理单例
//

import Foundation
import SwiftUI

/// 高级版功能类型
enum PremiumFeature: String, CaseIterable {
    case advancedAnalytics = "advanced_analytics"    // 高级数据分析
    case dataExport = "data_export"                  // 数据导出
    case iCloudSync = "icloud_sync"                  // iCloud 同步
    case menstrualAnalysis = "menstrual_analysis"    // 经期关联分析
    case customLabels = "custom_labels"              // 自定义标签
    case medicationReminder = "medication_reminder"  // 用药提醒
    case weatherTracking = "weather_tracking"        // 天气追踪

    static let advertisedFeatures: [PremiumFeature] = [
        .dataExport, .advancedAnalytics, .iCloudSync, .menstrualAnalysis, .customLabels, .medicationReminder
    ]
    
    var displayName: String {
        switch self {
        case .advancedAnalytics: return Copy.text("premium.insights")
        case .dataExport: return Copy.text("premium.exports")
        case .iCloudSync: return Copy.text("premium.sync")
        case .menstrualAnalysis: return Copy.text("premium.cycle")
        case .customLabels: return Copy.text("premium.labels")
        case .medicationReminder: return Copy.text("reminder.title")
        case .weatherTracking: return Copy.text("premium.weather")
        }
    }
    
    var icon: String {
        switch self {
        case .advancedAnalytics: return "chart.bar.fill"
        case .dataExport: return "square.and.arrow.up.fill"
        case .iCloudSync: return "icloud.fill"
        case .menstrualAnalysis: return "heart.circle.fill"
        case .customLabels: return "tag.fill"
        case .medicationReminder: return "bell.badge.fill"
        case .weatherTracking: return "cloud.sun.fill"
        }
    }
    
    var description: String {
        switch self {
        case .advancedAnalytics: return Copy.text("premium.insightsInfo")
        case .dataExport: return Copy.text("premium.exportInfo")
        case .iCloudSync: return Copy.text("premium.syncInfo")
        case .menstrualAnalysis: return Copy.text("premium.cycleInfo")
        case .customLabels: return Copy.text("premium.labelsInfo")
        case .medicationReminder: return Copy.text("premium.reminderInfo")
        case .weatherTracking: return Copy.text("premium.weatherInfo")
        }
    }
}

/// 购买类型
enum PurchaseType: String, CaseIterable, Identifiable {
    case monthly = "monthly"
    case yearly = "yearly"
    case lifetime = "lifetime"
    
    var id: String { rawValue }
    
    var productId: String {
        switch self {
        case .monthly: return "com.xxl.migraine_note.pro.monthly"
        case .yearly: return "com.xxl.migraine_note.pro.yearly_2"
        case .lifetime: return "com.xxl.migraine_note.pro.lifetime"
        }
    }
    
    var displayName: String {
        switch self {
        case .monthly: return Copy.text("premium.monthly")
        case .yearly: return Copy.text("premium.yearly")
        case .lifetime: return Copy.text("premium.lifetime")
        }
    }
    
    var period: String {
        switch self {
        case .monthly: return Copy.text("premium.perMonth")
        case .yearly: return Copy.text("premium.perYear")
        case .lifetime: return ""
        }
    }
    
    var subtitle: String {
        switch self {
        case .monthly: return Copy.text("premium.monthRenew")
        case .yearly: return Copy.text("premium.yearRenew")
        case .lifetime: return Copy.text("premium.once")
        }
    }
    
    func purchaseTitle(displayPrice: String, in language: AppLanguage = .current) -> String {
        let key = switch self {
        case .monthly: "premium.buyMonth"
        case .yearly: "premium.buyYear"
        case .lifetime: "premium.buyOnce"
        }
        return Copy.format(key, in: language, displayPrice)
    }

    static let defaultPlan: PurchaseType = .yearly
}

/// 高级版状态管理单例
@Observable
class PremiumManager {
    static let shared = PremiumManager()
    
    /// 当前是否为高级版用户
    var isPremium: Bool {
        #if DEBUG
        if let override = debugPremiumOverride {
            return override
        }
        #endif
        return _isPremium
    }
    
    /// 当前购买类型（nil 表示未购买）
    var currentPurchaseType: PurchaseType?
    
    /// 订阅到期日期（买断为 nil）
    var expirationDate: Date?
    
    #if DEBUG
    /// 测试环境：高级版状态覆盖开关
    var debugPremiumOverride: Bool? {
        didSet {
            if !ProcessInfo.processInfo.arguments.contains("-inMemoryTesting") {
                UserDefaults.standard.set(debugPremiumOverride, forKey: "debug_premium_override")
            }
        }
    }
    #endif
    
    // MARK: - Private
    
    private var _isPremium: Bool = false {
        didSet {
            UserDefaults.standard.set(_isPremium, forKey: "is_premium")
        }
    }
    
    private init() {
        // 从缓存恢复状态
        _isPremium = UserDefaults.standard.bool(forKey: "is_premium")
        
        if let typeRaw = UserDefaults.standard.string(forKey: "purchase_type") {
            currentPurchaseType = PurchaseType(rawValue: typeRaw)
        }
        
        expirationDate = UserDefaults.standard.object(forKey: "expiration_date") as? Date
        // 冷启动时不使用过期订阅缓存解锁。宽限期等权益由 StoreKit 当前交易确认。
        _isPremium = _isPremium && Self.canUseCache(type: currentPurchaseType, expiration: expirationDate)
        
        #if DEBUG
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil,
           UserDefaults.standard.object(forKey: "debug_premium_override") != nil {
            debugPremiumOverride = UserDefaults.standard.bool(forKey: "debug_premium_override")
        }
        #endif
    }
    
    static func canUseCache(type: PurchaseType?, expiration: Date?, now: Date = Date()) -> Bool {
        switch type {
        case .lifetime: return true
        case .monthly, .yearly: return expiration.map { $0 > now } ?? false
        case nil: return false
        }
    }

    // MARK: - 检查某个功能是否可用
    
    func isFeatureAvailable(_ feature: PremiumFeature) -> Bool {
        return isPremium
    }
    
    // MARK: - 更新购买状态
    
    func updatePurchaseStatus(isPremium: Bool, type: PurchaseType?, expiration: Date?) {
        guard _isPremium != isPremium || currentPurchaseType != type || expirationDate != expiration else { return }
        _isPremium = isPremium
        currentPurchaseType = type
        expirationDate = expiration
        
        // 持久化
        UserDefaults.standard.set(type?.rawValue, forKey: "purchase_type")
        UserDefaults.standard.set(expiration, forKey: "expiration_date")
    }
    
    // MARK: - 状态描述
    
    var statusDescription: String {
        if isPremium {
            #if DEBUG
            if debugPremiumOverride == true {
                return Copy.text("premium.debug")
            }
            #endif
            
            if let type = currentPurchaseType {
                switch type {
                case .lifetime:
                    return Copy.text("premium.forever")
                case .monthly, .yearly:
                    if let date = expirationDate {
                        return Copy.format("premium.expires", type.displayName, date.fullDate())
                    }
                    return type.displayName
                }
            }
            return Copy.text("premium.paid")
        }
        return Copy.text("premium.free")
    }
}

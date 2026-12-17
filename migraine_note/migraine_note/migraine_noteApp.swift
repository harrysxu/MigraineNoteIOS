//
//  migraine_noteApp.swift
//  migraine_note
//
//  Created by 徐晓龙 on 2026/2/1.
//

import SwiftUI
import SwiftData
import CoreData
import Combine

@main
struct migraine_noteApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var themeManager = ThemeManager()
    
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            AttackRecord.self,
            Symptom.self,
            Trigger.self,
            MedicationLog.self,
            Medication.self,
            WeatherSnapshot.self,
            UserProfile.self,
            CustomLabelConfig.self,
            HealthEvent.self
        ])
        
        // 根据用户设置决定是否启用iCloud同步
        #if DEBUG && targetEnvironment(simulator)
        let useMemoryStore = ProcessInfo.processInfo.arguments.contains("-inMemoryTesting")
            || ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        if useMemoryStore && ProcessInfo.processInfo.arguments.contains("-testFirstVisit") {
            UserDefaults.standard.removeObject(forKey: "hasCompletedOnboarding")
        }
        #else
        let useMemoryStore = false
        #endif
        let syncEnabled = !useMemoryStore && SyncSettingsManager.isSyncCurrentlyEnabled()
        
        let modelConfiguration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: useMemoryStore,
            cloudKitDatabase: syncEnabled ? .automatic : .none
        )

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            // 打印详细错误信息以便调试
            print("❌ ModelContainer 创建失败: \(error)")
            print("错误详情: \(error.localizedDescription)")
            
            print("错误类型: \(type(of: error))")

            fatalError("无法创建 ModelContainer。这通常是由于数据库 schema 更改导致的。\n" +
                      "解决方案：\n" +
                      "1. 在模拟器中删除应用并重新安装\n" +
                      "2. 或在设置 > 应用中清除应用数据\n" +
                      "错误详情: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environment(themeManager)  // 将主题管理器注入环境
                .applyAppTheme(themeManager.currentTheme)  // 应用主题设置
                .task(id: scenePhase) {
                    guard scenePhase == .active else { return }
                    #if DEBUG && targetEnvironment(simulator)
                    // 让单测先启动本地 StoreKit 会话，避免提前连接其他交易环境。
                    if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return }
                    #endif
                    await MedicationReminderManager.shared.refreshPendingLanguage()
                    await StoreKitManager.shared.updatePurchaseStatus()
                }
                .onAppear {
                    let context = sharedModelContainer.mainContext
                    // 初始化默认标签（逐条检查，不会重复插入）
                    LabelManager.shared.initializeDefaultLabelsIfNeeded(context: context)
                    // 启动时立即执行一次去重，清理历史遗留的重复标签
                    LabelManager.deduplicateLabels(context: context)
                }
                .onReceive(
                    NotificationCenter.default.publisher(for: .NSPersistentStoreRemoteChange)
                        .debounce(for: .seconds(3), scheduler: DispatchQueue.main)
                ) { _ in
                    // iCloud 远程数据同步后，执行标签去重
                    let context = sharedModelContainer.mainContext
                    LabelManager.deduplicateLabels(context: context)
                }
        }
        .modelContainer(sharedModelContainer)
    }
}

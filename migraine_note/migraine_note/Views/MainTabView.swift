//
//  MainTabView.swift
//  migraine_note
//
//  Created by AI Assistant on 2026/2/1.
//

import SwiftUI
import SwiftData

/// 延迟初始化视图包装器，避免 TabView 在启动时创建所有子视图
struct LazyView<Content: View>: View {
    let build: () -> Content
    init(_ build: @autoclosure @escaping () -> Content) {
        self.build = build
    }
    var body: some View {
        build()
    }
}

struct MainTabView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedTab = 0
    @State private var dataView: AnalyticsView.DataViewType = .analytics
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    
    var body: some View {
        ZStack {
            TabView(selection: $selectedTab) {
                // 首页（默认 Tab，不需要懒加载）
                HomeView(openCalendar: {
                    dataView = .calendar
                    selectedTab = 2
                })
                    .tabItem {
                        Label("nav.home", systemImage: selectedTab == 0 ? "house.fill" : "house")
                    }
                    .tag(0)
                
                // 记录列表（懒加载，切换到该 Tab 时才创建）
                LazyView(AttackListView())
                    .tabItem {
                        Label("nav.entries", systemImage: selectedTab == 1 ? "list.bullet.clipboard.fill" : "list.bullet.clipboard")
                    }
                    .tag(1)
                
                // 数据（统计+日历）- 高级功能
                PremiumGateView(feature: .advancedAnalytics) {
                    AnalyticsView(modelContext: modelContext, selectedView: $dataView)
                }
                    .tabItem {
                        Label("nav.insights", systemImage: selectedTab == 2 ? "chart.bar.fill" : "chart.bar")
                    }
                    .tag(2)
                
                // 我的（药箱+设置）（懒加载）
                LazyView(ProfileView())
                    .tabItem {
                        Label("nav.profile", systemImage: selectedTab == 3 ? "person.circle.fill" : "person.circle")
                    }
                    .tag(3)
            }
            .tint(Color.journalTint)
            .accessibilityHidden(!hasCompletedOnboarding)
            .allowsHitTesting(hasCompletedOnboarding)
            
            // Onboarding覆盖层
            if !hasCompletedOnboarding {
                OnboardingView(isOnboardingComplete: $hasCompletedOnboarding)
                    .transition(.opacity)
                    .zIndex(100)
            }
        }
        .withGlobalToast()
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: hasCompletedOnboarding)
        // 使用 .onReceive 替代 addObserver，自动管理生命周期，避免观察者泄漏
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("SwitchToRecordListTab"))) { _ in
            selectedTab = 1
        }
    }
}

#Preview {
    MainTabView()
        .modelContainer(for: [AttackRecord.self], inMemory: true)
}

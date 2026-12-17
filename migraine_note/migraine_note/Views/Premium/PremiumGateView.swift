//
//  PremiumGateView.swift
//  migraine_note
//
//  高级功能拦截组件
//

import SwiftUI

/// 高级功能拦截视图 - 非 Pro 用户展示升级引导
struct PremiumGateView<Content: View>: View {
    let feature: PremiumFeature
    let content: () -> Content
    
    @State private var premiumManager = PremiumManager.shared
    @State private var showSample = false
    @State private var showSubscription = false
    
    init(feature: PremiumFeature, @ViewBuilder content: @escaping () -> Content) {
        self.feature = feature
        self.content = content
    }
    
    var body: some View {
        if premiumManager.isFeatureAvailable(feature) {
            content()
        } else {
            premiumLockedView
        }
    }
    
    private var premiumLockedView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if feature == .advancedAnalytics {
                    JournalHeading(title: Copy.text("nav.insights"))
                }
                VStack(alignment: .leading, spacing: 14) {
                    Image(systemName: feature.icon)
                        .font(.title.weight(.medium))
                        .foregroundStyle(Color.journalTint)
                        .frame(width: 60, height: 60)
                        .background(Color.journalTint.opacity(0.1), in: RoundedRectangle(cornerRadius: 18))
                        .accessibilityHidden(true)
                    Text(feature.displayName).font(.title2.bold())
                    Text(feature == .advancedAnalytics
                         ? Copy.text("premium.gateInfo")
                         : feature.description)
                        .foregroundStyle(Color.journalMuted)
                    Label(Copy.text("premium.lock"), systemImage: "lock")
                        .font(.subheadline)
                        .foregroundStyle(Color.journalMuted)
                    Button {
                        showSubscription = true
                    } label: {
                        Text(Copy.text("premium.view"))
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .background(Color.actionTeal, in: RoundedRectangle(cornerRadius: 14))
                    }
                    .accessibilityIdentifier("gate.plans")
                }
                .journalPanel()
                if feature == .advancedAnalytics {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(Copy.text("premium.preview")).font(.headline)
                        Button { showSample = true } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "doc.text.magnifyingglass").font(.title2)
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(Copy.text("sample.open")).font(.body.weight(.medium)).foregroundStyle(Color.textPrimary)
                                    Text(Copy.text("sample.privacy")).font(.subheadline).foregroundStyle(Color.journalMuted)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.footnote)
                            }
                            .multilineTextAlignment(.leading)
                            .journalPanel()
                        }
                        .accessibilityIdentifier("gate.sample")
                    }
                }
                VStack(alignment: .leading, spacing: 10) {
                    Text(Copy.text("premium.more")).font(.headline)
                    Text(PremiumFeature.advertisedFeatures.filter { $0 != feature }.prefix(3)
                        .map(\.displayName).joined(separator: "、"))
                        .foregroundStyle(Color.journalMuted)
                        .font(.subheadline)
                }
            }
            .padding(20)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(Color.journalCanvas.ignoresSafeArea())
        .sheet(isPresented: $showSubscription) { SubscriptionView() }
        .sheet(isPresented: $showSample) {
            NavigationStack {
                SampleReportView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(Copy.text("common.done")) { showSample = false }
                        }
                    }
            }
        }
    }

}

// MARK: - 便捷修饰符

extension View {
    /// 为视图添加高级版拦截
    /// 用于 NavigationLink 的目标视图
    func premiumGated(feature: PremiumFeature) -> some View {
        PremiumGateView(feature: feature) {
            self
        }
    }
}

/// 高级版标记角标 - 用于设置行等入口处显示 Pro 角标
struct PremiumBadge: View {
    @State private var premiumManager = PremiumManager.shared
    
    var body: some View {
        if !premiumManager.isPremium {
            Text(Copy.text("premium.paid"))
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(
                    LinearGradient(
                        colors: [Color.orange, Color.yellow],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .cornerRadius(4)
        }
    }
}

// MARK: - Preview

#Preview("Locked") {
    NavigationStack {
        PremiumGateView(feature: .advancedAnalytics) {
            Text("Premium Content")
        }
        .navigationTitle(Copy.text("premium.insights"))
    }
}

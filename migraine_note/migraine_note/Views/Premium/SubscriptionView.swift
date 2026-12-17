//
//  SubscriptionView.swift
//  migraine_note
//
//  订阅购买页面
//

import SwiftUI
import StoreKit

/// 订阅购买页面
struct SubscriptionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var premiumManager = PremiumManager.shared
    @State private var storeManager = StoreKitManager.shared
    @State private var selectedPlan = PurchaseType.defaultPlan
    @State private var showSuccessAlert = false
    @State private var showRestoreAlert = false
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.md) {
                    Text(Copy.text("premium.intro"))
                        .font(.body)
                        .foregroundStyle(Color.textPrimary.opacity(0.75))
                        .frame(maxWidth: .infinity, alignment: .leading)

                    pricingSection
                    purchaseButton
                    footerSection
                    featuresSection
                }
                .padding(Spacing.md)
                .frame(maxWidth: 620)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle(Copy.text("premium.title"))
            .background(Color.journalCanvas.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(Color.textPrimary.opacity(0.75))
                    }
                    .accessibilityLabel(Copy.text("a11y.closePlans"))
                    .accessibilityIdentifier("subscription.close")
                }
            }
        }
        .task {
            await storeManager.loadProducts()
        }
        .alert(Copy.text("premium.success"), isPresented: $showSuccessAlert) {
            Button(Copy.text("common.ok")) {
                dismiss()
            }
        } message: {
            Text(Copy.text("premium.opened"))
        }
        .alert(Copy.text("premium.restored"), isPresented: $showRestoreAlert) {
            Button(Copy.text("common.ok")) {
                dismiss()
            }
        } message: {
            Text(Copy.text("premium.restoreInfo"))
        }
        .onChange(of: storeManager.purchaseState) { _, newValue in
            if newValue == .purchased {
                showSuccessAlert = true
            } else if newValue == .restored {
                showRestoreAlert = true
            }
        }
    }
    
    // MARK: - 功能亮点
    
    private var featuresSection: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            ForEach(PremiumFeature.advertisedFeatures, id: \.rawValue) { feature in
                HStack(spacing: 12) {
                    if !typeSize.isAccessibilitySize {
                        Image(systemName: feature.icon)
                            .font(.body)
                            .foregroundStyle(Color.journalTint)
                            .frame(width: 28)
                    }
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text(feature.displayName)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Color.textPrimary)
                        
                        Text(feature.description)
                            .font(.caption)
                            .foregroundStyle(Color.textPrimary.opacity(0.75))
                    }
                    
                    if !typeSize.isAccessibilitySize {
                        Spacer()
                        Image(systemName: "checkmark.circle.fill")
                            .font(.body)
                            .foregroundStyle(Color.journalTint)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 8)
                .accessibilityElement(children: .combine)
                
                if feature != PremiumFeature.advertisedFeatures.last {
                    Divider()
                        .padding(.leading, typeSize.isAccessibilitySize ? 0 : 40)
                }
            }
        }
        .padding(Spacing.md)
        .background(Color.journalSurface)
        .cornerRadius(Spacing.cornerRadiusMedium)
    }
    
    // MARK: - 价格方案
    
    private var pricingSection: some View {
        VStack(spacing: Spacing.sm) {
            Text(Copy.text("premium.choose"))
                .font(.headline)
                .foregroundStyle(Color.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            ForEach(PurchaseType.allCases) { plan in
                pricingCard(plan)
            }
        }
    }
    
    private func pricingCard(_ plan: PurchaseType) -> some View {
        let isSelected = selectedPlan == plan
        let price = storeManager.product(for: plan)?.displayPrice
        let amount = price.map { $0 + plan.period } ?? (storeManager.isLoadingProducts ? Copy.text("premium.loading") : Copy.text("premium.unavailable"))

        return Button {
            selectedPlan = plan
        } label: {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xs))
                : AnyLayout(HStackLayout(spacing: Spacing.sm))
            layout {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Color.journalTint : Color.textPrimary.opacity(0.75))

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Spacing.sm) {
                        planLabel(plan).fixedSize()
                        Spacer(minLength: 0)
                        Text(amount).font(.headline).fixedSize()
                    }
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        planLabel(plan)
                        Text(amount).font(.headline)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .foregroundStyle(Color.textPrimary)
            .multilineTextAlignment(.leading)
            .padding(Spacing.md)
            .background(
                RoundedRectangle(cornerRadius: Spacing.cornerRadiusMedium)
                    .fill(isSelected ? Color.journalTint.opacity(0.08) : Color.journalSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Spacing.cornerRadiusMedium)
                    .stroke(isSelected ? Color.journalTint : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
        .disabled(storeManager.purchaseState == .purchasing)
        .accessibilityLabel(plan.displayName)
        .accessibilityValue(Copy.format("a11y.plan", amount, plan.subtitle))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("subscription.\(plan.rawValue)")
    }

    private func planLabel(_ plan: PurchaseType) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(plan.displayName).font(.body.weight(.semibold))
            Text(plan.subtitle)
                .font(.footnote)
                .foregroundStyle(Color.textPrimary.opacity(0.75))
        }
    }

    private var purchaseButton: some View {
        VStack(spacing: Spacing.sm) {
            Button {
                let plan = selectedPlan
                Task { await storeManager.purchase(type: plan) }
            } label: {
                Text(purchaseButtonTitle)
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 32)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.actionTeal)
            .controlSize(.large)
            .disabled(!canPurchaseSelectedPlan)
            .accessibilityIdentifier("subscription.purchase")

            if let error = storeManager.errorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(Color.statusError)
                    .accessibilityIdentifier("subscription.error")
            }
            if storeManager.purchaseState == .pending {
                Text(Copy.text("premium.pendingInfo"))
                    .font(.footnote)
                    .foregroundStyle(Color.textPrimary.opacity(0.75))
                    .accessibilityIdentifier("subscription.pending")
                Button(Copy.text("premium.declined")) {
                    storeManager.acknowledgeDeclinedRequest()
                }
                .frame(minHeight: 44)
                .foregroundStyle(Color.textPrimary)
                .underline()
                .accessibilityIdentifier("subscription.declined")
            }

            if !storeManager.isLoadingProducts && storeManager.product(for: selectedPlan) == nil {
                Button(Copy.text("premium.retry")) {
                    Task { await storeManager.loadProducts() }
                }
                .frame(minHeight: 44)
                .disabled(storeManager.purchaseState == .purchasing)
                .foregroundStyle(Color.textPrimary)
                .underline()
                .accessibilityIdentifier("subscription.retry")
                Text("premium.otherPlans").font(.footnote)
            }
        }
    }

    private var purchaseButtonTitle: String {
        if storeManager.purchaseState == .purchasing { return Copy.text("premium.busy") }
        if premiumManager.isPremium { return Copy.text("premium.active") }
        if storeManager.purchaseState == .pending { return Copy.text("premium.pending") }
        if storeManager.isLoadingProducts { return Copy.text("premium.loadingPrice") }
        guard let price = storeManager.product(for: selectedPlan)?.displayPrice else {
            return Copy.text("premium.missing")
        }

        return selectedPlan.purchaseTitle(displayPrice: price)
    }

    private var canPurchaseSelectedPlan: Bool {
        !premiumManager.isPremium &&
        storeManager.purchaseState != .purchasing &&
        storeManager.purchaseState != .pending &&
        !storeManager.isLoadingProducts &&
        storeManager.product(for: selectedPlan) != nil
    }

    private var footerSection: some View {
        VStack(spacing: Spacing.sm) {
            Button {
                Task { await storeManager.restorePurchases() }
            } label: {
                Text(Copy.text("premium.restore"))
                    .font(.body.weight(.medium))
                    .foregroundStyle(Color.textPrimary)
                    .underline()
                    .frame(minHeight: 44)
            }
            .disabled(storeManager.purchaseState == .purchasing)
            .accessibilityIdentifier("subscription.restore")

            Text(Copy.text("premium.billing"))
            Text(Copy.text("premium.cancel"))

            let links = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.sm))
                : AnyLayout(HStackLayout(spacing: Spacing.md))
            links {
                Link(Copy.text("settings.terms"), destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                    .frame(minHeight: 44)
                Link(Copy.text("settings.privacy"), destination: URL(string: "https://harrysxu.github.io/MigraineNoteIOS/pages/privacy-policy.html")!)
                    .frame(minHeight: 44)
            }
            .font(.subheadline)
            .underline()
        }
        .font(.footnote)
        .foregroundStyle(Color.textPrimary.opacity(0.75))
        .multilineTextAlignment(.leading)
    }
}

// MARK: - Preview

#Preview {
    SubscriptionView()
}

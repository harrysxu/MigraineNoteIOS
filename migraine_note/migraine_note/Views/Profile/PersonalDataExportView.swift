import SwiftUI

struct PersonalDataExportView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var premiumManager = PremiumManager.shared
    @State private var showSubscription = false

    var body: some View {
        Group {
            if premiumManager.isFeatureAvailable(.dataExport) {
                DataExportView()
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: Spacing.lg) {
                        Text(Copy.text("export.mine"))
                            .font(.title2.weight(.semibold))
                            .accessibilityAddTraits(.isHeader)

                        Text(Copy.text("export.lock"))
                            .foregroundStyle(Color.textPrimary.opacity(0.75))

                        VStack(alignment: .leading, spacing: Spacing.md) {
                            if typeSize.isAccessibilitySize {
                                Text(Copy.text("export.csv"))
                                Text(Copy.text("export.pdf"))
                            } else {
                                Label(Copy.text("export.csv"), systemImage: "tablecells")
                                Label(Copy.text("export.pdf"), systemImage: "doc.text")
                            }
                        }
                        .foregroundStyle(Color.textPrimary.opacity(0.75))

                        PrimaryButton(title: Copy.text("premium.view"), action: { showSubscription = true })
                            .multilineTextAlignment(.center)
                            .accessibilityIdentifier("personalExport.viewPlans")
                    }
                    .foregroundStyle(Color.textPrimary)
                    .journalPanel()
                    .padding(Spacing.md)
                    .frame(maxWidth: 620, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
                .background(Color.journalCanvas.ignoresSafeArea())
                .navigationTitle(Copy.text("premium.exports"))
                .navigationBarTitleDisplayMode(.inline)
            }
        }
        .toolbar(.hidden, for: .tabBar)
        .sheet(isPresented: $showSubscription) {
            SubscriptionView()
        }
    }
}

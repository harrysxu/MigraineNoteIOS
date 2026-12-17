import SwiftUI

struct OnboardingView: View {
    @Binding var isOnboardingComplete: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                HStack {
                    Image("AppLogo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 70, height: 70)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .accessibilityHidden(true)
                    Spacer()
                    Button("onboarding.skip") { isOnboardingComplete = true }
                        .frame(minWidth: 44, minHeight: 44)
                        .foregroundStyle(Color.journalMuted)
                }
                VStack(alignment: .leading, spacing: 10) {
                    Text("onboarding.title")
                        .font(.largeTitle.bold())
                        .accessibilityAddTraits(.isHeader)
                    Text("onboarding.subtitle")
                        .foregroundStyle(Color.journalMuted)
                        .font(.title3)
                }
                VStack(alignment: .leading, spacing: 24) {
                    feature("onboarding.recordTitle", "onboarding.recordDescription", icon: "square.and.pencil")
                    feature("onboarding.quickTitle", "onboarding.quickDescription", icon: "timer")
                    feature("onboarding.reportTitle", "onboarding.reportDescription", icon: "doc.text")
                }
                Divider()
                Label("onboarding.privacy", systemImage: "lock.shield")
                    .font(.footnote)
                    .foregroundStyle(Color.journalMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            PrimaryButton(title: Copy.text("onboarding.continue", in: .current), action: { isOnboardingComplete = true })
                .accessibilityIdentifier("welcome.continue")
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
                .background(Color.backgroundPrimary)
        }
        .background(Color.backgroundPrimary.ignoresSafeArea())
    }

    private func feature(_ title: LocalizedStringKey, _ description: LocalizedStringKey, icon: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(Color.journalTint)
                .frame(width: 26)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.headline)
                Text(description).font(.body).foregroundStyle(Color.journalMuted)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

import SwiftUI
import UIKit

struct LanguageSettingsView: View {
    private let language = AppLanguage.current

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.md) {
                Label(language.menuName, systemImage: "globe")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color.textPrimary)

                Text(Copy.text("settings.languageInfo", in: language))
                    .font(.body)
                    .foregroundStyle(Color.journalMuted)
                    .fixedSize(horizontal: false, vertical: true)

                Button(action: openSystemLanguageSettings) {
                    Label(Copy.text("settings.openLanguageSettings", in: language),
                          systemImage: "gearshape")
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("languageSettings.openSystemSettings")
            }
            .padding(Spacing.md)
            .frame(maxWidth: 620, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Color.journalCanvas.ignoresSafeArea())
        .navigationTitle(Copy.text("settings.language", in: language))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func openSystemLanguageSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

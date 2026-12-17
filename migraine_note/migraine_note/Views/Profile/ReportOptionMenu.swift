import SwiftUI

/// Keep the field name visible alongside its selection, including in VoiceOver.
struct ReportOptionMenu<Selection: Hashable, Options: View>: View {
    let title: String
    let value: String
    @Binding var selection: Selection
    @ViewBuilder let options: () -> Options

    var body: some View {
        Menu {
            Picker(title, selection: $selection, content: options)
        } label: {
            ViewThatFits(in: .horizontal) {
                HStack {
                    heading.fixedSize()
                    Spacer(minLength: 12)
                    choice.fixedSize()
                }
                VStack(alignment: .leading, spacing: 6) {
                    heading
                    choice
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(title)
        .accessibilityValue(value)
    }

    private var heading: some View {
        Text(title).font(.headline).foregroundStyle(Color.textPrimary)
    }

    private var choice: some View {
        Label(value, systemImage: "chevron.up.chevron.down")
            .foregroundStyle(Color.journalTint)
    }
}

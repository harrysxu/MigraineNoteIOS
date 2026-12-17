//
//  HorizontalPainSlider.swift
//  migraine_note
//
//  Created on 2026/2/2.
//

import SwiftUI

// MARK: - 横向疼痛强度滑块组件

/// 横向滑块 - 用于疼痛强度评估的情感化交互组件
struct HorizontalPainSlider: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    @Binding var isDragging: Bool

    @Environment(\.dynamicTypeSize) private var typeSize

    init(
        value: Binding<Int>,
        range: ClosedRange<Int> = 0...10,
        isDragging: Binding<Bool> = .constant(false)
    ) {
        self._value = value
        self.range = range
        self._isDragging = isDragging
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    Text(Copy.text("record.score")).font(.headline).fixedSize()
                    Spacer(minLength: 8)
                    readout.fixedSize()
                }
                VStack(alignment: .leading) {
                    Text(Copy.text("record.score")).font(.headline)
                    readout
                }
            }
            .accessibilityHidden(true)

            Slider(value: Binding(
                get: { Double(value) },
                set: { value = Int($0.rounded()) }
            ), in: Double(range.lowerBound)...Double(range.upperBound), step: 1) { editing in
                isDragging = editing
            }
            .tint(Color.journalTint)
            .frame(minHeight: 44)
            .accessibilityLabel(Copy.text("record.score"))
            .accessibilityValue(value == 0 ? Copy.text("record.notSelected") : "\(Copy.format("a11y.score", Int64(value))) · \(painDescription)")
            .accessibilityIdentifier("record.intensity")

            let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: typeSize.isAccessibilitySize ? 3 : 5)
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(range.filter { $0 > 0 }, id: \.self) { tick in
                    Button {
                        value = tick
                    } label: {
                        Text("\(tick)")
                            .font(.body.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(value == tick ? Color.white : Color.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(value == tick ? Color.actionTeal : Color.journalCanvas,
                                        in: RoundedRectangle(cornerRadius: 11))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Copy.format("a11y.score", Int64(tick)))
                    .accessibilityAddTraits(value == tick ? .isSelected : [])
                    .accessibilityIdentifier("record.intensity.\(tick)")
                }
            }
        }
    }

    private var readout: some View {
        Text(value == 0 ? Copy.text("record.scale") : "\(value)/10 · \(painDescription)")
            .font(.subheadline.weight(.medium))
            .foregroundStyle(value == 0 ? Color.journalMuted : Color.journalTint)
    }

    private var painDescription: String {
        switch value {
        case 0:
            return Copy.text("score.none")
        case 1...2:
            return Copy.text("score.slight")
        case 3...4:
            return Copy.text("score.mild")
        case 5...6:
            return Copy.text("score.medium")
        case 7...8:
            return Copy.text("score.severe")
        case 9...10:
            return Copy.text("score.extreme")
        default:
            return ""
        }
    }

}

// MARK: - 预览

#Preview("Horizontal Pain Slider") {
    @Previewable @State var value = 5
    @Previewable @State var isDragging = false

    VStack(spacing: 40) {
        Text("疼痛强度评估")
            .font(.title.bold())

        HorizontalPainSlider(
            value: $value,
            range: 0...10,
            isDragging: $isDragging
        )
        .padding(.horizontal, 20)

        Text("当前值: \(value)")
            .font(.headline)
            .foregroundStyle(Color.textSecondary)
    }
    .padding()
    .background(Color.backgroundPrimary)
}

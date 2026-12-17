//
//  RecordingComfortToggle.swift
//  migraine_note
//
//  Created by Codex on 2026/7/4.
//

import SwiftUI

struct RecordingComfortToggle: View {
    @Binding var isEnabled: Bool
    var fillsRow = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: typeSize.isAccessibilitySize ? 16 : 22)
        Button {
            isEnabled.toggle()
        } label: {
            HStack(spacing: 8) {
                if !typeSize.isAccessibilitySize {
                    Image(systemName: isEnabled ? "moon.fill" : "moon")
                        .font(.subheadline.weight(.semibold))
                }
                Text("record.comfort")
                    .font(.subheadline.weight(.medium))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(isEnabled ? Color.white : Color.journalTint)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: fillsRow ? .infinity : nil, minHeight: 44)
            .background(isEnabled ? Color.actionTeal : Color.journalSurface, in: shape)
            .overlay(shape.strokeBorder(isEnabled ? Color.clear : Color.divider))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("record.comfort")
        .accessibilityValue(Text(isEnabled ? "common.enabled" : "common.disabled"))
        .accessibilityIdentifier("record.comfort")
    }
}

struct RecordingComfortHeader: View {
    @Binding var isComfortMode: Bool
    let hasIntensity: Bool
    let hasLocation: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ViewThatFits(in: .horizontal) {
            if !typeSize.isAccessibilitySize {
                HStack(spacing: 12) {
                    HStack(spacing: 12) { statuses }.fixedSize()
                    Spacer(minLength: 0)
                    RecordingComfortToggle(isEnabled: $isComfortMode).fixedSize()
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) { statuses }.fixedSize()
                    VStack(alignment: .leading, spacing: 8) { statuses }
                }
                RecordingComfortToggle(isEnabled: $isComfortMode, fillsRow: true)
            }
        }
    }

    @ViewBuilder private var statuses: some View {
        status(Copy.text("record.score", in: .current), complete: hasIntensity)
            .accessibilityIdentifier("record.status.intensity")
        status(Copy.text("record.location", in: .current), complete: hasLocation)
            .accessibilityIdentifier("record.status.location")
    }

    private func status(_ title: String, complete: Bool) -> some View {
        Label(title, systemImage: complete ? "checkmark.circle.fill" : "circle")
            .labelStyle(.titleAndIcon)
            .font(.subheadline.weight(.medium))
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(complete ? Color.journalTint : Color.journalMuted)
            .accessibilityLabel(title)
            .accessibilityValue(Text(complete ? "common.completed" : "common.notCompleted"))
    }
}

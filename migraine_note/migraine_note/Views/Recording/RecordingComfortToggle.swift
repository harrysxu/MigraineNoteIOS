//
//  RecordingComfortToggle.swift
//  migraine_note
//
//  Created by Codex on 2026/7/4.
//

import SwiftUI

struct RecordingComfortToggle: View {
    @Binding var isEnabled: Bool
    
    var body: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                isEnabled.toggle()
            }
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.impactOccurred()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: isEnabled ? "moon.fill" : "moon")
                    .font(.subheadline.weight(.semibold))
                Text("低刺激")
                    .font(.subheadline.weight(.medium))
            }
            .foregroundStyle(isEnabled ? Color.backgroundPrimary : Color.textSecondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(isEnabled ? Color.textPrimary : Color.backgroundSecondary)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(isEnabled ? Color.clear : Color.divider, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("低刺激模式")
        .accessibilityHint(isEnabled ? "当前已开启" : "当前已关闭")
    }
}

struct RecordingComfortHeader: View {
    @Binding var isComfortMode: Bool
    let isEditMode: Bool
    let completedKeyItems: Int
    
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(isEditMode ? "编辑记录" : "记录头痛")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Color.textPrimary)
                    Text("先填关键项，其他可以之后补充")
                        .font(.caption)
                        .foregroundStyle(Color.textSecondary)
                }
                
                Spacer()
                
                RecordingComfortToggle(isEnabled: $isComfortMode)
            }
            
            HStack(spacing: 8) {
                RecordingKeyItemPill(
                    title: "时间",
                    isDone: true
                )
                RecordingKeyItemPill(
                    title: "强度",
                    isDone: completedKeyItems >= 2
                )
                RecordingKeyItemPill(
                    title: "部位",
                    isDone: completedKeyItems >= 3
                )
                
                Spacer()
                
                Text("\(completedKeyItems)/3")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.textSecondary)
            }
        }
        .padding(16)
        .background(Color.backgroundSecondary)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

private struct RecordingKeyItemPill: View {
    let title: String
    let isDone: Bool
    
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                .font(.caption2.weight(.semibold))
            Text(title)
                .font(.caption.weight(.medium))
        }
        .foregroundStyle(isDone ? Color.statusSuccess : Color.textTertiary)
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(isDone ? Color.statusSuccess.opacity(0.12) : Color.backgroundTertiary)
        .clipShape(Capsule())
    }
}

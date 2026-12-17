//
//  AddCustomLabelChip.swift
//  migraine_note
//
//  Created on 2026/2/2.
//

import SwiftUI
import SwiftData

/// 添加自定义标签的芯片组件
struct AddCustomLabelChip: View {
    let category: LabelCategory
    let subcategory: String?
    let onLabelAdded: (String) -> Void
    
    @Environment(\.modelContext) private var modelContext
    
    @State private var showingAddSheet = false
    @State private var labelName = ""
    @State private var errorMessage: String?
    
    // 标签长度限制
    private let maxLabelLength = 10
    private let minLabelLength = 1
    
    var body: some View {
        Button {
            showingAddSheet = true
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "plus.circle")
                    .font(.caption)
                Text(Copy.text("history.custom"))
                    .font(.subheadline)
            }
            .padding(.horizontal, Spacing.sm)
            .padding(.vertical, Spacing.xs)
            .frame(minHeight: 44)
            .background(Color.backgroundTertiary)
            .foregroundStyle(Color.accentPrimary)
            .cornerRadius(CornerRadius.sm)
            .overlay(
                RoundedRectangle(cornerRadius: CornerRadius.sm)
                    .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .foregroundStyle(Color.accentPrimary.opacity(0.5))
            )
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $showingAddSheet) {
            addLabelSheet
        }
    }
    
    private var addLabelSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.lg) {
                    // 说明文字
                    VStack(spacing: Spacing.xs) {
                        Image(systemName: "tag.fill")
                            .font(.largeTitle)
                            .foregroundStyle(Color.accentPrimary)

                        Text(categoryDisplayName)
                            .font(.headline)

                        Text(Copy.format("label.hint", Int64(minLabelLength), Int64(maxLabelLength)))
                            .font(.subheadline)
                            .foregroundStyle(Color.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, Spacing.lg)

                    // 输入框
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        TextField(Copy.text("label.name"), text: $labelName)
                            .textFieldStyle(.roundedBorder)
                            .autocorrectionDisabled()
                            .onChange(of: labelName) { _, newValue in
                                // 限制输入长度
                                if newValue.count > maxLabelLength {
                                    labelName = String(newValue.prefix(maxLabelLength))
                                }
                                errorMessage = nil
                            }

                        // 字符计数提示
                        HStack {
                            if let error = errorMessage {
                                HStack(spacing: 6) {
                                    Image(systemName: "exclamationmark.circle.fill")
                                        .font(.caption)
                                    Text(error)
                                        .font(.caption)
                                }
                                .foregroundStyle(Color.statusError)
                            }

                            Spacer()

                            Text("\(labelName.count)/\(maxLabelLength)")
                                .font(.caption)
                                .foregroundStyle(
                                    labelName.count >= maxLabelLength
                                        ? Color.statusWarning
                                        : Color.textSecondary
                                )
                        }
                    }
                    .padding(.horizontal)

                }
            }
            .navigationTitle(Copy.text("label.new"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Copy.text("record.cancel")) {
                        dismissSheet()
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.text("common.add")) {
                        addLabel()
                    }
                    .disabled(labelName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
    
    private var categoryDisplayName: String {
        switch category {
        case .symptom:
            if let sub = subcategory {
                return sub == SymptomSubcategory.western.rawValue ? Copy.text("label.western") : Copy.text("record.tcmSymptoms")
            }
            return Copy.text("record.symptoms")
        case .trigger:
            return Copy.text("label.trigger")
        case .painQuality:
            return Copy.text("record.painQuality")
        case .intervention:
            return Copy.text("record.intervention")
        case .aura:
            return Copy.text("record.auraType")
        }
    }
    
    private func addLabel() {
        let trimmedName = labelName.trimmingCharacters(in: .whitespaces)
        
        // 验证标签名称不能为空
        guard !trimmedName.isEmpty else {
            errorMessage = Copy.text("label.empty")
            return
        }
        
        // 验证标签长度
        guard trimmedName.count >= minLabelLength else {
            errorMessage = Copy.format("label.minimum", Int64(minLabelLength))
            return
        }
        
        guard trimmedName.count <= maxLabelLength else {
            errorMessage = Copy.format("label.limit", Int64(maxLabelLength))
            return
        }
        
        do {
            try LabelManager.addCustomLabel(
                category: category,
                displayName: trimmedName,
                subcategory: subcategory,
                context: modelContext
            )
            
            // 成功触觉反馈
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
            
            // 回调通知父视图
            onLabelAdded(trimmedName)
            
            dismissSheet()
        } catch {
            // 处理错误
            if let labelError = error as? LabelError {
                switch labelError {
                case .duplicateName:
                    errorMessage = Copy.text("label.duplicate")
                case .nameTooLong:
                    errorMessage = Copy.format("label.limit", Int64(maxLabelLength))
                case .invalidName:
                    errorMessage = Copy.text("label.invalid")
                case .cannotDeleteDefault, .cannotEditDefault:
                    errorMessage = Copy.text("label.failed")
                }
            } else {
                errorMessage = Copy.text("label.addFailed")
            }
            
            // 错误触觉反馈
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.error)
        }
    }
    
    private func dismissSheet() {
        showingAddSheet = false
        labelName = ""
        errorMessage = nil
    }
}

// MARK: - 预览

#Preview {
    struct PreviewContainer: View {
        @State private var selectedLabels: Set<String> = []
        
        var body: some View {
            VStack {
                FlowLayout(spacing: 8) {
                    SelectableChip(label: "恶心", isSelected: .constant(false))
                    SelectableChip(label: "呕吐", isSelected: .constant(true))
                    
                    AddCustomLabelChip(
                        category: .symptom,
                        subcategory: SymptomSubcategory.western.rawValue
                    ) { newLabel in
                        selectedLabels.insert(newLabel)
                    }
                }
                .padding()
                
                if !selectedLabels.isEmpty {
                    Text("已添加: \(selectedLabels.joined(separator: ", "))")
                        .font(.caption)
                        .foregroundStyle(Color.textSecondary)
                }
            }
            .background(Color.backgroundPrimary)
            .modelContainer(for: [CustomLabelConfig.self])
        }
    }
    
    return PreviewContainer()
}

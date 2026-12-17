//
//  AddLabelSheet.swift
//  migraine_note
//
//  Created by AI Assistant on 2026/2/4.
//

import SwiftUI
import SwiftData

/// 通用添加标签表单
struct AddLabelSheet: View {
    let category: LabelCategory
    let subcategory: String?
    
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @State private var labelName = ""
    @State private var errorMessage: String?
    
    private let maxLabelLength = 10
    private let minLabelLength = 1
    
    var body: some View {
        NavigationStack {
            VStack(spacing: Spacing.lg) {
                // 说明文字
                VStack(spacing: Spacing.xs) {
                    Image(systemName: "tag.fill")
                        .font(.largeTitle)
                        .foregroundStyle(Color.accentPrimary)
                    
                    Text("\(Copy.text("label.new")) · \(categoryDisplayName)")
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
                
                Spacer()
            }
            .navigationTitle(Copy.text("label.new"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Copy.text("record.cancel")) {
                        dismiss()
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
            return Copy.text("record.aura")
        }
    }
    
    private func addLabel() {
        let trimmedName = labelName.trimmingCharacters(in: .whitespaces)
        
        guard !trimmedName.isEmpty else {
            errorMessage = Copy.text("label.empty")
            return
        }
        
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
            
            dismiss()
        } catch {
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
}

#Preview {
    AddLabelSheet(
        category: .painQuality,
        subcategory: nil
    )
    .modelContainer(for: [CustomLabelConfig.self], inMemory: true)
}

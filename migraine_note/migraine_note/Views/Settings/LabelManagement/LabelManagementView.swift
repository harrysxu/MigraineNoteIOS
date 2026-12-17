//
//  LabelManagementView.swift
//  migraine_note
//
//  Created by AI Assistant on 2026/2/2.
//

import SwiftUI
import SwiftData

/// 标签管理主界面
struct LabelManagementView: View {
    @Environment(\.modelContext) private var modelContext
    
    @State private var selectedTab: LabelCategory = .symptom
    
    var body: some View {
        VStack(spacing: 0) {
            // Tab 选择器
            Picker(Copy.text("label.type"), selection: $selectedTab) {
                ForEach(LabelCategory.allCases, id: \.self) { category in
                    Text(category.displayName).tag(category)
                }
            }
            .pickerStyle(.menu)
            .padding()
            
            // Tab 内容
            TabView(selection: $selectedTab) {
                SymptomLabelEditor()
                    .tag(LabelCategory.symptom)
                
                TriggerLabelEditor()
                    .tag(LabelCategory.trigger)
                
                PainQualityLabelEditor()
                    .tag(LabelCategory.painQuality)
                
                InterventionLabelEditor()
                    .tag(LabelCategory.intervention)
                
                AuraLabelEditor()
                    .tag(LabelCategory.aura)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .navigationTitle(Copy.text("profile.manage"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        LabelManagementView()
    }
    .modelContainer(for: [CustomLabelConfig.self], inMemory: true)
}

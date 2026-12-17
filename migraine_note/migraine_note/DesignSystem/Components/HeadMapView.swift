//
//  HeadMapView.swift
//  migraine_note
//
//  Created by AI Assistant on 2026/2/1.
//

import SwiftUI

/// 头部疼痛部位交互式选择器
/// 提供前、后、左、右四个视角，用户可以点击选择疼痛的具体部位
struct HeadMapView: View {
    @Binding var selectedLocations: Set<PainLocation>
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var showDiagram = false

    private let choices: [PainLocation] = [
        .forehead, .vertex, .occipital, .leftTemple, .rightTemple, .neck,
        .leftOrbit, .rightOrbit, .wholehead, .leftParietal, .rightParietal
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("record.location").font(.headline)
                    Text("headmap.multiple").font(.caption).foregroundStyle(Color.journalMuted)
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer()
                if !typeSize.isAccessibilitySize {
                    Button {
                        showDiagram = true
                    } label: {
                        Label("headmap.chooseOnMap", systemImage: "brain.head.profile")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Color.journalTint)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("record.location.mode")
                }
            }
            let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: typeSize.isAccessibilitySize ? 1 : 3)
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(choices) { location in
                    let selected = selectedLocations.contains(location)
                    Button {
                        if selected { selectedLocations.remove(location) }
                        else { selectedLocations.insert(location) }
                    } label: {
                        Text(location.localizedName())
                            .font(.subheadline.weight(selected ? .semibold : .regular))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 3)
                            .padding(.vertical, 4)
                            .foregroundStyle(selected ? Color.white : Color.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(selected ? Color.actionTeal : Color.journalCanvas,
                                        in: RoundedRectangle(cornerRadius: 11))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(location.localizedName())
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityIdentifier("record.location.\(location.rawValue)")
                }
            }
        }
        .sheet(isPresented: $showDiagram) {
            HeadLocationPicker(selectedLocations: $selectedLocations)
        }
    }
}

private struct HeadLocationPicker: View {
    @Binding var selectedLocations: Set<PainLocation>
    @State private var direction = HeadViewDirection.front
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 4) {
                        ForEach(HeadViewDirection.allCases) { angle in
                            let current = direction == angle
                            Button {
                                direction = angle
                            } label: {
                                Text(angle.localizedName())
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(current ? Color.white : Color.journalMuted)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .background(current ? Color.actionTeal : Color.clear,
                                                in: RoundedRectangle(cornerRadius: 11))
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(current ? .isSelected : [])
                        }
                    }
                    .padding(4)
                    .background(Color.journalSurface, in: RoundedRectangle(cornerRadius: 14))

                    Text("headmap.orientationHint")
                        .font(.subheadline)
                        .foregroundStyle(Color.journalMuted)

                    if typeSize >= .xLarge {
                        ForEach(direction.availableLocations) { location in
                            selectionButton(location)
                        }
                    } else {
                        GeometryReader { geometry in
                            let size = geometry.size
                            ZStack {
                                diagram
                                    .accessibilityHidden(true)
                                    .allowsHitTesting(false)
                                ForEach(direction.availableLocations) { location in
                                    let point = position(of: location)
                                    selectionButton(location)
                                        .frame(width: min(size.width * 0.32, 114))
                                        .position(x: size.width * point.x, y: size.height * point.y)
                                }
                            }
                            .environment(\.layoutDirection, .leftToRight)
                        }
                        .frame(height: 318)
                    }

                    selectionButton(.wholehead)
                    Divider()
                    Text(selectedLocations.isEmpty
                         ? Copy.text("headmap.noneSelected", in: .current)
                         : Copy.counted("headmap.selectedCount", selectedLocations.count))
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    FlowLayout(spacing: 8) {
                        ForEach(PainLocation.allCases.filter { selectedLocations.contains($0) }) { location in
                            Button {
                                selectedLocations.remove(location)
                            } label: {
                                Label(location.localizedName(), systemImage: "xmark.circle.fill")
                                    .font(.subheadline.weight(.medium))
                                    .padding(.horizontal, 12)
                                    .frame(minHeight: 44)
                                    .background(Color.journalTint.opacity(0.10), in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(Color.journalTint)
                            .accessibilityLabel(Copy.format("headmap.remove", in: .current, location.localizedName()))
                            .accessibilityIdentifier("map.remove.\(location.rawValue)")
                        }
                    }
                }
                .padding(18)
                .frame(maxWidth: 448)
                .frame(maxWidth: .infinity)
            }
            .background(Color.journalCanvas.ignoresSafeArea())
            .navigationTitle("record.location")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("common.done") { dismiss() }
                        .accessibilityIdentifier("map.done")
                }
            }
        }
    }

    @ViewBuilder private var diagram: some View {
        if direction == .left || direction == .right {
            Image(systemName: "brain.head.profile")
                .resizable()
                .scaledToFit()
                .foregroundStyle(Color.journalTint.opacity(0.23))
                .scaleEffect(x: direction == .left ? 1 : -1, y: 1)
        } else {
            VStack(spacing: 0) {
                Capsule(style: .continuous)
                    .fill(Color.journalTint.opacity(0.08))
                    .overlay {
                        Capsule(style: .continuous).stroke(Color.journalTint.opacity(0.35), lineWidth: 2)
                    }
                    .padding(.horizontal, 42)
                if direction == .back {
                    RoundedRectangle(cornerRadius: 18)
                        .fill(Color.journalTint.opacity(0.08))
                        .frame(width: 124, height: 70)
                        .padding(.top, -14)
                }
            }
        }
    }

    private func selectionButton(_ location: PainLocation) -> some View {
        let selected = selectedLocations.contains(location)
        return Button {
            if selected { selectedLocations.remove(location) }
            else { selectedLocations.insert(location) }
        } label: {
            HStack(spacing: 4) {
                if selected {
                    Image(systemName: "checkmark")
                        .font(.caption.bold())
                        .accessibilityHidden(true)
                }
                Text(location.localizedName())
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 46)
            .foregroundStyle(selected ? Color.white : Color.textPrimary)
            .background(selected ? Color.actionTeal : Color.journalSurface,
                        in: RoundedRectangle(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color.journalTint.opacity(selected ? 0 : 0.32), lineWidth: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(location.localizedName())
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("map.region.\(location.rawValue)")
    }

    private func position(of location: PainLocation) -> CGPoint {
        if direction == .front {
            switch location {
            case .vertex: return CGPoint(x: 0.5, y: 0.09)
            case .forehead: return CGPoint(x: 0.5, y: 0.30)
            case .leftTemple: return CGPoint(x: 0.17, y: 0.44)
            case .rightTemple: return CGPoint(x: 0.83, y: 0.44)
            case .leftOrbit: return CGPoint(x: 0.31, y: 0.65)
            case .rightOrbit: return CGPoint(x: 0.69, y: 0.65)
            default: break
            }
        }
        if direction == .back {
            switch location {
            case .vertex: return CGPoint(x: 0.5, y: 0.09)
            case .occipital: return CGPoint(x: 0.5, y: 0.48)
            case .neck: return CGPoint(x: 0.5, y: 0.90)
            default: break
            }
        }
        let front: CGFloat = direction == .left ? 0.22 : 0.78
        switch location {
        case .vertex: return CGPoint(x: 0.5, y: 0.09)
        case .leftParietal, .rightParietal: return CGPoint(x: 1 - front, y: 0.235)
        case .leftTemple, .rightTemple: return CGPoint(x: 0.5, y: 0.435)
        case .leftOrbit, .rightOrbit: return CGPoint(x: front, y: 0.64)
        case .forehead: return CGPoint(x: front, y: 0.235)
        case .occipital: return CGPoint(x: 1 - front, y: 0.63)
        case .neck: return CGPoint(x: 0.5, y: 0.90)
        case .wholehead: return CGPoint(x: 0.5, y: 0.5)
        }
    }
}

#Preview("正面视图") {
    struct PreviewContainer: View {
        @State private var selectedLocations: Set<PainLocation> = [.forehead, .leftTemple]
        
        var body: some View {
            VStack {
                HeadMapView(selectedLocations: $selectedLocations)
                    .padding()
            }
            .background(Color.backgroundPrimary)
        }
    }
    
    return PreviewContainer()
}

#Preview("空状态") {
    struct PreviewContainer: View {
        @State private var selectedLocations: Set<PainLocation> = []
        
        var body: some View {
            VStack {
                HeadMapView(selectedLocations: $selectedLocations)
                    .padding()
            }
            .background(Color.backgroundPrimary)
        }
    }
    
    return PreviewContainer()
}

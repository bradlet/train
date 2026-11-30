//
//  TrainingScopeChips.swift
//  Train
//
//  The scope chip row at the top of Cardio → Progress (#17): Training (what
//  counts toward training), All (every cardio workout), then the athlete's
//  pinned family and type pills (`ProgressPills`), then ✎ to choose them.
//  Long-press a family chip to drill into one of its types (Running → Tempo
//  Run); a drilled-into type that isn't pinned shows as its own chip with a
//  clear button. The selection is sticky (`@AppStorage` in `HistoryView`).
//

import SwiftUI

/// Scope chips for a Progress segment.
struct TrainingScopeChips: View {
    @Binding var scope: TrainingScope
    /// The pinned family/type pills, in order.
    let pills: [TrainingScope]
    /// The exercises the chips are offered for (drives each family's menu).
    let exercises: [Exercise]
    /// Opens the pill editor.
    let onEdit: () -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip(.training, title: "Training", systemImage: nil, tint: .blue, selected: scope == .training)
                chip(.all, title: "All", systemImage: nil, tint: .gray, selected: scope == .all)
                ForEach(pills) { pill in
                    switch pill {
                    case .family(let family): familyChip(family)
                    case .type(let type):
                        chip(pill, title: type.rawValue, systemImage: type.systemImage, tint: type.color, selected: scope == pill)
                    case .training, .all: EmptyView()
                    }
                }
                if case .type(let type) = scope, !pills.contains(scope) {
                    Button {
                        scope = .family(type.family)
                    } label: {
                        HStack(spacing: 4) {
                            Text(type.rawValue)
                            Image(systemName: "xmark.circle.fill")
                        }
                        .chipStyle(selected: true, tint: type.color)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("progressScope.drill.\(type.rawValue)")
                }
                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .chipStyle(selected: false, tint: .secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Choose pills")
                .accessibilityIdentifier("progressScope.edit")
            }
            .padding(.horizontal)
            .padding(.vertical, 4)
        }
        .accessibilityIdentifier("progressScope.chips")
    }

    /// A family chip; its menu drills into the family's types. It stays lit
    /// while one of its types is drilled into, unless that type has its own
    /// pinned pill (which lights instead).
    private func familyChip(_ family: ExerciseFamily) -> some View {
        let value = TrainingScope.family(family)
        let types = TrainingScope.types(of: family, in: exercises)
        let selected = scope == value || (scope.family == family && !pills.contains(scope) && scope != value)
        return chip(value, title: family.rawValue, systemImage: family.systemImage,
                    tint: family.types.first?.color ?? .blue, selected: selected)
            .contextMenu {
                if types.count > 1 {
                    ForEach(types) { type in
                        Button(type.rawValue) { scope = .type(type) }
                    }
                }
            }
    }

    private func chip(_ value: TrainingScope, title: String, systemImage: String?, tint: Color, selected: Bool) -> some View {
        Button {
            scope = value
        } label: {
            HStack(spacing: 4) {
                if let systemImage { Image(systemName: systemImage) }
                Text(title)
            }
            .chipStyle(selected: selected, tint: tint)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("progressScope.\(value.rawValue)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private extension View {
    /// The shared capsule chip look.
    func chipStyle(selected: Bool, tint: Color) -> some View {
        self
            .font(.caption.bold())
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Capsule().fill(selected ? tint : tint.opacity(0.12)))
            .foregroundStyle(selected ? .white : tint)
    }
}

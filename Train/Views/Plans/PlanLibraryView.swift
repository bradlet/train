//
//  PlanLibraryView.swift
//  Train
//
//  The training-plan library (#38): every bundled preset, filtered by
//  category (Endurance · Strength · Hybrid) and level. Opened from Cardio →
//  Plan and Strength → Plan (each pre-filtered to its discipline plus
//  hybrids) and from Home. Owns its queries so a plan's preview sees the
//  athlete's live calendar and board.
//

import SwiftUI
import SwiftData

struct PlanLibraryView: View {
    let request: PlanLibraryRequest

    @Environment(\.dismiss) private var dismiss
    @Query private var exercises: [Exercise]
    @Query private var cards: [StrengthExercise]
    @Query private var plans: [TrainingPlan]
    @Query(sort: \UserMovementGroup.createdAt) private var userGroups: [UserMovementGroup]

    @State private var categories: Set<PlanCategory> = []
    @State private var level: PlanLevel?
    @State private var path: [String] = []

    /// The presets shown (bundled, unless a test passes its own).
    var presets: [PlanPreset] = PlanCatalog.bundled

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    filters
                        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                }
                let shown = PlanCatalog.filter(presets, categories: categories, level: level)
                if shown.isEmpty {
                    ContentUnavailableView("No plans match", systemImage: "list.bullet.clipboard",
                                           description: Text("Try another category or level."))
                }
                ForEach(PlanCategory.allCases) { category in
                    let inCategory = shown.filter { $0.category == category }
                    if !inCategory.isEmpty {
                        Section(category.displayName) {
                            ForEach(inCategory) { preset in
                                NavigationLink(value: preset.id) {
                                    PlanRow(preset: preset, isActive: isActive(preset))
                                }
                                .accessibilityIdentifier("plans.card.\(preset.id)")
                            }
                        }
                    }
                }
            }
            .navigationTitle("Training Plans")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .navigationDestination(for: String.self) { id in
                if let preset = PlanCatalog.preset(id: id, in: presets) {
                    PlanDetailView(
                        preset: preset,
                        exercises: exercises,
                        cards: cards,
                        plans: plans,
                        groups: StrengthSlotResolver.byID(StrengthSlotResolver.orderedGroups(rows: userGroups)),
                        onApplied: { dismiss() }
                    )
                }
            }
        }
        .onAppear {
            categories = request.categories
            if let id = request.presetID, path.isEmpty { path = [id] }
        }
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    chip("All", selected: categories.isEmpty) { categories = [] }
                    ForEach(PlanCategory.allCases) { category in
                        chip(category.displayName, selected: categories.contains(category)) { toggle(category) }
                            .accessibilityIdentifier("plans.filter.\(category.rawValue)")
                    }
                }
            }
            Picker("Level", selection: $level) {
                Text("Any level").tag(PlanLevel?.none)
                ForEach(PlanLevel.allCases) { Text($0.displayName).tag(PlanLevel?.some($0)) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("plans.levelFilter")
            Text("Each plan is written for one level. Pick the one that matches where you are now.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(selected ? .semibold : .regular))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(selected ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.1), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func toggle(_ category: PlanCategory) {
        if categories.contains(category) { categories.remove(category) } else { categories.insert(category) }
    }

    private func isActive(_ preset: PlanPreset) -> Bool {
        plans.contains { $0.presetID == preset.id && ($0.status == .active || $0.status == .paused) }
    }
}

/// A library row: name, tagline, who it's for, level, length and weekly shape.
private struct PlanRow: View {
    let preset: PlanPreset
    let isActive: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(preset.name).font(.headline)
                if isActive {
                    Text("Active")
                        .font(.caption2.bold())
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(.green.opacity(0.15), in: Capsule())
                        .foregroundStyle(.green)
                }
            }
            Text(preset.tagline)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            if let persona = preset.personaLine {
                Label(persona, systemImage: "person")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }
            PlanFacts(preset: preset)
        }
        .padding(.vertical, 2)
    }
}

/// Level · length · sessions per week.
struct PlanFacts: View {
    let preset: PlanPreset

    var body: some View {
        HStack(spacing: 6) {
            Text(preset.level.displayName)
                .font(.caption.bold())
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(.tint.opacity(0.12), in: Capsule())
            Text(PlanCopy.facts(preset))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

/// Short descriptions of a preset for the library.
enum PlanCopy {

    /// "12 weeks · 4 runs + 2 lift days a week", "Ongoing · 3 lift days a week".
    static func facts(_ preset: PlanPreset) -> String {
        let length = preset.isSteady ? "Ongoing" : "\(preset.lengthWeeks) weeks"
        let shape = preset.sessionsPerWeek
        var parts: [String] = []
        if shape.cardio > 0 { parts.append("\(shape.cardio) cardio") }
        if shape.strengthDays > 0 { parts.append("\(shape.strengthDays) lift day\(shape.strengthDays == 1 ? "" : "s")") }
        return parts.isEmpty ? length : "\(length) · \(parts.joined(separator: " + ")) a week"
    }
}

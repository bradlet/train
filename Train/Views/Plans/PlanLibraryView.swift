//
//  PlanLibraryView.swift
//  Train
//
//  The training-plan library (#38): the athlete's own plans and schedule
//  backups (My Plans) above every bundled preset, filtered by category
//  (Endurance · Strength · Hybrid), race prep and level; race plans carry
//  an event badge ("Marathon"). Opened from Cardio →
//  Plan and Strength → Plan (each pre-filtered to its discipline plus
//  hybrids) and from Home. Owns its queries so a plan's preview sees the
//  athlete's live calendar and board. Its share menu imports a `.trainplan`
//  file (also how a file opened from Files or AirDrop arrives) and shares a
//  stretch of the athlete's schedule as one.
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct PlanLibraryView: View {
    let request: PlanLibraryRequest

    @Environment(\.dismiss) private var dismiss
    @Query private var exercises: [Exercise]
    @Query private var cards: [StrengthExercise]
    @Query private var plans: [TrainingPlan]
    @Query(sort: \UserMovementGroup.createdAt) private var userGroups: [UserMovementGroup]
    @Query private var customPlans: [CustomPlan]
    @Environment(\.modelContext) private var modelContext
    /// A plan just created with +, opened in the editor.
    @State private var creating: CustomPlan?
    /// A plan file being previewed for import.
    @State private var importing: PlanFileURL?
    @State private var pickingFile = false
    @State private var sharingSchedule = false

    @State private var categories: Set<PlanCategory> = []
    @State private var level: PlanLevel?
    /// Show only race-prep plans.
    @State private var raceOnly = false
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
                myPlans
                let shown = PlanCatalog.filter(presets, categories: categories, level: level, raceOnly: raceOnly)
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
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        let draft = CustomPlanDraft.blank()
                        creating = CustomPlanStore.insert(draft.makePreset(), kind: .custom, in: modelContext)
                    } label: {
                        Label("New Plan", systemImage: "plus")
                    }
                    .accessibilityIdentifier("plans.new")
                }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button { pickingFile = true } label: {
                            Label("Import Plan…", systemImage: "square.and.arrow.down")
                        }
                        .accessibilityIdentifier("plans.import")
                        Button { sharingSchedule = true } label: {
                            Label("Share My Schedule…", systemImage: "square.and.arrow.up")
                        }
                        .accessibilityIdentifier("plans.shareSchedule")
                    } label: {
                        Label("Share and Import", systemImage: "arrow.up.arrow.down.circle")
                    }
                    .accessibilityIdentifier("plans.transferMenu")
                }
            }
            .sheet(item: $creating) { plan in
                CustomPlanEditorView(plan: plan)
            }
            .sheet(item: $importing) { file in
                PlanImportSheet(url: file.url) { plan in open(plan) }
            }
            .sheet(isPresented: $sharingSchedule) {
                ShareScheduleSheet { plan in open(plan) }
            }
            .fileImporter(isPresented: $pickingFile, allowedContentTypes: [.trainPlan, .json]) { result in
                if case .success(let url) = result { importing = PlanFileURL(url: url) }
            }
            .navigationDestination(for: String.self) { id in
                let custom = CustomPlanStore.plan(forPresetID: id, in: customPlans)
                if let preset = custom?.preset ?? PlanCatalog.preset(id: id, in: presets) {
                    PlanDetailView(
                        preset: preset,
                        exercises: exercises,
                        cards: cards,
                        plans: plans,
                        groups: StrengthSlotResolver.byID(StrengthSlotResolver.orderedGroups(rows: userGroups)),
                        customPlan: custom,
                        onApplied: { dismiss() }
                    )
                    .id(custom?.updatedAt)
                }
            }
        }
        .onAppear {
            categories = request.categories
            if let id = request.presetID, path.isEmpty { path = [id] }
            if let url = request.importURL { importing = PlanFileURL(url: url) }
        }
    }

    /// Shows one of the athlete's plans (just imported or snapshotted).
    private func open(_ plan: CustomPlan) {
        path = [plan.presetID]
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    chip("All", selected: categories.isEmpty && !raceOnly) { categories = []; raceOnly = false }
                    chip("Race prep", systemImage: "flag.checkered", selected: raceOnly) { raceOnly.toggle() }
                        .accessibilityIdentifier("plans.filter.race")
                    ForEach(PlanCategory.allCases) { category in
                        chip(category.displayName, selected: categories.contains(category)) { toggle(category) }
                            .accessibilityIdentifier("plans.filter.\(category.rawValue)")
                    }
                }
            }
            // Chips rather than a segmented control: "Foundational" doesn't
            // fit a quarter of a phone's width.
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    chip("Any level", selected: level == nil) { level = nil }
                    ForEach(PlanLevel.allCases) { option in
                        chip(option.displayName, selected: level == option) { level = level == option ? nil : option }
                            .accessibilityIdentifier("plans.level.\(option.rawValue)")
                    }
                }
            }
            .accessibilityIdentifier("plans.levelFilter")
            Text("Levels describe how demanding a plan is, not how experienced you are. Plenty of seasoned athletes pick a Foundational plan to fit a busy life.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    /// The athlete's own plans, then backups (newest first), narrowed by
    /// category and race prep but not level — a backup has no level to
    /// speak of.
    @ViewBuilder
    private var myPlans: some View {
        let shown = CustomPlanStore.ordered(customPlans).filter { plan in
            guard let preset = plan.preset else { return false }
            return (categories.isEmpty || categories.contains(preset.category)) && (!raceOnly || preset.isEventPlan)
        }
        if !shown.isEmpty {
            Section("My Plans") {
                ForEach(shown) { plan in
                    if let preset = plan.preset {
                        NavigationLink(value: preset.id) {
                            PlanRow(preset: preset, isActive: isActive(preset), badge: plan.isBackup ? "Backup" : "Custom")
                        }
                        .accessibilityIdentifier("plans.card.\(plan.isBackup ? "backup" : "custom").\(plan.name)")
                        .swipeActions {
                            Button("Delete", role: .destructive) { CustomPlanStore.delete(plan, in: modelContext) }
                        }
                    }
                }
            }
        }
    }

    private func chip(_ title: String, systemImage: String? = nil, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Group {
                if let systemImage {
                    Label(title, systemImage: systemImage)
                } else {
                    Text(title)
                }
            }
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
    /// "Custom" or "Backup" in place of the level, for the athlete's own.
    var badge: String? = nil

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
            if !preset.tagline.isEmpty {
                Text(preset.tagline)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            if let persona = preset.personaLine {
                Label(persona, systemImage: "person")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }
            PlanFacts(preset: preset, badge: badge)
        }
        .padding(.vertical, 2)
    }
}

/// Level, race badge · length · sessions per week.
struct PlanFacts: View {
    let preset: PlanPreset
    /// Shown in place of the level ("Custom", "Backup").
    var badge: String? = nil

    var body: some View {
        HStack(spacing: 6) {
            Text(badge ?? preset.level.displayName)
                .font(.caption.bold())
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(.tint.opacity(0.12), in: Capsule())
            if let event = PlanCopy.eventBadge(preset) {
                Label(event, systemImage: "flag.checkered")
                    .labelStyle(.titleAndIcon)
                    .font(.caption.bold())
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(.secondary.opacity(0.12), in: Capsule())
                    .accessibilityIdentifier("plans.eventBadge")
            }
            Text(PlanCopy.facts(preset))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

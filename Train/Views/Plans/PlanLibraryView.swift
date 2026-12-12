//
//  PlanLibraryView.swift
//  Train
//
//  The training-plan library (#38), goal first. A goal picker ("All · Race ·
//  Endurance · …") sits above one Filters line: a button that opens
//  `PlanFiltersSheet` (discipline, level, equipment, days, length, audience)
//  and a summary of what's set. Everything is one `PlanQuery`, applied by
//  `PlanMatcher`. Browsing every goal lists plans by goal and collapses race
//  prep into distance chips, so race plans only fill the list when asked
//  for. Equipment never hides a plan: rows say what's missing. The
//  athlete's own plans and backups (My Plans) sit on top. Opened from
//  Cardio → Plan and Strength → Plan (each pre-filtered to its discipline
//  plus hybrids) and from Home. Owns its queries so a plan's preview sees
//  the athlete's live calendar and board. Its share menu imports a
//  `.trainplan` file (also how a file opened from Files or AirDrop arrives)
//  and shares a stretch of the athlete's schedule as one.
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
    @Query private var overrides: [PlanWeekOverride]
    @Environment(\.modelContext) private var modelContext
    /// A plan just created with +, opened in the editor.
    @State private var creating: CustomPlan?
    /// A plan file being previewed for import.
    @State private var importing: PlanFileURL?
    @State private var pickingFile = false
    @State private var sharingSchedule = false
    @State private var editingFilters = false
    /// One of the athlete's plans waiting on its delete confirmation.
    @State private var pendingDelete: CustomPlan?

    /// What the athlete is looking for.
    @State private var query = PlanQuery()
    @State private var path: [String] = []

    /// The presets shown (bundled, unless a test passes its own).
    var presets: [PlanPreset] = PlanCatalog.bundled

    private var groupsByID: [String: MovementGroup] {
        StrengthSlotResolver.byID(StrengthSlotResolver.orderedGroups(rows: userGroups))
    }

    var body: some View {
        let matcher = PlanMatcher(presets, groups: groupsByID)
        NavigationStack(path: $path) {
            List {
                Section {
                    goalPicker(counts: matcher.goalCounts(query))
                    filterLine
                    if query.goal == .race {
                        raceChips(counts: matcher.raceCounts(query), includeAll: true)
                    }
                }
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                myPlans
                results(matcher)
            }
            .navigationTitle("Training Plans")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .sheet(isPresented: $editingFilters) {
                PlanFiltersSheet(query: $query, resultCount: matcher.matches(query).count)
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
                        groups: groupsByID,
                        customPlan: custom,
                        onApplied: { dismiss() }
                    )
                    .id(custom?.updatedAt)
                }
            }
        }
        .onAppear {
            query = request.query
            if let id = request.presetID, path.isEmpty { path = [id] }
            if let url = request.importURL { importing = PlanFileURL(url: url) }
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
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

    /// Shows one of the athlete's plans (just imported or snapshotted).
    private func open(_ plan: CustomPlan) {
        path = [plan.presetID]
    }

    // MARK: Goal and filters

    /// "All · Race · Endurance · …", each with how many plans it would show.
    private func goalPicker(counts: [PlanGoal: Int]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("All", selected: query.goal == nil) { query = query.choosing(nil) }
                    .accessibilityIdentifier("plans.goal.all")
                ForEach(PlanGoal.allCases) { goal in
                    let count = counts[goal] ?? 0
                    chip(goal.displayName, systemImage: goal.systemImage, count: count, selected: query.goal == goal) {
                        query = query.choosing(query.goal == goal ? nil : goal)
                    }
                    .opacity(count == 0 && query.goal != goal ? 0.45 : 1)
                    .accessibilityIdentifier("plans.goal.\(goal.rawValue)")
                }
            }
        }
        .accessibilityIdentifier("plans.goalPicker")
    }

    /// The Filters button and a one-line summary of what's set, with a
    /// clear button. This is the line a future training profile will set.
    private var filterLine: some View {
        HStack(spacing: 8) {
            Button { editingFilters = true } label: {
                HStack(spacing: 4) {
                    Image(systemName: "line.3.horizontal.decrease.circle")
                    Text("Filters")
                    if query.activeFilterCount > 0 {
                        Text("\(query.activeFilterCount)")
                            .font(.caption2.bold())
                            .padding(.horizontal, 5).padding(.vertical, 1)
                            .background(Color.accentColor, in: Capsule())
                            .foregroundStyle(.white)
                    }
                }
                .font(.subheadline.weight(.medium))
            }
            .buttonStyle(.borderless)
            .accessibilityIdentifier("plans.filters")
            if query.activeFilterCount > 0 {
                Text(query.filterSummary.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .accessibilityIdentifier("plans.filterSummary")
                Spacer(minLength: 0)
                Button { query = query.withoutFilters } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Clear filters")
                .accessibilityIdentifier("plans.clearFilters")
            }
        }
    }

    /// Race distances with their plan counts; tapping one narrows to it.
    private func raceChips(counts: [PlanEvent: Int], includeAll: Bool) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if includeAll {
                    chip("All distances", selected: query.event == nil) { query = query.choosing(event: nil) }
                        .accessibilityIdentifier("plans.race.all")
                }
                ForEach(PlanEvent.allCases.sorted().filter { counts[$0] != nil || query.event == $0 }) { event in
                    chip(event.displayName, count: counts[event], selected: includeAll && query.event == event) {
                        query = query.choosing(event: includeAll && query.event == event ? nil : event)
                    }
                    .accessibilityIdentifier("plans.race.\(event.rawValue)")
                }
            }
        }
        .accessibilityIdentifier("plans.raceChips")
    }

    // MARK: Results

    @ViewBuilder
    private func results(_ matcher: PlanMatcher) -> some View {
        let sections = matcher.sections(query)
        let raceCounts = query.goal == nil ? matcher.raceCounts(query) : [:]
        ForEach(sections) { section in
            Section(section.title) {
                ForEach(section.matches) { match in
                    NavigationLink(value: match.id) {
                        PlanRow(preset: match.preset, isActive: isActive(match.preset), isEdited: isEdited(match.preset), unmet: match.unmetEquipment)
                    }
                    .accessibilityIdentifier("plans.card.\(match.id)")
                }
            }
        }
        if !raceCounts.isEmpty {
            Section {
                raceChips(counts: raceCounts, includeAll: false)
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
            } header: {
                Text(PlanGoal.race.heading)
            } footer: {
                Text("Pick a distance to see plans that count down to your race day.")
            }
        }
        if sections.isEmpty && raceCounts.isEmpty {
            ContentUnavailableView {
                Label("No plans match", systemImage: "list.bullet.clipboard")
            } description: {
                Text(query.activeFilterCount > 0 ? "Try loosening a filter." : "Try another goal.")
            } actions: {
                if query.activeFilterCount > 0 {
                    Button("Clear Filters") { query = query.withoutFilters }
                }
            }
        }
    }

    /// The athlete's own plans, then backups (newest first), through the
    /// same query (`PlanMatcher.matchesOwn`).
    @ViewBuilder
    private var myPlans: some View {
        let shown = CustomPlanStore.ordered(customPlans).filter { plan in
            plan.preset.map { PlanMatcher.matchesOwn($0, query) } ?? false
        }
        if !shown.isEmpty {
            Section("My Plans") {
                ForEach(shown) { plan in
                    if let preset = plan.preset {
                        NavigationLink(value: preset.id) {
                            PlanRow(preset: preset, isActive: isActive(preset), isEdited: isEdited(preset), badge: plan.isBackup ? "Backup" : "Custom")
                        }
                        .accessibilityIdentifier("plans.card.\(plan.isBackup ? "backup" : "custom").\(plan.name)")
                        .swipeActions {
                            // Not `.destructive`: the row stays until the athlete confirms.
                            Button { pendingDelete = plan } label: { Label("Delete", systemImage: "trash") }
                                .tint(.red)
                                .accessibilityIdentifier("plans.swipeDelete")
                        }
                    }
                }
            }
            .confirmationDialog(
                "Delete \(pendingDelete?.name ?? "plan")?",
                isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                titleVisibility: .visible
            ) {
                Button("Delete Plan", role: .destructive) {
                    if let pendingDelete { withAnimation { CustomPlanStore.delete(pendingDelete, in: modelContext) } }
                    pendingDelete = nil
                }
                .accessibilityIdentifier("plans.confirmDelete")
                Button("Cancel", role: .cancel) { pendingDelete = nil }
            } message: {
                Text(pendingDelete?.isBackup == true
                     ? "You won\u{2019}t be able to restore this schedule."
                     : "A plan you\u{2019}ve already applied keeps running.")
            }
        }
    }

    private func chip(_ title: String, systemImage: String? = nil, count: Int? = nil, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if let systemImage {
                    Image(systemName: systemImage).imageScale(.small)
                }
                Text(title)
                if let count {
                    Text("\(count)").foregroundStyle(.secondary)
                }
            }
            .font(.subheadline.weight(selected ? .semibold : .regular))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(selected ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.1), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func isActive(_ preset: PlanPreset) -> Bool {
        plans.contains { $0.presetID == preset.id && $0.status == .active }
    }

    /// Whether the athlete's running copy of this plan has changed (#51).
    private func isEdited(_ preset: PlanPreset) -> Bool {
        plans.contains { plan in
            plan.presetID == preset.id && plan.status == .active
                && PlanEdits.isEdited(plan: plan, sessions: exercises, cards: cards, overrides: overrides)
        }
    }
}

/// A library row: name, who it's for, the facts line, audience tags and
/// any equipment the athlete is missing. The tagline lives on the plan's
/// page.
private struct PlanRow: View {
    let preset: PlanPreset
    let isActive: Bool
    /// Whether the athlete has changed their running copy of it.
    var isEdited = false
    /// "Custom" or "Backup" in place of the level, for the athlete's own.
    var badge: String? = nil
    /// Requirements the athlete's equipment doesn't cover.
    var unmet: [EquipmentRequirement] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(preset.name).font(.headline)
                if isActive {
                    Text(isEdited ? "Active \u{00B7} Edited" : "Active")
                        .font(.caption2.bold())
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(.green.opacity(0.15), in: Capsule())
                        .foregroundStyle(.green)
                }
            }
            if let persona = preset.personaLine {
                Text(persona)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }
            PlanFacts(preset: preset, badge: badge)
            // Only what sets a plan apart: nearly every plan suits men and
            // women in general, so rows badge just the focuses.
            PlanAudienceBadges(audience: (preset.audience ?? []).filter { $0.focus != nil })
            if let needs = PlanCopy.equipmentNeeds(unmet) {
                Label(needs, systemImage: "wrench.and.screwdriver")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("plans.needs")
            }
        }
        .padding(.vertical, 2)
    }
}

/// Audience tags as quiet badges ("Postpartum", "Men's health").
struct PlanAudienceBadges: View {
    let audience: [PlanAudience]

    var body: some View {
        if !audience.isEmpty {
            HStack(spacing: 6) {
                ForEach(audience) { tag in
                    Label(tag.displayName, systemImage: "person.2")
                        .font(.caption.bold())
                        .lineLimit(1)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(.secondary.opacity(0.12), in: Capsule())
                }
            }
            .accessibilityIdentifier("plans.audience")
        }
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

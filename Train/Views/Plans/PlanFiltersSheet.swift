//
//  PlanFiltersSheet.swift
//  Train
//
//  The plan library's Filters sheet: discipline, level, days a week,
//  length, the equipment the athlete has and who a plan is for. It edits
//  the library's `PlanQuery` live; goal and race distance stay on the goal
//  picker. Equipment never hides a plan, it ranks plans and marks what's
//  missing, and the footer says so.
//

import SwiftUI

struct PlanFiltersSheet: View {
    @Binding var query: PlanQuery
    /// How many bundled plans the query shows, for the Done button.
    let resultCount: Int

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                disciplineSection
                levelSection
                scheduleSection
                equipmentSection
                audienceSection
            }
            .navigationTitle("Filters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Reset") { query = query.withoutFilters }
                        .disabled(query.activeFilterCount == 0)
                        .accessibilityIdentifier("planFilters.reset")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(resultCount == 1 ? "Show 1 Plan" : "Show \(resultCount) Plans") { dismiss() }
                        .accessibilityIdentifier("planFilters.done")
                }
            }
        }
        .presentationDetents([.large])
    }

    // MARK: Sections

    private var disciplineSection: some View {
        Section("Discipline") {
            ForEach(PlanCategory.allCases) { category in
                checkRow(category.displayName, isOn: query.categories.contains(category)) {
                    query.categories.formSymmetricDifference([category])
                }
                .accessibilityIdentifier("planFilters.category.\(category.rawValue)")
            }
        }
    }

    private var levelSection: some View {
        Section {
            ForEach(PlanLevel.allCases) { level in
                checkRow(level.displayName, detail: level.summary, isOn: query.levels.contains(level)) {
                    query.levels.formSymmetricDifference([level])
                }
                .accessibilityIdentifier("planFilters.level.\(level.rawValue)")
            }
        } header: {
            Text("Level")
        } footer: {
            Text("Levels describe how demanding a plan is, not how experienced you are. Plenty of seasoned athletes pick a Foundational plan to fit a busy life.")
        }
    }

    private var scheduleSection: some View {
        Section("Schedule") {
            Picker("Days a week", selection: $query.maxDaysPerWeek) {
                Text("Any").tag(Int?.none)
                ForEach(PlanQuery.daysPerWeekRange, id: \.self) { days in
                    Text("Up to \(days)").tag(Int?.some(days))
                }
            }
            .accessibilityIdentifier("planFilters.days")
            Picker("Length", selection: $query.length) {
                Text("Any").tag(PlanLengthFilter?.none)
                ForEach(PlanLengthFilter.allCases) { length in
                    Text(length.displayName).tag(PlanLengthFilter?.some(length))
                }
            }
            .accessibilityIdentifier("planFilters.length")
        }
    }

    private var equipmentSection: some View {
        Section {
            Toggle("Match my equipment", isOn: Binding(
                get: { query.ownedEquipment != nil },
                set: { query.ownedEquipment = $0 ? [] : nil }
            ))
            .accessibilityIdentifier("planFilters.equipment")
            if let owned = query.ownedEquipment {
                ForEach(PlanEquipment.Kind.allCases) { kind in
                    Text(kind.displayName)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ForEach(kind.items) { item in
                        checkRow(item.displayName, systemImage: item.systemImage, isOn: owned.contains(item)) {
                            query.ownedEquipment = owned.symmetricDifference([item])
                        }
                        .accessibilityIdentifier("planFilters.equipment.\(item.rawValue)")
                    }
                }
            }
        } header: {
            Text("Equipment")
        } footer: {
            Text(query.ownedEquipment == nil
                 ? "Tick what you have to see the plans you can do first."
                 : "Bodyweight always counts. Plans that need something else still show, with what they need.")
        }
    }

    private var audienceSection: some View {
        Section {
            ForEach(AudienceGroup.allCases) { group in
                checkRow(group.displayName, isOn: query.looksFor(group)) {
                    query = query.togglingAudience(group)
                }
                .accessibilityIdentifier("planFilters.audience.\(group.rawValue)")
                if query.looksFor(group) {
                    ForEach(group.focuses) { focus in
                        checkRow(focus.displayName, isOn: query.audience.contains(PlanAudience(focus))) {
                            query = query.togglingAudience(focus)
                        }
                        .padding(.leading, 20)
                        .accessibilityIdentifier("planFilters.audience.\(focus.rawValue)")
                    }
                }
            }
        } header: {
            Text("Suits")
        } footer: {
            Text("A group shows every plan that suits it. Narrow it to a focus to see only plans written for that situation.")
        }
    }

    // MARK: Row

    /// A tappable row with a checkmark when on.
    private func checkRow(_ title: String, detail: String? = nil, systemImage: String? = nil, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                if let systemImage {
                    Image(systemName: systemImage)
                        .frame(width: 24)
                        .foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).foregroundStyle(.primary)
                    if let detail {
                        Text(detail).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if isOn {
                    Image(systemName: "checkmark").foregroundStyle(.tint).fontWeight(.semibold)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

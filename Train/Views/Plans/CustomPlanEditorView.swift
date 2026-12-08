//
//  CustomPlanEditorView.swift
//  Train
//
//  The editor for the athlete's own plans: name, repeating or fixed, a fixed
//  plan's phases (their weeks are its length) and light weeks, each week's
//  cardio sessions and the strength week. It doesn't author progression or
//  phase strength rules; a duplicated preset keeps its own. State and
//  rules live in `CustomPlanDraft` (TrainCore); saving goes through
//  `CustomPlanStore`. Built-in presets never reach this screen; they are
//  duplicated first.
//

import SwiftUI
import SwiftData

struct CustomPlanEditorView: View {
    let plan: CustomPlan

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.weekStartDay) private var weekStartDay
    @Environment(\.useMetricUnits) private var useMetricUnits
    @Query(sort: \UserMovementGroup.createdAt) private var userGroups: [UserMovementGroup]

    @State private var draft: CustomPlanDraft
    @State private var week = 0
    @State private var editingSession: SessionEdit?
    @State private var addingLift = false
    @State private var liftDay = 0
    @State private var editingLightWeeks = false
    /// The phase the strength week is shown for; `nil` = every phase.
    @State private var strengthPhase: Int?

    /// Creates the editor for a custom plan.
    init(plan: CustomPlan) {
        self.plan = plan
        _draft = State(initialValue: plan.preset.map(CustomPlanDraft.init(preset:)) ?? .blank(name: plan.name))
    }

    /// The draft's distance unit ("mi" or "km").
    private var unit: String { draft.makePreset().unit ?? "mi" }

    private var problems: [String] {
        let groupIDs = Set(StrengthSlotResolver.orderedGroups(rows: userGroups).map(\.id))
        return draft.problems(libraryIDs: Set(MuscleBalance.bundledLibraryByID.keys), groupIDs: groupIDs)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Plan name", text: $draft.name)
                        .accessibilityIdentifier("planEditor.name")
                }
                lengthSection
                if !draft.isRepeating { phasesSection }
                cardioSection
                strengthSection
                if !problems.isEmpty {
                    Section {
                        ForEach(problems, id: \.self) { Text($0).font(.footnote).foregroundStyle(.secondary) }
                    } header: {
                        Text("Before saving")
                    }
                }
            }
            .navigationTitle("Edit Plan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        // A plan started with + and never filled in isn't kept.
                        if plan.preset?.disciplines.isEmpty ?? true { CustomPlanStore.delete(plan, in: modelContext) }
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        CustomPlanStore.save(draft.makePreset(), to: plan)
                        dismiss()
                    }
                    .disabled(!problems.isEmpty)
                    .accessibilityIdentifier("planEditor.save")
                }
            }
            .sheet(item: $editingSession) { edit in
                CustomPlanSessionForm(
                    session: edit.session,
                    unit: unit,
                    dayName: dayName,
                    onSave: { session in
                        if let index = edit.index {
                            draft.updateSession(session, week: week, at: index)
                        } else {
                            draft.addSession(session, week: week)
                        }
                    }
                )
            }
            .sheet(isPresented: $editingLightWeeks) {
                LightWeeksSheet(draft: $draft)
            }
            .sheet(isPresented: $addingLift) {
                ExerciseLibrarySheet(
                    provider: .withUserLibrary(container: modelContext.container),
                    onSelect: { entry, plan in
                        draft.addItem(PresetStrengthItem(
                            id: "", day: liftDay, lift: entry.id, sets: plan.plannedSets, reps: plan.plannedReps,
                            name: entry.name, muscleGroup: entry.muscleGroup.rawValue, metric: entry.primaryMetric
                        ))
                    },
                    onSelectGroup: { group, plan in
                        draft.addItem(PresetStrengthItem(
                            id: "", day: liftDay, group: group.id, sets: plan.plannedSets, reps: plan.plannedReps,
                            name: group.name, muscleGroup: group.muscleGroup.rawValue
                        ))
                    }
                )
            }
        }
    }

    // MARK: Length

    private var lengthSection: some View {
        Section {
            Picker("Length", selection: Binding(get: { draft.isRepeating }, set: { setRepeating($0) })) {
                Text("Repeats weekly").tag(true)
                Text("Fixed length").tag(false)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("planEditor.length")
            if draft.isRepeating {
                Stepper {
                    Text("\(draft.weekCount)-week cycle")
                } onIncrement: {
                    draft.addCycleWeek()
                } onDecrement: {
                    draft.removeCycleWeek()
                    clampWeek()
                }
                .accessibilityIdentifier("planEditor.cycle")
            }
        } header: {
            Text("Length")
        } footer: {
            Text(draft.isRepeating
                 ? "A repeating plan cycles through its \(draft.weekCount == 1 ? "week" : "\(draft.weekCount) weeks") until you stop it."
                 : "A fixed plan runs once, through its phases.")
        }
    }

    private func setRepeating(_ repeating: Bool) {
        draft.setRepeating(repeating)
        strengthPhase = nil
        clampWeek()
    }

    private func clampWeek() {
        week = min(week, draft.weekCount - 1)
    }

    // MARK: Phases

    private var phasesSection: some View {
        Section {
            PhaseTimeline(
                segments: draft.phases.map { PlanTimelineSegment(phase: $0.name, weeks: ($0.from - 1)..<$0.to) },
                lengthWeeks: draft.lengthWeeks,
                currentWeek: nil,
                lightWeeks: Set(draft.lightWeeks.map { $0 - 1 })
            )
            .padding(.vertical, 4)
            ForEach(Array(draft.phases.enumerated()), id: \.offset) { index, phase in
                phaseRow(phase, index: index)
            }
            .onDelete { offsets in
                for index in offsets.sorted(by: >) { draft.removePhase(at: index) }
                strengthPhase = nil
                clampWeek()
            }
            .deleteDisabled(draft.phases.count == 1)
            Menu {
                ForEach(CustomPlanDraft.phaseKinds, id: \.self) { kind in
                    Button(kind.displayName) { draft.addPhase(kind) }
                }
            } label: {
                Label("Add Phase", systemImage: "plus")
            }
            .disabled(draft.lengthWeeks >= CustomPlanDraft.maxWeeks)
            .accessibilityIdentifier("planEditor.addPhase")
            Button {
                editingLightWeeks = true
            } label: {
                LabeledContent("Light weeks", value: lightWeeksText)
            }
            .accessibilityIdentifier("planEditor.lightWeeks")
        } header: {
            Text("Phases")
        } footer: {
            Text("\(draft.lengthWeeks) week\(draft.lengthWeeks == 1 ? "" : "s") in all. A light week drops one set on every lift and keeps the weights.")
        }
    }

    private func phaseRow(_ phase: PlanPhase, index: Int) -> some View {
        Stepper(value: Binding(get: { draft.weeks(ofPhase: index) }, set: { draft.setWeeks($0, ofPhase: index); clampWeek() }),
                in: 1...CustomPlanDraft.maxWeeks) {
            HStack(spacing: 8) {
                Image(systemName: "circle.fill")
                    .font(.caption2)
                    .foregroundStyle(phase.name.tint)
                Menu {
                    ForEach(CustomPlanDraft.phaseKinds, id: \.self) { kind in
                        Button(kind.displayName) { draft.setPhaseKind(kind, at: index) }
                    }
                } label: {
                    Text(phase.name.displayName).font(.body.weight(.semibold))
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(draft.weeks(ofPhase: index)) wk")
                    Text(phase.from == phase.to ? "week \(phase.from)" : "weeks \(phase.from)–\(phase.to)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityIdentifier("planEditor.phase.\(index)")
    }

    private var lightWeeksText: String {
        draft.lightWeeks.isEmpty ? "None" : draft.lightWeeks.sorted().map(String.init).joined(separator: ", ")
    }

    // MARK: Cardio

    private var cardioSection: some View {
        let sessions = draft.cardioWeeks.indices.contains(week) ? draft.cardioWeeks[week] : []
        return Section {
            if draft.weekCount > 1 {
                Stepper(weekTitle, value: $week, in: 0...(draft.weekCount - 1))
                    .accessibilityIdentifier("planEditor.week")
            }
            ForEach(Array(sessions.enumerated()), id: \.offset) { index, session in
                Button { editingSession = SessionEdit(session: session, index: index) } label: {
                    sessionRow(session)
                }
                .buttonStyle(.plain)
            }
            .onDelete { offsets in
                for index in offsets.sorted(by: >) { draft.removeSession(week: week, at: index) }
            }
            Button {
                editingSession = SessionEdit(session: PresetCardioSession(day: 0, type: ExerciseType.easyRun.rawValue, distance: 3), index: nil)
            } label: {
                Label("Add Session", systemImage: "plus")
            }
            .accessibilityIdentifier("planEditor.addSession")
            if week > 0 {
                Button("Copy Week \(week)") { draft.copyWeek(week - 1, to: week) }
            }
        } header: {
            Text("Cardio")
        }
    }

    /// "Week 5 of 12 · Build" (a light week says so).
    private var weekTitle: String {
        var title = "Week \(week + 1) of \(draft.weekCount)"
        if !draft.isRepeating, let index = draft.phaseIndex(forWeek: week) {
            title += " · \(draft.phases[index].name.displayName)"
        }
        if draft.lightWeeks.contains(week + 1) { title += " · light" }
        return title
    }

    private func sessionRow(_ session: PresetCardioSession) -> some View {
        let type = ExerciseType(rawValue: session.type) ?? .other
        var size: [String] = []
        if let distance = session.distance { size.append("\(distance.formatted()) \(unit)") }
        if let duration = session.duration { size.append("\(Int(duration)) min") }
        return HStack {
            Text(dayName(session.day)).font(.subheadline.bold()).frame(width: 40, alignment: .leading)
            Label("\(session.key == true ? "⚡ " : "")\(session.name ?? type.rawValue)", systemImage: type.systemImage)
            Spacer()
            Text(size.joined(separator: " · ")).foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
    }

    // MARK: Strength

    private var strengthSection: some View {
        Section {
            ForEach(0..<7, id: \.self) { day in
                ForEach(draft.items(onDay: day), id: \.id) { item in
                    HStack {
                        Text(dayName(day)).font(.subheadline.bold()).frame(width: 40, alignment: .leading)
                        Text(itemName(item))
                        Spacer()
                        if let sets = item.sets, let reps = item.reps {
                            Text("\(sets)×\(reps)").foregroundStyle(.secondary)
                        }
                    }
                    .swipeActions {
                        Button("Remove", role: .destructive) { draft.removeItem(id: item.id) }
                    }
                }
            }
            Picker("Add to", selection: $liftDay) {
                ForEach(0..<7, id: \.self) { Text(Calendar.current.weekdaySymbols[weekday($0)]).tag($0) }
            }
            Button { addingLift = true } label: {
                Label("Add Lift or Group", systemImage: "plus")
            }
            .accessibilityIdentifier("planEditor.addLift")
        } header: {
            Text("Strength week")
        } footer: {
            Text("Targets start from your own recent lifts when you apply the plan.")
        }
    }

    private func itemName(_ item: PresetStrengthItem) -> String {
        item.name
            ?? item.group.flatMap { id in StrengthSlotResolver.orderedGroups(rows: userGroups).first { $0.id == id }?.name }
            ?? item.lift.flatMap { MuscleBalance.bundledLibraryByID[$0]?.name }
            ?? item.id
    }

    // MARK: Helpers

    /// A plan day (0–6 from the week start) → a weekday index (0=Sunday).
    private func weekday(_ day: Int) -> Int {
        PlanMaterializer.weekdayIndex(dayOffset: day, firstWeekday: weekStartDay)
    }

    private func dayName(_ day: Int) -> String {
        Calendar.current.shortWeekdaySymbols[weekday(day)]
    }

    /// A session being added (`index == nil`) or edited.
    struct SessionEdit: Identifiable {
        let id = UUID()
        let session: PresetCardioSession
        let index: Int?
    }
}

/// Pick a fixed plan's light weeks, grouped by phase.
private struct LightWeeksSheet: View {
    @Binding var draft: CustomPlanDraft
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                ForEach(Array(draft.phases.enumerated()), id: \.offset) { _, phase in
                    Section(phase.name.displayName) {
                        ForEach(phase.from...max(phase.from, phase.to), id: \.self) { week in
                            Toggle(isOn: Binding(get: { draft.lightWeeks.contains(week) }, set: { _ in draft.toggleLightWeek(week) })) {
                                Label("Week \(week)", systemImage: draft.lightWeeks.contains(week) ? "leaf.fill" : "leaf")
                                    .foregroundStyle(draft.lightWeeks.contains(week) ? Color.lightSession : Color.primary)
                            }
                            .tint(.lightSession)
                            .accessibilityIdentifier("lightWeeks.\(week)")
                        }
                    }
                }
                Section {
                } footer: {
                    Text("A light week drops one set on every lift and keeps the weights, so you recover without losing ground.")
                }
            }
            .navigationTitle("Light Weeks")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// Add or edit one cardio session of a custom plan week.
private struct CustomPlanSessionForm: View {
    let session: PresetCardioSession
    /// The plan's distance unit ("mi" or "km").
    let unit: String
    let dayName: (Int) -> String
    let onSave: (PresetCardioSession) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var day = 0
    @State private var type: ExerciseType = .easyRun
    @State private var name = ""
    @State private var distanceText = ""
    @State private var minutesText = ""
    @State private var isKey = false
    @State private var notes = ""
    @State private var didLoad = false

    private var distance: Double? { Double(distanceText.replacingOccurrences(of: ",", with: ".")).flatMap { $0 > 0 ? $0 : nil } }
    private var minutes: Double? { Double(minutesText).flatMap { $0 > 0 ? $0 : nil } }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Day", selection: $day) {
                    ForEach(0..<7, id: \.self) { Text(dayName($0)).tag($0) }
                }
                Picker("Type", selection: $type) {
                    ForEach(ExerciseType.allCases) { Label($0.rawValue, systemImage: $0.systemImage).tag($0) }
                }
                TextField("Name (optional)", text: $name)
                HStack {
                    TextField("Distance", text: $distanceText).keyboardType(.decimalPad)
                        .accessibilityIdentifier("planSession.distance")
                    Text(unit).foregroundStyle(.secondary)
                }
                HStack {
                    TextField("Duration", text: $minutesText).keyboardType(.numberPad)
                    Text("min").foregroundStyle(.secondary)
                }
                Toggle("Key workout", isOn: $isKey)
                TextField("Notes", text: $notes, axis: .vertical)
            }
            .navigationTitle("Session")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        onSave(PresetCardioSession(
                            day: day, type: type.rawValue,
                            name: name.trimmingCharacters(in: .whitespaces).isEmpty ? nil : name,
                            distance: distance, duration: minutes,
                            key: isKey ? true : nil,
                            notes: notes.isEmpty ? nil : notes
                        ))
                        dismiss()
                    }
                    .disabled(distance == nil && minutes == nil)
                    .accessibilityIdentifier("planSession.done")
                }
            }
            .onAppear {
                guard !didLoad else { return }
                didLoad = true
                day = session.day
                type = ExerciseType(rawValue: session.type) ?? .other
                name = session.name ?? ""
                distanceText = session.distance.map { $0.formatted() } ?? ""
                minutesText = session.duration.map { String(Int($0)) } ?? ""
                isKey = session.key ?? false
                notes = session.notes ?? ""
            }
        }
        .presentationDetents([.large])
    }
}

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
    /// Whether a lift added while a phase is shown runs only in it.
    @State private var addOnlyInPhase = true
    @State private var editingPhaseItem: PhaseItemEdit?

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
                goalsSection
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
                        ), onlyInPhase: addingToPhase)
                    },
                    onSelectGroup: { group, plan in
                        draft.addItem(PresetStrengthItem(
                            id: "", day: liftDay, group: group.id, sets: plan.plannedSets, reps: plan.plannedReps,
                            name: group.name, muscleGroup: group.muscleGroup.rawValue
                        ), onlyInPhase: addingToPhase)
                    }
                )
            }
            .sheet(item: $editingPhaseItem) { edit in
                PhaseItemSheet(draft: $draft, itemID: edit.itemID, phase: edit.phase, name: edit.name)
            }
        }
    }

    // MARK: Length

    /// What the plan is for, as chips; the first picked is its section in
    /// the library. Race prep follows the race anchor, so it isn't offered.
    private var goalsSection: some View {
        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(PlanGoal.nonRace) { goal in
                        let on = draft.goals.contains(goal)
                        Button { draft.toggleGoal(goal) } label: {
                            Label(goal.displayName, systemImage: goal.systemImage)
                                .font(.subheadline.weight(on ? .semibold : .regular))
                                .padding(.horizontal, 12).padding(.vertical, 6)
                                .background(on ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.1), in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                        .accessibilityIdentifier("planEditor.goal.\(goal.rawValue)")
                    }
                }
            }
        } header: {
            Text("Goals")
        } footer: {
            Text("Optional. Goals decide where the plan shows when you browse by goal.")
        }
    }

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

    /// Whether the strength week can be shown per phase.
    private var showsPhases: Bool { !draft.isRepeating && draft.phases.count > 1 }

    /// The phase shown, when it's still a phase of the plan.
    private var shownPhase: Int? {
        guard showsPhases, let strengthPhase, draft.phases.indices.contains(strengthPhase) else { return nil }
        return strengthPhase
    }

    /// The phase a new lift is limited to, if any.
    private var addingToPhase: Int? { addOnlyInPhase ? shownPhase : nil }

    private var strengthSection: some View {
        Section {
            if showsPhases {
                Picker("Show", selection: $strengthPhase) {
                    Text("Every phase").tag(Int?.none)
                    ForEach(draft.phases.indices, id: \.self) { index in
                        Text("\(draft.phaseLabel(index) ?? "") · \(weeksText(draft.phases[index]))").tag(Int?.some(index))
                    }
                }
                .accessibilityIdentifier("planEditor.strengthPhase")
            }
            ForEach(0..<7, id: \.self) { day in
                ForEach(draft.items(onDay: day), id: \.id) { item in
                    strengthRow(item, day: day)
                        .swipeActions {
                            Button("Remove", role: .destructive) { draft.removeItem(id: item.id) }
                        }
                }
            }
            Picker("Add to", selection: $liftDay) {
                ForEach(0..<7, id: \.self) { Text(Calendar.current.weekdaySymbols[weekday($0)]).tag($0) }
            }
            if let shownPhase {
                Toggle("Only in \(draft.phaseLabel(shownPhase) ?? "this phase")", isOn: $addOnlyInPhase)
                    .accessibilityIdentifier("planEditor.addOnlyInPhase")
            }
            Button { addingLift = true } label: {
                Label("Add Lift or Group", systemImage: "plus")
            }
            .accessibilityIdentifier("planEditor.addLift")
        } header: {
            if let shownPhase {
                Text("Strength in \(draft.phaseLabel(shownPhase) ?? "") · \(weeksText(draft.phases[shownPhase]))")
            } else {
                Text("Strength week")
            }
        } footer: {
            Text(shownPhase == nil
                 ? (showsPhases ? "Pick a phase above to change a lift's sets × reps there, or keep it out of that phase. " : "")
                    + "Targets start from your own recent lifts when you apply the plan."
                 : "Tap a lift to change it in this phase. Lifts outside the current phase wait in the day's offloaded section until theirs starts.")
        }
    }

    private func strengthRow(_ item: PresetStrengthItem, day: Int) -> some View {
        let phase = shownPhase
        let runs = item.runs(inPhase: phase)
        // A lift in only one phase shows that phase's plan, not its unused base.
        let plan = draft.plan(of: item, inPhase: phase ?? (item.phases?.count == 1 ? item.phases?.first : nil))
        let changed = phase.map { item.change(inPhase: $0) != nil } ?? false
        let notes = phase == nil ? draft.phaseNotes(for: item) : []
        return Button {
            guard let phase else { return }
            editingPhaseItem = PhaseItemEdit(itemID: item.id, phase: phase, name: itemName(item))
        } label: {
            HStack(alignment: .firstTextBaseline) {
                Text(dayName(day)).font(.subheadline.bold()).frame(width: 40, alignment: .leading)
                VStack(alignment: .leading, spacing: 2) {
                    Text(itemName(item))
                    ForEach(notes, id: \.self) { note in
                        Text(note).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if !runs, let phase {
                    Text("Off in \(draft.phaseLabel(phase) ?? "")").font(.caption).foregroundStyle(.secondary)
                } else if let sets = plan.sets, let reps = plan.reps {
                    Text("\(sets)×\(reps)")
                        .fontWeight(changed ? .semibold : .regular)
                        .foregroundStyle(changed ? Color.primary : Color.secondary)
                }
            }
            .opacity(runs ? 1 : 0.5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("planEditor.item.\(itemName(item))")
    }

    private func weeksText(_ phase: PlanPhase) -> String {
        phase.from == phase.to ? "wk \(phase.from)" : "wk \(phase.from)–\(phase.to)"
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

    /// A lift being changed in one phase.
    struct PhaseItemEdit: Identifiable {
        let id = UUID()
        let itemID: String
        let phase: Int
        let name: String
    }

    /// A session being added (`index == nil`) or edited.
    struct SessionEdit: Identifiable {
        let id = UUID()
        let session: PresetCardioSession
        let index: Int?
    }
}

/// One lift in one phase: whether it runs there, and its sets × reps.
private struct PhaseItemSheet: View {
    @Binding var draft: CustomPlanDraft
    let itemID: String
    let phase: Int
    let name: String
    @Environment(\.dismiss) private var dismiss
    /// Shown as different from the base; kept here so the steppers stay put
    /// while a value passes through the base (which the draft doesn't keep).
    @State private var isDifferent: Bool?

    private var item: PresetStrengthItem? { draft.strengthItems.first { $0.id == itemID } }
    private var phaseName: String { draft.phaseLabel(phase) ?? "this phase" }

    var body: some View {
        NavigationStack {
            Form {
                if let item {
                    let runs = item.runs(inPhase: phase)
                    let onlyPhase = (item.phases ?? Array(draft.phases.indices)) == [phase]
                    Section {
                        Toggle("Runs in \(phaseName)", isOn: Binding(
                            get: { runs },
                            set: { draft.setRuns($0, itemID: itemID, inPhase: phase) }
                        ))
                        .disabled(runs && onlyPhase)
                        .accessibilityIdentifier("planItem.runsInPhase")
                    } footer: {
                        Text(runs && onlyPhase
                             ? "This lift runs only in \(phaseName). Remove it from the plan instead."
                             : "Outside its phases a lift waits in the day's offloaded section, marked with when it joins. You can still drag it in early.")
                    }
                    if runs, item.metric.map(StrengthPlanDraft.usesSetsAndReps) ?? true, let baseSets = item.sets, let baseReps = item.reps {
                        changeSection(item, baseSets: baseSets, baseReps: baseReps)
                    }
                }
            }
            .navigationTitle(name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func changeSection(_ item: PresetStrengthItem, baseSets: Int, baseReps: Int) -> some View {
        let plan = draft.plan(of: item, inPhase: phase)
        let sets = plan.sets ?? baseSets
        let reps = plan.reps ?? baseReps
        let different = isDifferent ?? (item.change(inPhase: phase) != nil)
        return Section {
            Toggle("Different in \(phaseName)", isOn: Binding(
                get: { different },
                set: { on in
                    isDifferent = on
                    if !on { draft.setChange(sets: nil, reps: nil, itemID: itemID, inPhase: phase) }
                }
            ))
            .accessibilityIdentifier("planItem.changed")
            if different {
                Stepper("Sets: \(sets)", value: Binding(get: { sets }, set: { draft.setChange(sets: $0, reps: reps, itemID: itemID, inPhase: phase) }),
                        in: StrengthPlanDraft.setsRange)
                    .accessibilityIdentifier("planItem.sets")
                Stepper("Reps: \(reps)", value: Binding(get: { reps }, set: { draft.setChange(sets: sets, reps: $0, itemID: itemID, inPhase: phase) }),
                        in: StrengthPlanDraft.repsRange)
                    .accessibilityIdentifier("planItem.reps")
            }
        } header: {
            Text("Sets × reps")
        } footer: {
            Text("Every other phase: \(baseSets)×\(baseReps). Targets carry on from week to week; only the volume changes.")
        }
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
    @State private var isOptional = false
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
                Toggle("Optional", isOn: $isOptional)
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
                            notes: notes.isEmpty ? nil : notes,
                            optional: isOptional ? true : nil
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
                isOptional = session.optional ?? false
                notes = session.notes ?? ""
            }
        }
        .presentationDetents([.large])
    }
}
